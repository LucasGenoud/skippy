//! How a reminder repeats, as stored in `reminder_repeat`:
//!
//! ```text
//!   weekdays                 Monday to Friday
//!   <unit>[:<every>][:done]  weekly, weekly:2, daily:3:done
//! ```
//!
//! `done` counts from when the note is marked done instead of from the due
//! time, so only a client moves such a reminder on. The clients read the same
//! syntax (`models/reminder_repeat.dart`, `lib/models/reminder-repeat.ts`).

use chrono::{DateTime, Datelike, Days, FixedOffset, Months, Utc, Weekday};

const MAX_EVERY: u32 = 99;
const DAYS_PER_WEEK: u32 = 7;
const MONTHS_PER_YEAR: u32 = 12;
const WEEKDAYS: &str = "weekdays";
const AFTER_DONE: &str = "done";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Step {
    Weekdays,
    Days(u32),
    Months(u32),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Repeat {
    step: Step,
    after_done: bool,
}

impl Repeat {
    /// Reads the stored form, or `None` when it is not one a client writes.
    pub fn parse(value: &str) -> Option<Self> {
        if value == WEEKDAYS {
            return Some(Self {
                step: Step::Weekdays,
                after_done: false,
            });
        }
        let mut parts = value.split(':');
        let unit = parts.next()?;
        let mut rest = parts.next();
        let mut every = 1;
        if let Some(count) = rest.filter(|part| *part != AFTER_DONE) {
            every = count.parse().ok()?;
            // One spelling per cadence: "weekly:1" and "weekly:02" are not it.
            if !(2..=MAX_EVERY).contains(&every) || every.to_string() != count {
                return None;
            }
            rest = parts.next();
        }
        let after_done = match rest {
            None => false,
            Some(AFTER_DONE) => true,
            Some(_) => return None,
        };
        if parts.next().is_some() {
            return None;
        }
        let step = match unit {
            "daily" => Step::Days(every),
            "weekly" => Step::Days(every * DAYS_PER_WEEK),
            "monthly" => Step::Months(every),
            "yearly" => Step::Months(every * MONTHS_PER_YEAR),
            _ => return None,
        };
        Some(Self { step, after_done })
    }

    /// Whether the next turn waits for the note to be marked done.
    pub fn is_after_done(self) -> bool {
        self.after_done
    }

    /// The first turn after `now` of a reminder due at `reminder_at`, on the
    /// calendar of that timestamp's own offset. Missed turns coalesce into the
    /// one delivery the caller is making.
    pub fn next_after(self, reminder_at: &str, now: DateTime<Utc>) -> Option<String> {
        let due = DateTime::parse_from_rfc3339(reminder_at).ok()?;
        let now = now.with_timezone(due.offset());
        let mut turn = self.turns_before(due, now) + 1;
        loop {
            // Always counted from the first due time, so Jan 31 comes back to
            // the 31st after a short month within one catch-up.
            let next = self.nth(due, turn)?;
            if next > now && self.lands_on(next) {
                return Some(next.to_rfc3339());
            }
            turn += 1;
        }
    }

    /// A turn count that is never past `now`, so catching up on a long outage
    /// does not walk every turn in between.
    fn turns_before(self, due: DateTime<FixedOffset>, now: DateTime<FixedOffset>) -> u32 {
        let elapsed = match self.step {
            Step::Weekdays => (now - due).num_days(),
            Step::Days(days) => (now - due).num_days() / i64::from(days),
            Step::Months(months) => {
                let years = i64::from(now.year() - due.year()) * i64::from(MONTHS_PER_YEAR);
                let elapsed = years + i64::from(now.month()) - i64::from(due.month());
                // The last month may not be over yet.
                (elapsed - 1) / i64::from(months)
            }
        };
        u32::try_from(elapsed.max(0)).unwrap_or(0)
    }

    fn nth(self, due: DateTime<FixedOffset>, turn: u32) -> Option<DateTime<FixedOffset>> {
        match self.step {
            Step::Weekdays => due.checked_add_days(Days::new(turn.into())),
            Step::Days(days) => {
                due.checked_add_days(Days::new(u64::from(days) * u64::from(turn)))
            }
            Step::Months(months) => {
                due.checked_add_months(Months::new(months.checked_mul(turn)?))
            }
        }
    }

    fn lands_on(self, day: DateTime<FixedOffset>) -> bool {
        self.step != Step::Weekdays || !matches!(day.weekday(), Weekday::Sat | Weekday::Sun)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn next(repeat: &str, due: &str, now: &str) -> String {
        let now = DateTime::parse_from_rfc3339(now).unwrap().to_utc();
        Repeat::parse(repeat).unwrap().next_after(due, now).unwrap()
    }

    #[test]
    fn reads_only_the_canonical_spellings() {
        for valid in [
            "daily", "weekly", "monthly", "yearly", "weekdays", "weekly:2", "daily:99",
            "monthly:done", "weekly:2:done",
        ] {
            assert!(Repeat::parse(valid).is_some(), "{valid}");
        }
        for invalid in [
            "", "hourly", "weekly:", "weekly:0", "weekly:1", "weekly:02", "weekly:100",
            "weekly:-2", "weekly:done:2", "weekly:2:done:x", "weekdays:2", "weekdays:done",
        ] {
            assert!(Repeat::parse(invalid).is_none(), "{invalid}");
        }
        assert!(Repeat::parse("weekly:2:done").unwrap().is_after_done());
        assert!(!Repeat::parse("weekly:2").unwrap().is_after_done());
    }

    #[test]
    fn weekdays_skip_the_weekend_on_the_reminders_own_calendar() {
        // Friday to Monday.
        assert_eq!(
            next("weekdays", "2026-12-18T09:00:00+00:00", "2026-12-18T09:00:10Z"),
            "2026-12-21T09:00:00+00:00"
        );
        // Monday 08:00 in Tokyo is still Sunday in UTC.
        assert_eq!(
            next("weekdays", "2026-12-18T08:00:00+09:00", "2026-12-17T23:00:10Z"),
            "2026-12-21T08:00:00+09:00"
        );
    }

    #[test]
    fn intervals_keep_their_rhythm_through_an_outage() {
        assert_eq!(
            next("weekly:2", "2026-12-01T09:00:00+00:00", "2026-12-01T09:00:10Z"),
            "2026-12-15T09:00:00+00:00"
        );
        assert_eq!(
            next("weekly:2", "2026-12-01T09:00:00+00:00", "2026-12-23T12:00:00Z"),
            "2026-12-29T09:00:00+00:00"
        );
        assert_eq!(
            next("daily", "2026-07-29T09:00:00Z", "2026-08-01T12:00:00Z"),
            "2026-08-02T09:00:00+00:00"
        );
        assert_eq!(
            next("monthly", "2026-01-31T09:00:00Z", "2026-08-01T12:00:00Z"),
            "2026-08-31T09:00:00+00:00"
        );
        assert_eq!(
            next("monthly:3", "2026-01-31T09:00:00+00:00", "2026-05-01T00:00:00Z"),
            "2026-07-31T09:00:00+00:00"
        );
        assert_eq!(
            next("yearly", "2024-02-29T09:00:00+00:00", "2026-01-01T00:00:00Z"),
            "2026-02-28T09:00:00+00:00"
        );
    }
}
