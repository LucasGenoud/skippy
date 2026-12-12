//! Inlining of preview images and favicons as `data:` URIs.

use base64::Engine;
use base64::engine::general_purpose::STANDARD;

use super::{fetch_bytes, validate_public_http_url};

/// Favicons are tiny; anything larger than this isn't a favicon and isn't worth
/// inlining into the (cached, JSON) preview.
const MAX_FAVICON_BYTES: usize = 256 * 1024;

/// Preview cards only show a 60 px thumbnail, so downloading or retaining a
/// multi-megabyte Open Graph image is wasteful. This bound still covers the
/// small social-card thumbnails sites normally provide.
pub(super) const MAX_PREVIEW_IMAGE_BYTES: usize = 256 * 1024;

/// Fetch a raster image and return it as a `data:` URI. Unlike the page itself,
/// image hosts often omit CORS headers; inlining makes the thumbnail work in
/// Flutter web as well as on mobile. `None` leaves the original URL in place,
/// preserving the existing best-effort direct load for large or unsupported
/// images.
pub(super) async fn inline_raster_image(url: &str, allow_private: bool, cap: usize) -> Option<String> {
    if url.starts_with("data:") {
        return Some(url.to_string());
    }
    let parsed = validate_public_http_url(url, allow_private).await.ok()?;
    let (content_type, bytes) = fetch_bytes(&parsed, allow_private, cap).await.ok()?;
    if bytes.is_empty() {
        return None;
    }
    let mime = decodable_image_mime(&content_type, &bytes)?;
    Some(format!("data:{mime};base64,{}", STANDARD.encode(&bytes)))
}

/// Fetch `url` and return it as a `data:` URI when it's a raster image Flutter
/// can decode everywhere. Returns `None` on any failure or for formats Flutter
/// can't decode (`.ico`, SVG) so the caller falls back to the absolute URL.
pub(super) async fn inline_favicon(url: &str, allow_private: bool) -> Option<String> {
    inline_raster_image(url, allow_private, MAX_FAVICON_BYTES).await
}

/// Map a response `content-type` (falling back to magic-byte sniffing) to a MIME
/// type Flutter decodes on every platform, or `None` for formats it can't
/// (`.ico`, SVG), those keep the generic globe as they always have.
pub(super) fn decodable_image_mime(content_type: &str, bytes: &[u8]) -> Option<&'static str> {
    let ct = content_type
        .split(';')
        .next()
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    match ct.as_str() {
        "image/png" => return Some("image/png"),
        "image/jpeg" | "image/jpg" => return Some("image/jpeg"),
        "image/gif" => return Some("image/gif"),
        "image/webp" => return Some("image/webp"),
        "image/bmp" => return Some("image/bmp"),
        // .ico and SVG (and anything else) fall through to sniffing.
        _ => {}
    }
    sniff_image_mime(bytes)
}

/// Best-effort content sniff for the raster formats Flutter can decode. Servers
/// frequently mislabel favicons (`text/plain`, `application/octet-stream`), so a
/// wrong or missing `content-type` shouldn't cost us a good PNG.
fn sniff_image_mime(bytes: &[u8]) -> Option<&'static str> {
    if bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        Some("image/png")
    } else if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some("image/jpeg")
    } else if bytes.starts_with(b"GIF87a") || bytes.starts_with(b"GIF89a") {
        Some("image/gif")
    } else if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        Some("image/webp")
    } else if bytes.starts_with(b"BM") {
        Some("image/bmp")
    } else {
        None
    }
}
