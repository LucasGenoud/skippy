//! Serving the built web client: which one, its SPA fallback, its headers, and
//! the backend URL injected into its page.

use std::path::{Path, PathBuf};

use axum::{
    Router,
    extract::OriginalUri,
    http::{HeaderMap, HeaderValue},
    middleware,
    response::{Redirect, Response},
    routing::get,
};
use base64::Engine;
use base64::prelude::BASE64_STANDARD as BASE64;
use sha2::{Digest, Sha256};
use tower_http::services::{ServeDir, ServeFile};

pub(super) fn web_client_dir<'a>(
    flutter: &'a str,
    next: &'a str,
    force_flutter: bool,
) -> Option<&'a str> {
    let has_index = |dir: &str| Path::new(dir).join("index.html").is_file();
    if !force_flutter && has_index(next) {
        Some(next)
    } else if has_index(flutter) {
        Some(flutter)
    } else {
        None
    }
}

async fn redirect_legacy_web(OriginalUri(uri): OriginalUri) -> Redirect {
    let path = uri.path().strip_prefix("/web").unwrap_or("");
    let mut destination = format!("/{}", path.trim_start_matches(['/', '\\']));
    if let Some(query) = uri.query() {
        destination.push('?');
        destination.push_str(query);
    }
    Redirect::temporary(&destination)
}

pub(super) fn mount_web_client(app: Router, directory: &str, index: PathBuf) -> Router {
    app.route("/web", get(redirect_legacy_web))
        .route("/web/", get(redirect_legacy_web))
        .route("/web/{*path}", get(redirect_legacy_web))
        .fallback_service(web_service(directory, index))
}

fn web_service(web_dir: &str, index: PathBuf) -> Router {
    let headers = page_headers(&std::fs::read_to_string(&index).unwrap_or_default());
    Router::new()
        .fallback_service(
            ServeDir::new(web_dir)
                .append_index_html_on_directories(false)
                .fallback(ServeFile::new(index)),
        )
        .layer(middleware::map_response(move |mut response: Response| {
            let headers = headers.clone();
            async move {
                response.headers_mut().extend(headers);
                response
            }
        }))
}

fn page_headers(html: &str) -> HeaderMap {
    let mut headers = HeaderMap::new();
    for (name, value) in [
        // Flutter's Wasm renderer needs an isolated page to use worker threads.
        ("cross-origin-opener-policy", "same-origin"),
        ("cross-origin-embedder-policy", "credentialless"),
        // For browsers that do not read `frame-ancestors`.
        ("x-frame-options", "SAMEORIGIN"),
        ("x-content-type-options", "nosniff"),
        // An address may hold a share or reset token. Map tiles need the origin.
        ("referrer-policy", "strict-origin-when-cross-origin"),
    ] {
        headers.insert(name, HeaderValue::from_static(value));
    }

    let policy = content_policy(html);
    headers.insert(
        "content-security-policy",
        HeaderValue::from_str(&policy).expect("a policy is plain ASCII"),
    );
    headers
}

/// Only the client's own scripts run, so text that slips into a page as markup
/// cannot. Data and pictures stay open to any address: the client can be
/// pointed at another server, and notes hold pictures from anywhere.
fn content_policy(html: &str) -> String {
    let inline: String = inline_scripts(html)
        .map(|script| format!(" 'sha256-{}'", BASE64.encode(Sha256::digest(script))))
        .collect();
    [
        "default-src 'self'",
        // Flutter loads its renderer from gstatic.
        &format!("script-src 'self' 'wasm-unsafe-eval' blob: https://www.gstatic.com{inline}"),
        "worker-src 'self' blob:",
        "style-src 'self' 'unsafe-inline'",
        "font-src 'self' data: https://fonts.gstatic.com",
        "img-src http: https: data: blob:",
        "media-src http: https: data: blob:",
        "connect-src http: https: ws: wss: data: blob:",
        "object-src 'none'",
        "base-uri 'self'",
        "form-action 'self'",
        "frame-ancestors 'self'",
    ]
    .join("; ")
}

/// The text of each script written into the page itself.
fn inline_scripts(html: &str) -> impl Iterator<Item = &str> {
    html.split("<script").skip(1).filter_map(|rest| {
        let (attributes, rest) = rest.split_once('>')?;
        let (script, _) = rest.split_once("</script>")?;
        (!attributes.contains("src=")).then_some(script)
    })
}

/// Resolve the index.html to serve as the SPA fallback. `PUBLIC_URL`, when
/// set, is also injected as the web app's API base.
pub(super) fn serve_index_path(web_dir: &str) -> PathBuf {
    let index = Path::new(web_dir).join("index.html");
    let url = std::env::var("PUBLIC_URL")
        .ok()
        .map(|url| url.trim().trim_end_matches('/').to_string())
        .filter(|url| !url.is_empty());
    if url.is_none() {
        return index;
    }
    let Ok(html) = std::fs::read_to_string(&index) else {
        return index;
    };
    let injected = inject_api_base(&html, url.as_deref().unwrap_or_default());
    // Namespace the temp copy by its public URL so two instances on one host
    // cannot clobber each other's generated index.
    let tag = {
        use std::hash::{Hash, Hasher};
        let mut h = std::collections::hash_map::DefaultHasher::new();
        injected.hash(&mut h);
        h.finish()
    };
    let out = std::env::temp_dir().join(format!("sticky-notes-index-{tag:x}.html"));
    match std::fs::write(&out, injected) {
        Ok(()) => {
            if let Some(url) = url {
                println!("web app default backend URL pinned to {url}");
            }
            out
        }
        Err(_) => index,
    }
}

/// Insert `window.stickyNotesApiBase = "<url>"` into an index.html, just before
/// the first `</head>`. The URL is JSON-encoded so an operator-supplied value
/// can't break out of the `<script>`. If there's no `</head>` (unexpected), the
/// snippet is prepended so the global is still defined before the app boots.
fn inject_api_base(html: &str, url: &str) -> String {
    let literal = serde_json::to_string(url)
        .unwrap_or_else(|_| "\"\"".to_string())
        // Inside a <script>, the HTML parser still scans for `</script>` etc.
        // regardless of JS string context; escape the HTML-significant chars to
        // their \uXXXX forms (valid JS, invisible to the HTML tokenizer).
        .replace('<', "\\u003c")
        .replace('>', "\\u003e")
        .replace('&', "\\u0026");
    let snippet = format!("<script>window.stickyNotesApiBase={literal};</script>");
    if html.contains("</head>") {
        html.replacen("</head>", &format!("{snippet}\n</head>"), 1)
    } else {
        format!("{snippet}\n{html}")
    }
}

#[cfg(test)]
mod tests {
    use super::{inject_api_base, mount_web_client, web_client_dir, web_service};
    use axum::{Router, body::Body, http::Request};
    use tower::ServiceExt;

    #[tokio::test]
    async fn web_client_defaults_to_next_and_can_switch_to_flutter() {
        let root = std::env::temp_dir().join(format!("skippy-web-{}", uuid::Uuid::new_v4()));
        let flutter = root.join("flutter");
        let next = root.join("next");
        std::fs::create_dir_all(&flutter).unwrap();
        std::fs::create_dir_all(&next).unwrap();
        std::fs::write(flutter.join("index.html"), "flutter").unwrap();
        let flutter_dir = flutter.to_str().unwrap();
        let next_dir = next.to_str().unwrap();
        assert_eq!(
            web_client_dir(flutter_dir, next_dir, false),
            Some(flutter_dir)
        );
        std::fs::write(next.join("index.html"), "next").unwrap();

        for (force_flutter, expected) in [(false, "next"), (true, "flutter")] {
            let directory = web_client_dir(flutter_dir, next_dir, force_flutter).unwrap();
            let app = mount_web_client(
                Router::new(),
                directory,
                std::path::Path::new(directory).join("index.html"),
            );
            for path in ["/", "/sso?sso_code=example"] {
                let response = app
                    .clone()
                    .oneshot(Request::builder().uri(path).body(Body::empty()).unwrap())
                    .await
                    .unwrap();
                let body = axum::body::to_bytes(response.into_body(), 32)
                    .await
                    .unwrap();
                assert_eq!(body.as_ref(), expected.as_bytes());
            }
            let response = app
                .oneshot(
                    Request::builder()
                        .uri("/web/sso?sso_code=example")
                        .body(Body::empty())
                        .unwrap(),
                )
                .await
                .unwrap();
            assert_eq!(
                response.status(),
                axum::http::StatusCode::TEMPORARY_REDIRECT
            );
            assert_eq!(response.headers()["location"], "/sso?sso_code=example");
        }
        std::fs::remove_dir_all(root).unwrap();
    }

    #[tokio::test]
    async fn web_responses_enable_wasm_threads() {
        let dir = std::env::temp_dir().join(format!("skippy-web-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir(&dir).unwrap();
        let index = dir.join("index.html");
        std::fs::write(&index, "<html></html>").unwrap();
        let response = web_service(dir.to_str().unwrap(), index)
            .oneshot(Request::builder().uri("/").body(Body::empty()).unwrap())
            .await
            .unwrap();
        assert_eq!(
            response.headers()["cross-origin-opener-policy"],
            "same-origin"
        );
        assert_eq!(
            response.headers()["cross-origin-embedder-policy"],
            "credentialless"
        );
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[tokio::test]
    async fn pages_run_only_their_own_scripts_and_refuse_framing() {
        let dir = std::env::temp_dir().join(format!("skippy-web-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir(&dir).unwrap();
        let index = dir.join("index.html");
        let html = r#"<script>alert(1)</script><script src="app.js"></script>"#;
        std::fs::write(&index, html).unwrap();
        let response = web_service(dir.to_str().unwrap(), index)
            .oneshot(Request::builder().uri("/").body(Body::empty()).unwrap())
            .await
            .unwrap();
        let header = |name: &str| {
            let value = response.headers().get(name).expect(name);
            value.to_str().unwrap().to_string()
        };

        let policy = header("content-security-policy");
        // printf 'alert(1)' | openssl dgst -sha256 -binary | base64
        let alert = "'sha256-bhHHL3z2vDgxUt0W3dWQOrprscmda2Y5pLsLg4GF+pI='";
        assert!(policy.contains(alert), "{policy}");
        assert_eq!(policy.matches("'sha256-").count(), 1, "{policy}");
        assert!(policy.contains("frame-ancestors 'self'"), "{policy}");
        let scripts = policy.split(';').find(|d| d.contains("script-src"));
        assert!(!scripts.unwrap().contains("unsafe-inline"), "{policy}");
        assert_eq!(header("x-frame-options"), "SAMEORIGIN");
        assert_eq!(header("x-content-type-options"), "nosniff");
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn injects_before_head_close() {
        let out = inject_api_base(
            "<html><head><title>x</title></head><body></body></html>",
            "https://notes.example.com",
        );
        assert!(out.contains(r#"window.stickyNotesApiBase="https://notes.example.com";"#));
        // Placed inside <head>, before the app's own scripts run.
        let script = out.find("stickyNotesApiBase").unwrap();
        assert!(script < out.find("</head>").unwrap());
    }

    #[test]
    fn escapes_url_so_it_cannot_break_out_of_the_script() {
        let out = inject_api_base("<head></head>", r#"https://x/"</script><script>alert(1)"#);
        // No literal </script> can appear in the injected value, it's \u-escaped.
        let value_end = out.find(";</script>").unwrap();
        assert!(!out[..value_end].contains("</script>"));
        assert!(out.contains("\\u003c"));
    }

    #[test]
    fn falls_back_when_no_head() {
        let out = inject_api_base("<body>app</body>", "http://localhost:8787");
        assert!(out.starts_with("<script>window.stickyNotesApiBase="));
        assert!(out.contains("<body>app</body>"));
    }
}
