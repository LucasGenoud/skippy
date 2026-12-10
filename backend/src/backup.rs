//! Nightly backups of the whole server, and the command that restores one.
//!
//! ```text
//! BACKUP_DIR/
//!   skippy-20261210-030000Z.db   one copy of the database per run (UTC)
//!   skippy-20261211-030000Z.db
//!   attachments/<id>             each file once, shared by every copy
//! ```
//!
//! A copy gets its final name only once it is verified and its attachments
//! are saved, so anything named like a backup is one.

use std::collections::{BTreeSet, HashSet};
use std::fs::{File, TryLockError};
use std::path::{Path, PathBuf};
use std::time::Duration;

use chrono::{DateTime, Datelike, Days, Local, NaiveDateTime, NaiveTime, TimeZone, Utc};

use crate::AppState;
use crate::files::FileStore;
use crate::store::sqlite::SqliteRepository;
use crate::store::sqlite_backup::{attachment_ids, verify_database};

const DEFAULT_TIME: &str = "03:00";
const DEFAULT_KEEP_DAILY: usize = 7;
const DEFAULT_KEEP_WEEKLY: usize = 4;
const NAME_FORMAT: &str = "skippy-%Y%m%d-%H%M%SZ.db";
const ATTACHMENTS: &str = "attachments";
/// Marks a file still being written.
const PARTIAL: &str = ".partial";
/// The name `restore` takes for the newest backup.
pub const LATEST: &str = "latest";
const CHECK_INTERVAL: Duration = Duration::from_secs(60);
const RETRY_AFTER: Duration = Duration::from_secs(60 * 60);

#[derive(Debug, Clone)]
pub struct BackupConfig {
    pub dir: PathBuf,
    /// When to run, on the server's clock.
    pub time: NaiveTime,
    pub keep_daily: usize,
    pub keep_weekly: usize,
}

impl BackupConfig {
    /// `None` when backups are off: no `BACKUP_DIR`, or `BACKUP_TIME=off`.
    pub fn from_lookup(
        lookup: impl Fn(&str) -> Option<String>,
    ) -> anyhow::Result<Option<BackupConfig>> {
        let get = |key: &str| {
            lookup(key)
                .map(|value| value.trim().to_string())
                .filter(|value| !value.is_empty())
        };
        let count = |key: &str, default: usize| match get(key) {
            Some(value) => value
                .parse()
                .map_err(|_| anyhow::anyhow!("{key} must be a number, not '{value}'")),
            None => Ok(default),
        };

        let Some(dir) = get("BACKUP_DIR") else {
            return Ok(None);
        };
        let time = get("BACKUP_TIME").unwrap_or_else(|| DEFAULT_TIME.to_string());
        if time.eq_ignore_ascii_case("off") {
            return Ok(None);
        }
        Ok(Some(BackupConfig {
            dir: dir.into(),
            time: NaiveTime::parse_from_str(&time, "%H:%M").map_err(|_| {
                anyhow::anyhow!("BACKUP_TIME must be a time such as 03:00, or off, not '{time}'")
            })?,
            keep_daily: count("BACKUP_KEEP_DAILY", DEFAULT_KEEP_DAILY)?,
            keep_weekly: count("BACKUP_KEEP_WEEKLY", DEFAULT_KEEP_WEEKLY)?,
        }))
    }
}

#[derive(Debug)]
pub struct BackupReport {
    pub file: PathBuf,
    /// Attachments copied by this run.
    pub copied: usize,
    /// Attachments the database refers to but storage could not supply.
    pub missing: usize,
    /// Old backups deleted.
    pub pruned: usize,
}

#[derive(Debug)]
pub struct RestoreReport {
    pub file: PathBuf,
    /// Where the replaced database went, when there was one.
    pub previous: Option<PathBuf>,
    /// Attachments put back.
    pub restored: usize,
    /// Attachments neither storage nor the backup has.
    pub missing: usize,
}

// ---------------------------------------------------------------------------
// Backing up

/// Runs backups in the background for as long as the server does.
pub fn spawn_backups(state: AppState, db: PathBuf, config: BackupConfig) {
    tokio::spawn(async move {
        loop {
            let pause = match run_when_due(&state, &db, &config).await {
                Ok(()) => CHECK_INTERVAL,
                Err(error) => {
                    state.report_background_failure("backup", &format!("{error:#}"));
                    RETRY_AFTER
                }
            };
            tokio::time::sleep(pause).await;
        }
    });
}

async fn run_when_due(state: &AppState, db: &Path, config: &BackupConfig) -> anyhow::Result<()> {
    let newest = list(&config.dir).await?.pop().map(|backup| backup.taken);
    if !is_due(newest, &Local::now(), config.time) {
        return Ok(());
    }
    let report = run(&state.repo, state.files.as_ref(), db, config, Utc::now()).await?;
    crate::telemetry::event(
        if report.missing > 0 { "warn" } else { "info" },
        "backup_finished",
        serde_json::json!({
            "file": report.file.display().to_string(),
            "attachments_copied": report.copied,
            "attachments_missing": report.missing,
            "old_backups_deleted": report.pruned,
        }),
    );
    Ok(())
}

/// Whether the latest scheduled time has passed without a backup since, which
/// is also how one missed while the server was off is caught up.
fn is_due<Tz: TimeZone>(
    newest: Option<DateTime<Utc>>,
    now: &DateTime<Tz>,
    time: NaiveTime,
) -> bool {
    let Some(newest) = newest else {
        return true;
    };
    let today = now.date_naive();
    [Some(today), today.checked_sub_days(Days::new(1))]
        .into_iter()
        .flatten()
        // A time skipped when clocks go forward waits for the next day.
        .filter_map(|day| {
            now.timezone()
                .from_local_datetime(&day.and_time(time))
                .earliest()
        })
        .find(|scheduled| scheduled <= now)
        .is_some_and(|scheduled| newest < scheduled.to_utc())
}

/// Takes one backup, then deletes those no longer wanted.
pub async fn run(
    repo: &SqliteRepository,
    files: &dyn FileStore,
    db: &Path,
    config: &BackupConfig,
    now: DateTime<Utc>,
) -> anyhow::Result<BackupReport> {
    // Copied beside the database first: writes wait while the copy is made,
    // and the backup folder may be a slow network drive.
    let staging = with_suffix(db, ".backup-partial");
    let partial = config.dir.join(format!("skippy{PARTIAL}"));
    let result = take(repo, files, config, now, &staging, &partial).await;
    for leftover in [&staging, &partial] {
        let _ = tokio::fs::remove_file(leftover).await;
    }
    let mut report = result?;
    report.pruned = prune(config).await?;
    Ok(report)
}

async fn take(
    repo: &SqliteRepository,
    files: &dyn FileStore,
    config: &BackupConfig,
    now: DateTime<Utc>,
    staging: &Path,
    partial: &Path,
) -> anyhow::Result<BackupReport> {
    // A run that was cut short leaves its copy, which the next cannot write over.
    remove_if_present(staging).await?;
    repo.copy_database(staging).await?;
    let attachments = verify_database(staging).await?;
    tokio::fs::copy(staging, partial).await?;
    File::options().write(true).open(partial)?.sync_all()?;

    let blobs = config.dir.join(ATTACHMENTS);
    tokio::fs::create_dir_all(&blobs).await?;
    let (mut copied, mut missing) = (0, 0);
    for id in attachments {
        let target = blobs.join(blob_name(&id)?);
        if tokio::fs::try_exists(&target).await? {
            continue;
        }
        let Some(bytes) = files.read(&id).await else {
            missing += 1;
            continue;
        };
        let unfinished = with_suffix(&target, PARTIAL);
        tokio::fs::write(&unfinished, bytes).await?;
        tokio::fs::rename(&unfinished, &target).await?;
        copied += 1;
    }

    let file = config.dir.join(now.format(NAME_FORMAT).to_string());
    tokio::fs::rename(partial, &file).await?;
    Ok(BackupReport {
        file,
        copied,
        missing,
        pruned: 0,
    })
}

/// Deletes the backups retention no longer keeps, then every saved attachment
/// none of the remaining ones refers to.
async fn prune(config: &BackupConfig) -> anyhow::Result<usize> {
    let backups = list(&config.dir).await?;
    let taken: Vec<_> = backups.iter().map(|backup| backup.taken).collect();
    let kept = keep(&taken, config.keep_daily, config.keep_weekly);

    let mut pruned = 0;
    let mut wanted = HashSet::new();
    // A kept backup that cannot be read may still need any of the files.
    let mut all_read = true;
    for backup in &backups {
        if !kept.contains(&backup.taken) {
            tokio::fs::remove_file(&backup.path).await?;
            pruned += 1;
            continue;
        }
        match attachment_ids(&backup.path).await {
            Ok(ids) => wanted.extend(ids),
            Err(error) => {
                all_read = false;
                crate::telemetry::event(
                    "warn",
                    "backup_unreadable",
                    serde_json::json!({
                        "file": backup.path.display().to_string(),
                        "error": format!("{error:#}"),
                    }),
                );
            }
        }
    }
    if !all_read {
        return Ok(pruned);
    }

    let mut entries = tokio::fs::read_dir(config.dir.join(ATTACHMENTS)).await?;
    while let Some(entry) = entries.next_entry().await? {
        let name = entry.file_name();
        if !name.to_str().is_some_and(|name| wanted.contains(name)) {
            tokio::fs::remove_file(entry.path()).await?;
        }
    }
    Ok(pruned)
}

/// The backups to keep: the last one of each of the newest `daily` days and
/// of the newest `weekly` weeks that have any. Counting days that have a
/// backup, not days gone by, keeps them all safe while the server is off.
fn keep(taken: &[DateTime<Utc>], daily: usize, weekly: usize) -> HashSet<DateTime<Utc>> {
    let mut newest_first = taken.to_vec();
    newest_first.sort_unstable_by(|a, b| b.cmp(a));
    let mut kept: HashSet<_> = newest_first.first().copied().into_iter().collect();
    let mut days = BTreeSet::new();
    let mut weeks = BTreeSet::new();
    for at in newest_first {
        let week = (at.iso_week().year(), at.iso_week().week());
        let first_of_day = days.len() < daily && days.insert(at.date_naive());
        let first_of_week = weeks.len() < weekly && weeks.insert(week);
        if first_of_day || first_of_week {
            kept.insert(at);
        }
    }
    kept
}

// ---------------------------------------------------------------------------
// Restoring

/// Puts the database and its attachments back as they were in `name`, a file
/// in the backup folder or [`LATEST`]. The server must be stopped.
pub async fn restore(
    db: &Path,
    files: &dyn FileStore,
    dir: &Path,
    name: &str,
) -> anyhow::Result<RestoreReport> {
    let mut backups = list(dir).await?;
    let backup = if name == LATEST {
        backups.pop()
    } else {
        backups.into_iter().find(|backup| backup.name() == name)
    };
    let Some(backup) = backup else {
        anyhow::bail!("no backup named '{name}' in {}", dir.display());
    };
    let _lock = lock_for_restore(db)?;

    // The current database is only touched once everything else is in place.
    let incoming = with_suffix(db, ".restore-partial");
    let result = replace(db, files, dir, &backup, &incoming).await;
    let _ = tokio::fs::remove_file(&incoming).await;
    result
}

async fn replace(
    db: &Path,
    files: &dyn FileStore,
    dir: &Path,
    backup: &Backup,
    incoming: &Path,
) -> anyhow::Result<RestoreReport> {
    tokio::fs::copy(&backup.path, incoming).await?;
    File::options().write(true).open(incoming)?.sync_all()?;
    let attachments = verify_database(incoming).await?;

    let (mut restored, mut missing) = (0, 0);
    for id in attachments {
        let saved = tokio::fs::read(dir.join(ATTACHMENTS).join(blob_name(&id)?))
            .await
            .ok();
        let current = files.read(&id).await;
        match (saved, current) {
            (Some(saved), current) if current.as_deref() != Some(&saved[..]) => {
                files.save(&id, &saved).await?;
                restored += 1;
            }
            (None, None) => missing += 1,
            _ => {}
        }
    }

    let previous = set_aside(db).await?;
    if let Err(error) = tokio::fs::rename(incoming, db).await {
        if let Some(previous) = &previous {
            tokio::fs::rename(previous, db).await?;
        }
        return Err(error.into());
    }
    Ok(RestoreReport {
        file: backup.path.clone(),
        previous,
        restored,
        missing,
    })
}

/// Renames the current database, with the files SQLite keeps beside it: left
/// behind, they would be applied to the restored one.
async fn set_aside(db: &Path) -> anyhow::Result<Option<PathBuf>> {
    if !tokio::fs::try_exists(db).await? {
        return Ok(None);
    }
    let stamp = Utc::now()
        .format(".before-restore-%Y%m%d-%H%M%SZ")
        .to_string();
    let aside = with_suffix(db, &stamp);
    for sidecar in ["-journal", "-wal", "-shm"] {
        let from = with_suffix(db, sidecar);
        if tokio::fs::try_exists(&from).await? {
            tokio::fs::rename(from, with_suffix(&aside, sidecar)).await?;
        }
    }
    tokio::fs::rename(db, &aside).await?;
    Ok(Some(aside))
}

/// Marks the database as in use, so it cannot be restored over, until the
/// returned file is dropped.
pub fn lock_database(db: &Path) -> anyhow::Result<File> {
    let file = lock_file(db)?;
    match file.try_lock_shared() {
        Err(TryLockError::WouldBlock) => anyhow::bail!("a backup is being restored"),
        // Some network drives have no locks. Serving matters more.
        Ok(()) | Err(TryLockError::Error(_)) => Ok(file),
    }
}

fn lock_for_restore(db: &Path) -> anyhow::Result<File> {
    let file = lock_file(db)?;
    match file.try_lock() {
        Ok(()) => Ok(file),
        Err(TryLockError::WouldBlock) => {
            anyhow::bail!("Skippy is still running. Stop it, then restore again.")
        }
        Err(TryLockError::Error(error)) => Err(error.into()),
    }
}

fn lock_file(db: &Path) -> anyhow::Result<File> {
    Ok(File::options()
        .create(true)
        .truncate(false)
        .write(true)
        .open(with_suffix(db, ".lock"))?)
}

// ---------------------------------------------------------------------------
// The backup folder

#[derive(Debug)]
pub struct Backup {
    pub path: PathBuf,
    pub taken: DateTime<Utc>,
}

impl Backup {
    /// The name `restore` knows it by.
    pub fn name(&self) -> String {
        self.taken.format(NAME_FORMAT).to_string()
    }
}

/// Every backup in `dir`, oldest first. Other files are ignored.
pub async fn list(dir: &Path) -> anyhow::Result<Vec<Backup>> {
    let mut entries = tokio::fs::read_dir(dir)
        .await
        .map_err(|error| anyhow::anyhow!("backup folder {}: {error}", dir.display()))?;
    let mut backups = Vec::new();
    while let Some(entry) = entries.next_entry().await? {
        let name = entry.file_name();
        let taken = name
            .to_str()
            .and_then(|name| NaiveDateTime::parse_from_str(name, NAME_FORMAT).ok());
        if let Some(taken) = taken {
            backups.push(Backup {
                path: entry.path(),
                taken: taken.and_utc(),
            });
        }
    }
    backups.sort_by_key(|backup| backup.taken);
    Ok(backups)
}

/// Attachment ids are server-made, but never trust one as a file name.
fn blob_name(id: &str) -> anyhow::Result<&str> {
    let safe = !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-');
    if !safe {
        anyhow::bail!("unexpected attachment id '{id}'");
    }
    Ok(id)
}

async fn remove_if_present(path: &Path) -> anyhow::Result<()> {
    if tokio::fs::try_exists(path).await? {
        tokio::fs::remove_file(path).await?;
    }
    Ok(())
}

fn with_suffix(path: &Path, suffix: &str) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(suffix);
    name.into()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn at(value: &str) -> DateTime<Utc> {
        value.parse().unwrap()
    }

    fn config(values: &[(&str, &str)]) -> anyhow::Result<Option<BackupConfig>> {
        BackupConfig::from_lookup(|key| {
            values
                .iter()
                .find(|(name, _)| *name == key)
                .map(|(_, value)| value.to_string())
        })
    }

    #[test]
    fn settings_have_defaults_and_refuse_nonsense() {
        assert!(config(&[]).unwrap().is_none());
        assert!(
            config(&[("BACKUP_DIR", "/b"), ("BACKUP_TIME", "Off")])
                .unwrap()
                .is_none()
        );

        let defaults = config(&[("BACKUP_DIR", "/b"), ("BACKUP_TIME", "")])
            .unwrap()
            .unwrap();
        assert_eq!(defaults.time, NaiveTime::from_hms_opt(3, 0, 0).unwrap());
        assert_eq!((defaults.keep_daily, defaults.keep_weekly), (7, 4));

        assert!(config(&[("BACKUP_DIR", "/b"), ("BACKUP_TIME", "noon")]).is_err());
        assert!(config(&[("BACKUP_DIR", "/b"), ("BACKUP_KEEP_DAILY", "-1")]).is_err());
    }

    #[test]
    fn a_backup_is_due_once_its_time_has_passed() {
        let three = NaiveTime::from_hms_opt(3, 0, 0).unwrap();
        let due = |newest: Option<&str>, now: &str| is_due(newest.map(at), &at(now), three);

        assert!(due(None, "2026-12-10T12:00:00Z"), "the first one");
        assert!(due(Some("2026-12-09T03:00:10Z"), "2026-12-10T03:00:00Z"));
        assert!(!due(Some("2026-12-09T03:00:10Z"), "2026-12-10T02:59:00Z"));
        assert!(!due(Some("2026-12-10T03:00:10Z"), "2026-12-10T23:00:00Z"));
        assert!(
            due(Some("2026-12-01T03:00:00Z"), "2026-12-10T01:00:00Z"),
            "missed while off"
        );
    }

    #[test]
    fn keeps_recent_days_and_the_last_of_each_week() {
        // Daily backups for November 2026, whose Sundays are 1, 8, 15, 22, 29.
        let taken: Vec<_> = (1..=30)
            .map(|day| at(&format!("2026-11-{day:02}T03:00:00Z")))
            .collect();
        let mut days: Vec<_> = keep(&taken, 3, 4).iter().map(|at| at.day()).collect();
        days.sort_unstable();
        assert_eq!(days, [15, 22, 28, 29, 30]);
    }

    #[test]
    fn never_deletes_everything() {
        let old = [at("2020-01-01T03:00:00Z"), at("2020-01-02T03:00:00Z")];
        assert_eq!(keep(&old, 7, 4).len(), 2, "however long the server was off");
        assert_eq!(keep(&old, 0, 0), HashSet::from([old[1]]));
    }
}
