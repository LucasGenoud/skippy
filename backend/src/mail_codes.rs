//! The short codes that prove someone reads an address. Kept in memory: one
//! lives for minutes, and a restart only costs asking for another.

use std::collections::HashMap;
use std::sync::Mutex;
use std::time::{Duration, Instant};

const CODE_TTL: Duration = Duration::from_secs(15 * 60);
/// Six digits, as people expect to copy from a message.
const CODE_RANGE: u32 = 1_000_000;

struct Pending {
    address: String,
    code: String,
    expires: Instant,
}

/// One code per user; asking for another replaces it.
#[derive(Default)]
pub struct MailCodes {
    pending: Mutex<HashMap<String, Pending>>,
}

impl MailCodes {
    pub fn issue(&self, user_id: &str, address: &str) -> String {
        let code = random_code();
        let now = Instant::now();
        let mut pending = self.pending.lock().unwrap();
        pending.retain(|_, entry| entry.expires > now);
        pending.insert(
            user_id.to_string(),
            Pending {
                address: address.to_string(),
                code: code.clone(),
                expires: now + CODE_TTL,
            },
        );
        code
    }

    /// Whether `code` is the one sent to `address`. A match spends it.
    pub fn redeem(&self, user_id: &str, address: &str, code: &str) -> bool {
        let mut pending = self.pending.lock().unwrap();
        let matches = pending.get(user_id).is_some_and(|entry| {
            entry.address == address && entry.code == code && entry.expires > Instant::now()
        });
        if matches {
            pending.remove(user_id);
        }
        matches
    }
}

fn random_code() -> String {
    let mut bytes = [0u8; 8];
    getrandom::fill(&mut bytes).expect("the OS random source is available");
    let number = u64::from_le_bytes(bytes) % u64::from(CODE_RANGE);
    format!("{number:06}")
}
