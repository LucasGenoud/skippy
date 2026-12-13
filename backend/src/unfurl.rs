//! Link "unfurling": fetch a URL server-side and extract Open Graph / HTML
//! metadata (title, description, image, site name, favicon) so the client can
//! render a rich preview card. The Flutter web app can't fetch arbitrary
//! cross-origin pages itself, hence the server does it.
//!
//! HTML is scanned with a small tolerant tag reader; URL parsing and joining
//! use reqwest's existing URL implementation.
//!
//! Because the server fetches user-supplied URLs, `validate_public_http_url`
//! is an SSRF guard: it rejects loopback/private/link-local addresses (and
//! resolves DNS so a public hostname can't point at an internal IP). The env
//! `UNFURL_ALLOW_PRIVATE=1` disables it (self-hosters unfurling
//! internal links; also used by the e2e/localhost tests).

use std::collections::HashSet;
use std::net::SocketAddr;
use std::time::Duration;

use anyhow::{Context, anyhow, bail};
use futures::StreamExt;
use reqwest::header::{ACCEPT, CONTENT_TYPE, HeaderName, LOCATION, USER_AGENT};
use serde::{Deserialize, Serialize};

mod html;
mod images;
#[cfg(test)]
mod tests;

use html::{extract_page_text, find_ci, parse_preview};
use images::{MAX_PREVIEW_IMAGE_BYTES, inline_favicon, inline_raster_image};

/// Metadata extracted from a page, mirrored by the Flutter `LinkPreview` model.
/// Every field except `url` is optional, a bare link still yields a card with
/// the host as its title. Raster preview images are inlined when small enough,
/// which lets Flutter web render them without a cross-origin image request.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LinkPreview {
    pub url: String,
    pub title: Option<String>,
    pub description: Option<String>,
    pub image: Option<String>,
    pub site_name: Option<String>,
    pub favicon: Option<String>,
}

impl LinkPreview {
    /// A minimal preview built only from the URL itself, used when the page
    /// can't be fetched or parsed, so the client always has something to show.
    fn host_only(parsed: &ParsedUrl) -> Self {
        LinkPreview {
            url: parsed.full.clone(),
            title: None,
            description: None,
            image: None,
            site_name: Some(parsed.host.clone()),
            favicon: Some(parsed.resolve("/favicon.ico")),
        }
    }

    /// Whether the page gave anything beyond its address: a fetch that
    /// failed yields a preview without.
    pub fn has_metadata(&self) -> bool {
        self.title.is_some() || self.description.is_some() || self.image.is_some()
    }
}

// Hard cap on how much of a body we'll pull. Metadata lives in `<head>`, and
// big sites (YouTube, etc.) inline hundreds of KB of script/JSON *before* their
// Open Graph tags, so this has to be generous, `read_capped` stops early once
// `</head>` arrives, so the full cap is only ever hit on pages with no head end.
const MAX_BODY_BYTES: usize = 4 * 1024 * 1024;
const MAX_REDIRECTS: usize = 6;

fn client(target: &ParsedUrl) -> anyhow::Result<reqwest::Client> {
    // Resolve once during validation and pin that exact answer into reqwest.
    // Without this, a rebinding DNS server could return a public address to
    // the guard and a private one when the HTTP client resolves again.
    Ok(reqwest::Client::builder()
        .connect_timeout(Duration::from_secs(10))
        .timeout(Duration::from_secs(10))
        .redirect(reqwest::redirect::Policy::none())
        .resolve_to_addrs(&target.host, &target.addrs)
        .build()?)
}

/// Whether the SSRF guard is disabled by env. Read per-call so tests can set it.
pub fn allow_private() -> bool {
    matches!(
        std::env::var("UNFURL_ALLOW_PRIVATE").ok().as_deref(),
        Some("1" | "true" | "yes" | "on")
    )
}

/// Find HTTP(S) links in note text. This intentionally mirrors the client
/// linkifier's permissive "link-shaped run" rule, while URL parsing filters
/// malformed candidates before an automatic summary can fetch anything.
pub fn urls_in(text: &str) -> Vec<String> {
    let mut urls = Vec::new();
    for (_, url) in url_spans(text) {
        if !urls.contains(&url.to_string()) {
            urls.push(url.to_string());
        }
    }
    urls
}

/// Every link candidate in `text` as the byte range it occupies plus its
/// parsed form, in order, by the same rule as [`urls_in`]. Candidates can
/// overlap: "https://www.x" also yields one starting at "www.".
pub fn url_spans(text: &str) -> Vec<(std::ops::Range<usize>, reqwest::Url)> {
    let mut starts = text
        .match_indices("http://")
        .chain(text.match_indices("https://"))
        .chain(text.match_indices("www."))
        .map(|(at, _)| at)
        .collect::<Vec<_>>();
    starts.sort_unstable();
    starts.dedup();
    let mut spans = Vec::new();
    for start in starts {
        if start > 0
            && text[..start]
                .chars()
                .next_back()
                .is_some_and(|ch| ch.is_ascii_alphanumeric() || ch == '_')
        {
            continue;
        }
        let raw = text[start..]
            .split(|ch: char| ch.is_whitespace() || ch == '<' || ch == '>')
            .next()
            .unwrap_or_default()
            .trim_end_matches(['.', ',', ';', ':', '!', '?', '\'', '"', ')', ']', '}']);
        let span = start..start + raw.len();
        let raw = if raw.starts_with("www.") {
            format!("https://{raw}")
        } else {
            raw.to_string()
        };
        let Ok(parsed) = reqwest::Url::parse(&raw) else {
            continue;
        };
        if matches!(parsed.scheme(), "http" | "https") {
            spans.push((span, parsed));
        }
    }
    spans
}

/// Fetch and parse a preview for `raw`. Returns `Err` only when the URL is
/// invalid or blocked by the SSRF guard (→ the handler answers 400); a network
/// or parse failure after a valid URL yields a host-only preview instead, so
/// the client still gets a usable card.
pub async fn preview_for(raw: &str, allow_private: bool) -> anyhow::Result<LinkPreview> {
    let parsed = validate_public_http_url(raw, allow_private).await?;
    let mut preview = match fetch_html(&parsed, allow_private, true).await {
        Ok((final_url, html)) => {
            let base = validate_public_http_url(&final_url, true)
                .await
                .unwrap_or_else(|_| parsed.clone());
            parse_preview(&html, &base)
        }
        Err(_) => LinkPreview::host_only(&parsed),
    };
    // Some sites serve an anti-bot interstitial with a perfectly valid 200
    // response. Treating its `<title>` as page metadata makes a link card less
    // useful than a bare URL (Reddit currently returns "Please wait for
    // verification"). A Reddit permalink still contains the subreddit and a
    // human-readable post slug, so recover those when possible. Other
    // verification pages fall back to the host-only preview.
    if is_verification_preview(&preview) {
        preview =
            reddit_permalink_preview(&parsed).unwrap_or_else(|| LinkPreview::host_only(&parsed));
    }
    // Open Graph images are usually hosted on a CDN without CORS headers.
    // Inline a thumbnail-sized image so Flutter web doesn't drop down to the
    // favicon even though the page supplied a preview image.
    if let Some(image) = preview.image.take() {
        preview.image = Some(
            inline_raster_image(&image, allow_private, MAX_PREVIEW_IMAGE_BYTES)
                .await
                .unwrap_or(image),
        );
    }
    // Inline the favicon as a `data:` URI. Flutter web (CanvasKit) can't render
    // a cross-origin favicon fetched by `Image.network`, favicon servers don't
    // send CORS headers, so the browser taints the fetch and the client falls
    // back to a generic globe. A same-origin data URI renders identically on web
    // and mobile. On any failure we keep the original absolute URL (mobile fetch
    // is unrestricted), so this never regresses the existing behaviour.
    if let Some(fav) = preview.favicon.take() {
        preview.favicon = Some(inline_favicon(&fav, allow_private).await.unwrap_or(fav));
    }
    Ok(preview)
}

/// Fetch the readable text of an HTML page for an explicit summarization
/// request. The same URL validation, DNS pinning, redirect checks, timeouts,
/// and body cap as previews apply.
pub async fn page_text_for(raw: &str, allow_private: bool) -> anyhow::Result<String> {
    let parsed = validate_public_http_url(raw, allow_private).await?;
    let (_, html) = fetch_html(&parsed, allow_private, false).await?;
    let text = extract_page_text(&html);
    if text.is_empty() {
        bail!("page contained no readable text");
    }
    Ok(text)
}

/// Whether a fetched title belongs to a bot-check page instead of the link the
/// user saved. Keep this deliberately narrow: a real article can legitimately
/// discuss verification, but these exact phrases are challenge-page chrome.
fn is_verification_preview(preview: &LinkPreview) -> bool {
    let Some(title) = preview.title.as_deref() else {
        return false;
    };
    let title = title.trim().to_ascii_lowercase();
    title == "reddit - please wait for verification"
        || title == "please wait for verification"
        || title == "just a moment..."
        || title == "just a moment"
        || title == "checking your browser"
}

/// Build a useful, metadata-free preview for a standard Reddit post URL. It
/// only runs after a verification page was detected, never replacing real Open
/// Graph metadata. Reddit's slug loses punctuation and capitalization, but it
/// is much more useful than the bot-check title.
fn reddit_permalink_preview(parsed: &ParsedUrl) -> Option<LinkPreview> {
    if parsed.host != "reddit.com" && !parsed.host.ends_with(".reddit.com") {
        return None;
    }
    let path = parsed.path.split(['?', '#']).next().unwrap_or(&parsed.path);
    let parts: Vec<_> = path.split('/').filter(|part| !part.is_empty()).collect();
    if parts.len() < 5 || !parts[0].eq_ignore_ascii_case("r") || parts[2] != "comments" {
        return None;
    }
    let subreddit = percent_decode(parts[1]);
    let slug = percent_decode(parts[4]).replace(['_', '-'], " ");
    let title = slug.split_whitespace().collect::<Vec<_>>().join(" ");
    if subreddit.is_empty() || title.is_empty() {
        return None;
    }
    let mut chars = title.chars();
    let title = match chars.next() {
        Some(first) => first.to_uppercase().collect::<String>() + chars.as_str(),
        None => return None,
    };
    Some(LinkPreview {
        url: parsed.full.clone(),
        title: Some(title),
        description: None,
        image: None,
        site_name: Some(format!("r/{subreddit} · Reddit")),
        favicon: Some(parsed.resolve("/favicon.ico")),
    })
}

/// Decode percent escapes in a URL path segment. Invalid escapes stay literal;
/// they should not make a safe, already-validated URL lose its host fallback.
fn percent_decode(input: &str) -> String {
    let bytes = input.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%'
            && i + 2 < bytes.len()
            && let (Some(high), Some(low)) = (hex_value(bytes[i + 1]), hex_value(bytes[i + 2]))
        {
            out.push(high * 16 + low);
            i += 3;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

fn hex_value(byte: u8) -> Option<u8> {
    match byte {
        b'0'..=b'9' => Some(byte - b'0'),
        b'a'..=b'f' => Some(byte - b'a' + 10),
        b'A'..=b'F' => Some(byte - b'A' + 10),
        _ => None,
    }
}

// ---------------------------------------------------------------------------
// Fetching

const BOT_USER_AGENT: &str =
    "Mozilla/5.0 (compatible; StickyNotesBot/1.0; +https://sticky-notes.local)";

/// GET `start`, following redirects and re-validating each hop through the
/// SSRF guard. Returns the URL that finally answered and its response.
async fn fetch(
    start: &ParsedUrl,
    allow_private: bool,
    accept: &str,
) -> anyhow::Result<(ParsedUrl, reqwest::Response)> {
    let mut current = start.clone();
    for _ in 0..MAX_REDIRECTS {
        let resp = client(&current)?
            .get(&current.full)
            .header(ACCEPT, accept)
            .header(USER_AGENT, BOT_USER_AGENT)
            .send()
            .await
            .context("request failed")?;
        let status = resp.status();
        if status.is_redirection() {
            let location =
                header_text(&resp, LOCATION).ok_or_else(|| anyhow!("redirect without Location"))?;
            let next = current.resolve(location);
            current = validate_public_http_url(&next, allow_private).await?;
            continue;
        }
        if !status.is_success() {
            bail!("upstream status {status}");
        }
        return Ok((current, resp));
    }
    bail!("too many redirects")
}

fn header_text(resp: &reqwest::Response, name: HeaderName) -> Option<&str> {
    resp.headers().get(name).and_then(|v| v.to_str().ok())
}

async fn fetch_html(
    start: &ParsedUrl,
    allow_private: bool,
    stop_at_head: bool,
) -> anyhow::Result<(String, String)> {
    let (url, resp) = fetch(start, allow_private, "text/html,application/xhtml+xml").await?;
    // Skip non-HTML bodies (images, PDFs, JSON), there's nothing to parse.
    if let Some(ct) = header_text(&resp, CONTENT_TYPE) {
        let ct = ct.to_ascii_lowercase();
        if !ct.is_empty() && !ct.contains("html") && !ct.contains("xml") {
            bail!("non-html content-type: {ct}");
        }
    }
    let bytes = read_capped(resp, MAX_BODY_BYTES, stop_at_head).await?;
    let html = String::from_utf8_lossy(&bytes).into_owned();
    Ok((url.full, html))
}

/// Fetch an image. Returns `(content_type, bytes)`, failing when the body
/// reaches `cap`. Unlike [`fetch_html`] this doesn't stop at `</head>`.
async fn fetch_bytes(
    start: &ParsedUrl,
    allow_private: bool,
    cap: usize,
) -> anyhow::Result<(String, Vec<u8>)> {
    let (_, resp) = fetch(start, allow_private, "image/*").await?;
    let content_type = header_text(&resp, CONTENT_TYPE).unwrap_or("").to_string();
    let mut stream = resp.bytes_stream();
    let mut buf = Vec::new();
    while let Some(chunk) = stream.next().await {
        buf.extend_from_slice(&chunk.context("read body")?);
        if buf.len() >= cap {
            // Larger than any real favicon, treat as unusable and bail so
            // the caller keeps the plain URL rather than inlining a huge blob.
            bail!("image exceeds size cap");
        }
    }
    Ok((content_type, buf))
}

/// Read the body up to `cap` bytes, optionally stopping at the end of `<head>`
/// when the caller only needs preview metadata.
async fn read_capped(
    resp: reqwest::Response,
    cap: usize,
    stop_at_head: bool,
) -> anyhow::Result<Vec<u8>> {
    const HEAD_CLOSE: &[u8] = b"</head>";
    let mut stream = resp.bytes_stream();
    let mut buf = Vec::new();
    let mut scanned: usize = 0; // bytes already searched for </head>
    while let Some(chunk) = stream.next().await {
        buf.extend_from_slice(&chunk.context("read body")?);
        // Search the newly-arrived bytes, backing up by len-1 so a `</head>`
        // straddling a chunk boundary is still matched.
        let from = scanned.saturating_sub(HEAD_CLOSE.len() - 1);
        if stop_at_head && let Some(rel) = find_ci(&buf[from..], HEAD_CLOSE) {
            buf.truncate(from + rel + HEAD_CLOSE.len());
            break;
        }
        scanned = buf.len();
        if buf.len() >= cap {
            buf.truncate(cap);
            break;
        }
    }
    Ok(buf)
}

// ---------------------------------------------------------------------------
// URL parsing + SSRF guard

/// A minimally-parsed absolute http(s) URL.
#[derive(Debug, Clone)]
pub struct ParsedUrl {
    pub host: String,
    /// Absolute request path (leading `/`).
    pub path: String,
    pub full: String,
    /// DNS result checked by the SSRF policy and pinned into reqwest.
    addrs: Vec<SocketAddr>,
}

impl ParsedUrl {
    /// Resolve a possibly-relative reference against this URL.
    pub fn resolve(&self, href: &str) -> String {
        reqwest::Url::parse(&self.full)
            .and_then(|base| base.join(href.trim()))
            .map(String::from)
            .unwrap_or_else(|_| href.trim().to_string())
    }
}

/// Parse `raw` as an absolute http(s) URL and, unless `allow_private`, reject
/// it when the host resolves to any loopback/private/link-local address.
pub async fn validate_public_http_url(raw: &str, allow_private: bool) -> anyhow::Result<ParsedUrl> {
    let mut url = reqwest::Url::parse(raw.trim()).context("url must be absolute http(s)")?;
    if url.scheme() != "http" && url.scheme() != "https" {
        bail!("only http and https URLs are allowed");
    }
    let host = url
        .host_str()
        .ok_or_else(|| anyhow!("url has no host"))?
        .to_string();
    let port = url
        .port_or_known_default()
        .ok_or_else(|| anyhow!("url has no port"))?;
    let _ = url.set_username("");
    let _ = url.set_password(None);

    if !allow_private && (host == "localhost" || host.ends_with(".localhost")) {
        bail!("refusing to fetch a loopback host");
    }
    // Resolve even when private targets are allowed: the same answer is pinned
    // into the HTTP client, closing the DNS-rebinding gap in both modes.
    let mut seen = HashSet::new();
    let addrs: Vec<SocketAddr> = tokio::net::lookup_host((host.as_str(), port))
        .await
        .with_context(|| format!("could not resolve {host}"))?
        .filter(|addr| seen.insert(*addr))
        .collect();
    if addrs.is_empty() {
        bail!("host did not resolve");
    }
    if !allow_private
        && addrs
            .iter()
            .any(|addr| crate::outbound::ip_is_blocked(addr.ip()))
    {
        bail!("refusing to fetch a private/loopback address");
    }

    Ok(ParsedUrl {
        host,
        path: url.path().to_string(),
        full: url.into(),
        addrs,
    })
}
