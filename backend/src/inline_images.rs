//! Pictures placed inside a markdown note, written as
//! `![alt](attachment:<id>)` where `<id>` is one of the note's attachments.
//!
//! The client owns the syntax (`app/lib/state/inline_images.dart`); the server
//! only reads it, to keep the reference out of what the embedder and the LLM
//! see, and to point a copied note at its copied attachments.

use std::collections::HashMap;

const OPEN: &str = "![";
const TARGET: &str = "](attachment:";

pub struct InlineImage<'a> {
    /// Byte bounds of the whole token.
    pub start: usize,
    pub end: usize,
    pub attachment_id: &'a str,
    pub alt: &'a str,
}

/// Every inline image in `text`, in order.
pub fn find(text: &str) -> Vec<InlineImage<'_>> {
    let mut images = Vec::new();
    let mut from = 0;
    while let Some(offset) = text[from..].find(OPEN) {
        let start = from + offset;
        match parse_at(text, start) {
            Some(image) => {
                from = image.end;
                images.push(image);
            }
            None => from = start + OPEN.len(),
        }
    }
    images
}

/// The image starting at `start`, which holds `![`, if it is one.
fn parse_at(text: &str, start: usize) -> Option<InlineImage<'_>> {
    let alt_start = start + OPEN.len();
    let rest = text.get(alt_start..)?;
    let alt_len = rest.find([']', '\n'])?;
    let id_start = alt_start + alt_len + TARGET.len();
    if !rest[alt_len..].starts_with(TARGET) {
        return None;
    }

    let id_len = text.get(id_start..)?.find(')')?;
    let id_end = id_start + id_len;
    let attachment_id = &text[id_start..id_end];
    if id_len == 0
        || !attachment_id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-')
    {
        return None;
    }

    Some(InlineImage {
        start,
        end: id_end + 1,
        attachment_id,
        alt: &rest[..alt_len],
    })
}

/// Rebuilds `text` with each image replaced by `replace(image)`.
fn rewrite(text: &str, replace: impl Fn(&InlineImage) -> String) -> String {
    let mut out = String::with_capacity(text.len());
    let mut cursor = 0;
    for image in find(text) {
        out.push_str(&text[cursor..image.start]);
        out.push_str(&replace(&image));
        cursor = image.end;
    }
    out.push_str(&text[cursor..]);
    out
}

/// `text` as a reader sees it: each picture is its alt text, if any.
pub fn plain_text(text: &str) -> String {
    rewrite(text, |image| image.alt.to_string())
}

/// `text` with pictures pointing at the copies in `ids` instead.
pub fn remap(text: &str, ids: &HashMap<String, String>) -> String {
    rewrite(text, |image| match ids.get(image.attachment_id) {
        Some(target) => format!("![{}](attachment:{target})", image.alt),
        None => text[image.start..image.end].to_string(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const A: &str = "11111111-1111-4111-8111-111111111111";
    const B: &str = "22222222-2222-4222-8222-222222222222";

    #[test]
    fn finds_images_and_skips_lookalikes() {
        let text = format!(
            "![cat](attachment:{A}) ![web](https://x.test/a.png) ![x\n](attachment:{B}) é ![](attachment:{B})"
        );
        let images = find(&text);

        assert_eq!(images.len(), 2);
        assert_eq!((images[0].attachment_id, images[0].alt), (A, "cat"));
        assert_eq!((images[1].attachment_id, images[1].alt), (B, ""));
    }

    #[test]
    fn plain_text_keeps_alt_only() {
        assert_eq!(
            plain_text(&format!("before ![receipt](attachment:{A}) after")),
            "before receipt after"
        );
    }

    #[test]
    fn remap_follows_copies_only() {
        let ids = HashMap::from([(A.to_string(), B.to_string())]);
        let text = format!("![a](attachment:{A}) ![b](attachment:{B})");

        assert_eq!(
            remap(&text, &ids),
            format!("![a](attachment:{B}) ![b](attachment:{B})")
        );
    }
}
