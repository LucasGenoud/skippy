//! The small tolerant HTML reader behind link previews: metadata out of a
//! page's head, and readable text out of its body. Pure, no I/O.

use super::{LinkPreview, ParsedUrl};

/// Strip page chrome that must never reach the model, then flatten the
/// remaining HTML into readable whitespace-separated text.
pub(super) fn extract_page_text(html: &str) -> String {
    let mut clean = html.to_string();
    for name in ["head", "script", "style", "noscript", "svg"] {
        loop {
            let lower = clean.to_ascii_lowercase();
            let Some(start) = element_start(&lower, name) else {
                break;
            };
            let Some(end) = lower[start..].find(&format!("</{name}>")) else {
                clean.truncate(start);
                break;
            };
            clean.replace_range(start..start + end + name.len() + 3, " ");
        }
    }
    let mut text = String::with_capacity(clean.len());
    let mut in_tag = false;
    for ch in clean.chars() {
        match ch {
            '<' => in_tag = true,
            '>' => {
                in_tag = false;
                text.push(' ');
            }
            _ if !in_tag => text.push(ch),
            _ => {}
        }
    }
    decode_entities(&text)
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

fn element_start(html: &str, name: &str) -> Option<usize> {
    let needle = format!("<{name}");
    html.match_indices(&needle).find_map(|(start, _)| {
        html.as_bytes()
            .get(start + needle.len())
            .is_none_or(|b| b.is_ascii_whitespace() || *b == b'>')
            .then_some(start)
    })
}

/// First index of ASCII-case-insensitive `needle` (which must be lowercase) in
/// `hay`, or `None`.
pub(super) fn find_ci(hay: &[u8], needle: &[u8]) -> Option<usize> {
    if needle.is_empty() || hay.len() < needle.len() {
        return None;
    }
    hay.windows(needle.len()).position(|w| {
        w.iter()
            .zip(needle)
            .all(|(a, b)| a.to_ascii_lowercase() == *b)
    })
}

/// Extract preview metadata from an HTML document. Prefers Open Graph, falls
/// back to Twitter card tags, then the `<title>` / host. Relative image and
/// favicon URLs are resolved against `base`.
pub(super) fn parse_preview(html: &str, base: &ParsedUrl) -> LinkPreview {
    let lower = html.to_ascii_lowercase();
    let resource_base = each_tag(html, &lower, "base")
        .into_iter()
        .find_map(|tag| get_attr(tag, "href"))
        .map(|href| base.resolve(&href))
        .unwrap_or_else(|| base.full.clone());
    let resolve = |href: &str| {
        reqwest::Url::parse(&resource_base)
            .and_then(|url| url.join(href.trim()))
            .map(String::from)
            .unwrap_or_else(|_| href.trim().to_string())
    };

    let mut og_title = None;
    let mut og_desc = None;
    let mut og_image = None;
    let mut og_site = None;
    let mut tw_title = None;
    let mut tw_desc = None;
    let mut tw_image = None;
    let mut meta_desc = None;

    for tag in each_tag(html, &lower, "meta") {
        let key = get_attr(tag, "property").or_else(|| get_attr(tag, "name"));
        let Some(key) = key else { continue };
        let Some(content) = get_attr(tag, "content") else {
            continue;
        };
        let content = decode_entities(content.trim());
        if content.is_empty() {
            continue;
        }
        match key.to_ascii_lowercase().as_str() {
            "og:title" => og_title = Some(content),
            "og:description" => og_desc = Some(content),
            "og:image" | "og:image:url" | "og:image:secure_url" => {
                og_image.get_or_insert(content);
            }
            "og:site_name" => og_site = Some(content),
            "twitter:title" => tw_title = Some(content),
            "twitter:description" => tw_desc = Some(content),
            "twitter:image" | "twitter:image:src" => {
                tw_image.get_or_insert(content);
            }
            "description" => meta_desc = Some(content),
            _ => {}
        }
    }

    // Favicon: first <link rel="...icon...">, else default /favicon.ico.
    let mut favicon = None;
    for tag in each_tag(html, &lower, "link") {
        let rel = get_attr(tag, "rel")
            .unwrap_or_default()
            .to_ascii_lowercase();
        if rel.contains("icon")
            && let Some(href) = get_attr(tag, "href")
        {
            favicon = Some(decode_entities(href.trim()));
            break;
        }
    }

    let title = og_title
        .or(tw_title)
        .or_else(|| extract_title(html, &lower));
    let image = og_image.or(tw_image).map(|i| resolve(&i));
    let favicon = favicon
        .map(|f| resolve(&f))
        .or_else(|| Some(base.resolve("/favicon.ico")));

    LinkPreview {
        url: base.full.clone(),
        title,
        description: og_desc.or(tw_desc).or(meta_desc),
        image,
        site_name: og_site.or_else(|| Some(base.host.clone())),
        favicon,
    }
}

fn extract_title(html: &str, lower: &str) -> Option<String> {
    let start = lower.find("<title")?;
    let gt = lower[start..].find('>')? + start + 1;
    let end = lower[gt..].find("</title>")? + gt;
    let title = decode_entities(html[gt..end].trim());
    (!title.is_empty()).then_some(title)
}

/// All `<tagname ...>` opening tags (their raw text incl. angle brackets).
fn each_tag<'a>(html: &'a str, lower: &str, tagname: &str) -> Vec<&'a str> {
    let needle = format!("<{tagname}");
    let mut out = Vec::new();
    let mut i = 0;
    while let Some(p) = lower[i..].find(&needle) {
        let start = i + p;
        let after = start + needle.len();
        // Guard against `<metaphor>` etc.: the char after the name must end it.
        let boundary = html
            .as_bytes()
            .get(after)
            .is_none_or(|b| b.is_ascii_whitespace() || *b == b'>' || *b == b'/');
        let end = lower[start..]
            .find('>')
            .map(|e| start + e + 1)
            .unwrap_or(html.len());
        if boundary {
            out.push(&html[start..end]);
        }
        i = end.max(start + 1);
    }
    out
}

/// First value of attribute `name` within a single tag's text. Handles
/// single/double-quoted and bare values.
fn get_attr(tag: &str, name: &str) -> Option<String> {
    let lower = tag.to_ascii_lowercase();
    let bytes = tag.as_bytes();
    let mut search = 0;
    while let Some(p) = lower[search..].find(name) {
        let idx = search + p;
        let after = idx + name.len();
        let before_ok = idx == 0 || bytes[idx - 1].is_ascii_whitespace();
        // Skip optional whitespace between the name and '='.
        let mut j = after;
        while j < bytes.len() && bytes[j].is_ascii_whitespace() {
            j += 1;
        }
        if before_ok && bytes.get(j) == Some(&b'=') {
            let mut k = j + 1;
            while k < bytes.len() && bytes[k].is_ascii_whitespace() {
                k += 1;
            }
            if k >= bytes.len() {
                return None;
            }
            let q = bytes[k];
            if q == b'"' || q == b'\'' {
                let rest = &tag[k + 1..];
                let end = rest.find(q as char)?;
                return Some(rest[..end].to_string());
            }
            let rest = &tag[k..];
            let end = rest
                .find(|c: char| c.is_whitespace() || c == '>')
                .unwrap_or(rest.len());
            return Some(rest[..end].trim_end_matches('/').to_string());
        }
        search = after;
    }
    None
}

/// Decode the handful of HTML entities that actually show up in titles.
fn decode_entities(s: &str) -> String {
    if !s.contains('&') {
        return s.to_string();
    }
    s.replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&#x27;", "'")
        .replace("&#x2F;", "/")
        .replace("&#47;", "/")
        .replace("&nbsp;", " ")
        .replace("&apos;", "'")
}
