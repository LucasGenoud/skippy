//! The reminder scheduler: finds due note and checklist-item reminders, claims
//! each one, and delivers it to the note's participants.

use std::time::Duration;

use chrono::Utc;

use super::{
    Notification, hold_unconfirmed, item_reminder_notification, notifications_enabled, reminder_notification,
    send_configured,
};
use crate::AppState;
use crate::repeat::Repeat;
use crate::store::RepoResult;

/// How often the background scheduler looks for due reminders.
const REMINDER_SWEEP_SECS: u64 = 30;

/// The repeat that moves a reminder on by itself once it fires. One counted
/// from completion fires once, like a one-shot, and waits for its note to be
/// marked done.
fn scheduled_repeat(repeat: Option<&str>) -> Option<Repeat> {
    repeat
        .and_then(Repeat::parse)
        .filter(|repeat| !repeat.is_after_done())
}

/// One scheduler pass: find due, unfired reminders and push them to every
/// participant with a configured channel. Each one-shot reminder is marked
/// fired, while a recurring one atomically advances to its next future
/// occurrence, *before* delivery. That keeps delivery at-most-once: a broken
/// channel can't wedge the sweep into resending forever. Delivery failures are
/// logged and dropped.
pub async fn sweep_due_reminders(state: &AppState) {
    let now_utc = Utc::now();
    let now = now_utc.to_rfc3339();
    let due = match state.repo.due_reminders(&now).await {
        Ok(due) => due,
        Err(e) => {
            state.report_background_failure("reminder_sweep", &format!("{e:?}"));
            return;
        }
    };
    for note in due {
        let Some(reminder_at) = note.reminder_at.as_deref() else {
            continue;
        };
        let repeat = scheduled_repeat(note.reminder_repeat.as_deref());
        let claimed = match repeat {
            Some(repeat) => {
                let Some(next) = repeat.next_after(reminder_at, now_utc) else {
                    continue;
                };
                state
                    .repo
                    .advance_recurring_reminder(&note.id, reminder_at, &next, &now)
                    .await
            }
            None => {
                state
                    .repo
                    .mark_reminder_fired(&note.id, reminder_at, &now)
                    .await
            }
        };
        if !claim_won(state, "reminder_claim", claimed) {
            continue;
        }
        // The recurrence advance changes the note's visible due time. Nudge
        // every participant so their clients re-arm the new local alarm.
        if repeat.is_some() {
            state.notify_note(&note.id).await;
        }
        deliver_to_participants(state, &note.id, &reminder_notification(&note)).await;
    }
}

/// Whether this sweep may deliver a reminder it tried to claim. A failed claim
/// is left for the next sweep rather than risk sending without an atomic claim
/// (= resending every 30s).
fn claim_won(state: &AppState, operation: &'static str, claimed: RepoResult<bool>) -> bool {
    claimed.unwrap_or_else(|error| {
        state.report_background_failure(operation, &format!("{error:?}"));
        false
    })
}

/// Push one rendered notification to every participant of a note who has a
/// channel configured and notifications switched on. Shared by both sweeps, so
/// a note reminder and an item reminder reach exactly the same audience.
async fn deliver_to_participants(state: &AppState, note_id: &str, notification: &Notification) {
    let participants = match state.repo.participant_ids(note_id).await {
        Ok(participants) => participants,
        Err(error) => {
            state.report_background_failure("reminder_participants", &format!("{error:?}"));
            return;
        }
    };
    for user_id in participants {
        deliver_to_user(state, &user_id, notification).await;
    }
}

/// Push one rendered notification through every channel `user_id` configured,
/// unless they switched notifications off.
pub async fn deliver_to_user(state: &AppState, user_id: &str, notification: &Notification) {
    let settings = match state.repo.settings_for_user(user_id).await {
        Ok(settings) => settings,
        Err(error) => {
            state.report_background_failure("notification_settings", &format!("{error:?}"));
            return;
        }
    };
    // Overlaid, not read raw: a connector key the operator pinned through
    // the environment (an SMTP server, say) has to reach delivery, or it
    // would apply everywhere in the app except where notifications are
    // actually sent.
    let mut settings = state.managed.overlay(settings.as_deref());
    if !notifications_enabled(&settings) {
        return;
    }
    if let Err(error) = hold_unconfirmed(state, user_id, &mut settings).await {
        state.report_background_failure("notification_recipient", &format!("{error:?}"));
        return;
    }
    for error in send_configured(&state.notifiers, &settings, notification).await {
        state.report_background_failure("notification_delivery", &error);
    }
}

/// One scheduler pass over checklist-item reminders. Mirrors
/// [`sweep_due_reminders`], including claiming before delivery so a broken
/// channel cannot wedge the sweep into resending forever.
pub async fn sweep_due_item_reminders(state: &AppState) {
    let now_utc = Utc::now();
    let now = now_utc.to_rfc3339();
    let due = match state.repo.due_item_reminders(&now).await {
        Ok(due) => due,
        Err(e) => {
            state.report_background_failure("item_reminder_sweep", &format!("{e:?}"));
            return;
        }
    };
    for entry in due {
        // An item reminder belongs to an item that exists and is unchecked.
        // `update_note` prunes the rest inside the write that breaks the rule;
        // this is the self-healing path for a row that got past it (a
        // database touched by an older build, say), and it deletes rather
        // than delivers.
        let live = entry
            .note
            .items
            .iter()
            .any(|item| item.id == entry.item_id && !item.done);
        if !live {
            if let Err(error) = state
                .repo
                .clear_item_reminder(&entry.note.id, &entry.item_id)
                .await
            {
                state.report_background_failure("item_reminder_prune", &format!("{error:?}"));
            }
            continue;
        }
        let repeat = scheduled_repeat(entry.reminder_repeat.as_deref());
        let claimed = match repeat {
            Some(repeat) => {
                let Some(next) = repeat.next_after(&entry.reminder_at, now_utc) else {
                    continue;
                };
                state
                    .repo
                    .advance_recurring_item_reminder(
                        &entry.note.id,
                        &entry.item_id,
                        &entry.reminder_at,
                        &next,
                    )
                    .await
            }
            None => {
                state
                    .repo
                    .mark_item_reminder_fired(
                        &entry.note.id,
                        &entry.item_id,
                        &entry.reminder_at,
                        &now,
                    )
                    .await
            }
        };
        if !claim_won(state, "item_reminder_claim", claimed) {
            continue;
        }
        // The advance moved a due time the clients can see, so they have to
        // re-arm; the note-level sweep nudges for the same reason.
        if repeat.is_some() {
            state.notify_note(&entry.note.id).await;
        }
        let notification = item_reminder_notification(&entry.note, &entry.item_id);
        deliver_to_participants(state, &entry.note.id, &notification).await;
    }
}

/// Run [`sweep_due_reminders`] forever on a fixed cadence. Spawned once at
/// startup; the first pass runs immediately, catching up on anything that
/// came due while the server was down.
pub fn spawn_reminder_scheduler(state: AppState) {
    tokio::spawn(async move {
        loop {
            sweep_due_reminders(&state).await;
            sweep_due_item_reminders(&state).await;
            tokio::time::sleep(Duration::from_secs(REMINDER_SWEEP_SECS)).await;
        }
    });
}
