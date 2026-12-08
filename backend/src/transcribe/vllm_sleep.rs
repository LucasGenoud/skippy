//! vLLM sleep mode, driven from Skippy because vLLM has no idle timeout.
//!
//! ```text
//!  clip ──> wake_up (if asleep) ──> transcribe ──> idle timer
//!                                                     │ no clip for `idle`
//!                                                     v
//!                                              sleep?level=1
//! ```
//!
//! Level 1 moves the weights to CPU memory and drops the cache, so waking
//! is a copy back rather than a reload. The endpoints sit at the server
//! root, beside `/v1`, and need vLLM's `--enable-sleep-mode` and
//! `VLLM_SERVER_DEV_MODE=1`. Without them `/sleep` is not found, and the
//! model simply stays loaded.

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::Duration;

use reqwest::StatusCode;

pub(super) struct IdleSleep {
    idle: Duration,
    sleep_url: reqwest::Url,
    wake_url: reqwest::Url,
    client: reqwest::Client,
    activity: Mutex<Activity>,
    // Whether the model is asleep. Held across the wake and sleep calls, so
    // a clip arriving mid-sleep waits and then wakes the server rather than
    // racing it.
    asleep: tokio::sync::Mutex<bool>,
    // Set once the server turns out not to offer sleep mode.
    unsupported: AtomicBool,
}

#[derive(Default)]
struct Activity {
    in_flight: usize,
    // Bumped by every clip, so a timer armed before it knows it is stale.
    generation: u64,
}

/// A clip being transcribed. Dropping it counts the clip out, so a
/// cancelled call cannot keep the model awake forever.
pub(super) struct Clip(Arc<IdleSleep>);

impl IdleSleep {
    /// Arms the first timer at once, so a model nobody uses leaves the GPU
    /// too.
    pub(super) fn start(
        base_url: &str,
        idle: Duration,
        client: reqwest::Client,
    ) -> anyhow::Result<Arc<Self>> {
        let base = reqwest::Url::parse(base_url)?;
        let this = Arc::new(Self {
            idle,
            sleep_url: base.join("/sleep?level=1")?,
            wake_url: base.join("/wake_up")?,
            client,
            activity: Mutex::default(),
            asleep: tokio::sync::Mutex::new(false),
            unsupported: AtomicBool::new(false),
        });
        this.arm(0);
        Ok(this)
    }

    /// Counts a clip in and wakes the model if needed. A failed wake only
    /// warns: the clip then fails on its own and can be retried, and the
    /// next one tries to wake the server again.
    pub(super) async fn begin(self: &Arc<Self>) -> Clip {
        {
            let mut activity = self.activity();
            activity.in_flight += 1;
            activity.generation += 1;
        }
        let clip = Clip(self.clone());

        let mut asleep = self.asleep.lock().await;
        if !*asleep {
            return clip;
        }
        match self.post(&self.wake_url).await {
            Ok(()) => *asleep = false,
            Err(e) => eprintln!("transcription: could not wake the model: {e}"),
        }
        clip
    }

    fn arm(self: &Arc<Self>, generation: u64) {
        if self.unsupported.load(Ordering::Relaxed) {
            return;
        }
        // A clip dropped while the runtime shuts down has nothing to arm.
        let Ok(runtime) = tokio::runtime::Handle::try_current() else {
            return;
        };

        let this = self.clone();
        runtime.spawn(async move {
            tokio::time::sleep(this.idle).await;
            this.sleep_if_idle(generation).await;
        });
    }

    /// A failed sleep re-arms, since at startup vLLM may still be loading,
    /// unless the server has no sleep mode at all.
    async fn sleep_if_idle(self: &Arc<Self>, generation: u64) {
        let mut asleep = self.asleep.lock().await;
        if *asleep || !self.idle_since(generation) {
            return;
        }

        match self.post(&self.sleep_url).await {
            Ok(()) => *asleep = true,
            Err(e) if e.status() == Some(StatusCode::NOT_FOUND) => {
                eprintln!(
                    "transcription: the server has no sleep mode, so the model stays loaded \
                     (start vLLM with --enable-sleep-mode and VLLM_SERVER_DEV_MODE=1)"
                );
                self.unsupported.store(true, Ordering::Relaxed);
            }
            Err(e) => {
                eprintln!("transcription: could not put the model to sleep: {e}");
                self.arm(generation);
            }
        }
    }

    fn idle_since(&self, generation: u64) -> bool {
        let activity = self.activity();
        activity.in_flight == 0 && activity.generation == generation
    }

    // The counters stay consistent even if a holder panicked.
    fn activity(&self) -> std::sync::MutexGuard<'_, Activity> {
        self.activity.lock().unwrap_or_else(PoisonError::into_inner)
    }

    async fn post(&self, url: &reqwest::Url) -> reqwest::Result<()> {
        self.client
            .post(url.clone())
            .send()
            .await?
            .error_for_status()?;
        Ok(())
    }
}

impl Drop for Clip {
    fn drop(&mut self) {
        let mut activity = self.0.activity();
        activity.in_flight -= 1;
        if activity.in_flight == 0 {
            self.0.arm(activity.generation);
        }
    }
}
