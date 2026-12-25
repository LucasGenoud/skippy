//! Coloured text inside a markdown note, written as a link whose target names
//! the colours: `[text](color:red,highlight:yellow)`.
//!
//! The client owns the syntax (`app/lib/state/text_color.dart`); the server
//! only reads it, to keep the colours out of what the embedder and assistants
//! see.

const TARGETS: [&str; 2] = ["](color:", "](highlight:"];

/// `text` as a reader sees it: each coloured stretch is its words.
pub fn plain_text(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    while let Some((before, words, after)) = next_stretch(rest) {
        out.push_str(before);
        out.push_str(words);
        rest = after;
    }
    out.push_str(rest);
    out
}

/// The first coloured stretch: the text before it, its words, the text after.
fn next_stretch(text: &str) -> Option<(&str, &str, &str)> {
    let mut from = 0;
    loop {
        let close = TARGETS
            .iter()
            .filter_map(|target| text[from..].find(target))
            .min()?
            + from;
        let target_start = close + "](".len();
        let words_start = text[..close].rfind(['[', ']', '\n']);
        let target_len = text[target_start..].find(')');
        if let (Some(open), Some(len)) = (words_start, target_len)
            && text[open..].starts_with('[')
            && text[target_start..target_start + len]
                .bytes()
                .all(|b| b.is_ascii_lowercase() || b == b':' || b == b',')
        {
            let after = target_start + len + 1;
            return Some((&text[..open], &text[open + 1..close], &text[after..]));
        }
        from = target_start;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_the_words_and_other_links() {
        assert_eq!(
            plain_text(
                "a [é b](color:red) [c](https://x.test) [d](highlight:pink) [e](color:red,highlight:blue)."
            ),
            "a é b [c](https://x.test) d e."
        );
    }

    #[test]
    fn leaves_lookalikes_alone() {
        for text in ["x](color:red)", "[a](color:red", "[a](color:Not A Color)"] {
            assert_eq!(plain_text(text), text);
        }
    }
}
