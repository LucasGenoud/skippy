//! The reminder scheduler: finds due note and checklist-item reminders, claims
//! each one, and delivers it to the note's participants.

use std::time::Duration;

use chrono::{DateTime, Datelike, Months, Utc};

use super::{
    Notification, item_reminder_notification, notifications_enabled, reminder_notification,
    send_configured,
};
use crate::AppState;
use crate::store::RepoResult;

/// How often the background scheduler looks for due reminders.
const REMINDER_SWEEP_SECS: u64 = 30;

/// Calculate the first future occurrence of a recurring reminder. Recurrence
/// is based on the reminder's RFC3339 offset. Missed occurrences coalesce into
/// one catch-up delivery; the next scheduled occurrence is always in the
/// future.
pub(super) fn next_recurring_reminder(reminder_at: &str, repeat: &str, now: DateTime<Utc>) -> Option<String> {
    let due = DateTime::parse_from_rfc3339(reminder_at).ok()?;
    let now = now.with_timezone(due.offset());

    let advance = |months: u32| due.checked_add_months(Months::new(months));
    let mut next = match repeat {
        "daily" => {
            let days = now.signed_duration_since(due).num_days().max(0) + 1;
            due.checked_add_signed(chrono::Duration::days(days))?
        }
        "weekly" => {
            let weeks = now.signed_duration_since(due).num_weeks().max(0) + 1;
            due.checked_add_signed(chrono::Duration::weeks(weeks))?
        }
        "monthly" => {
            let months = (now.year() - due.year()) * 12 + now.month() as i32 - due.month() as i32;
            let months = months.max(1) as u32;
            let mut next = advance(months)?;
            if next <= now {
                next = advance(months + 1)?;
            }
            next
        }
        "yearly" => {
            let years = now.year() - due.year();
            let years = years.max(1) as u32;
            let mut next = advance(years * 12)?;
            if next <= now {
                next = advance((years + 1) * 12)?;
            }
            next
        }
        _ => return None,
    };
    // Daily and weekly use exact-duration arithmetic, so this only matters
    // for a future clock skew. It also protects callers if this helper gains
    // additional cadence kinds later.
    while next <= now {
        next = match repeat {
            "daily" => next.checked_add_signed(chrono::Duration::days(1))?,
            "weekly" => next.checked_add_signed(chrono::Duration::weeks(1))?,
            "monthly" => next.checked_add_months(Months::new(1))?,
            "yearly" => next.checked_add_months(Months::new(12))?,
            _ => return None,
        };
    }
    Some(next.to_rfc3339())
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
        let recurring = note.reminder_repeat.is_some();
        let claimed = match note.reminder_repeat.as_deref() {
            Some(repeat) => {
                let Some(next) = next_recurring_reminder(reminder_at, repeat, now_utc) else {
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
        if recurring {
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
        let settings = match state.repo.settings_for_user(&user_id).await {
            Ok(settings) => settings,
            Err(error) => {
                state.report_background_failure("reminder_settings", &format!("{error:?}"));
                continue;
            }
        };
        // Overlaid, not read raw: a connector key the operator pinned through
        // the environment (an SMTP server, say) has to reach the sweep, or it
        // would apply everywhere in the app except where reminders are
        // actually delivered.
        let settings = state.managed.overlay(settings.as_deref());
        if !notifications_enabled(&settings) {
            continue;
        }
        for error in send_configured(&state.notifiers, &settings, notification).await {
            state.report_background_failure("reminder_delivery", &error);
        }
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
        let recurring = entry.reminder_repeat.is_some();
        let claimed = match entry.reminder_repeat.as_deref() {
            Some(repeat) => {
                let Some(next) = next_recurring_reminder(&entry.reminder_at, repeat, now_utc)
                else {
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
        if recurring {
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
