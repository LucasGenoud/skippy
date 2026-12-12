    use base64::Engine;
use base64::engine::general_purpose::STANDARD;

use super::images::decodable_image_mime;
use super::*;

    fn base() -> ParsedUrl {
        // URL-resolution and metadata parsing are pure; keep these tests
        // independent from Tokio and DNS.
        ParsedUrl {
            host: "example.com".to_string(),
            path: "/a/b".to_string(),
            full: "https://example.com/a/b".to_string(),
            addrs: Vec::new(),
        }
    }

    #[test]
    fn parses_open_graph_tags() {
        let html = r#"
            <html><head>
            <title>Fallback</title>
            <meta property="og:title" content="Rick &amp; Morty">
            <meta property="og:description" content="A show">
            <meta property="og:image" content="/img/cover.png">
            <meta property="og:site_name" content="YouTube">
            <link rel="icon" href="/favicon.png">
            </head></html>
        "#;
        let p = parse_preview(html, &base());
        assert_eq!(p.title.as_deref(), Some("Rick & Morty"));
        assert_eq!(p.site_name.as_deref(), Some("YouTube"));
        assert_eq!(
            p.image.as_deref(),
            Some("https://example.com/img/cover.png")
        );
        assert_eq!(
            p.favicon.as_deref(),
            Some("https://example.com/favicon.png")
        );
        assert_eq!(p.description.as_deref(), Some("A show"));
    }

    #[test]
    fn skippy_page_advertises_its_icon_as_preview_image() {
        let html = include_str!("../../../app/web/index.html").replace("$FLUTTER_BASE_HREF", "/");
        let preview = parse_preview(&html, &base());
        assert_eq!(preview.title.as_deref(), Some("Skippy"));
        assert_eq!(
            preview.image.as_deref(),
            Some("https://example.com/favicon.png")
        );
    }

    #[test]
    fn falls_back_to_title_and_host() {
        let html = "<html><head><title>Just a title</title></head></html>";
        let p = parse_preview(html, &base());
        assert_eq!(p.title.as_deref(), Some("Just a title"));
        assert_eq!(p.site_name.as_deref(), Some("example.com"));
        assert_eq!(p.image, None);
        assert_eq!(
            p.favicon.as_deref(),
            Some("https://example.com/favicon.ico")
        );
    }

    #[test]
    fn twitter_tags_are_a_fallback() {
        let html = r#"<meta name="twitter:title" content="Tw"><meta name="twitter:image" content="https://cdn.x/y.png">"#;
        let p = parse_preview(html, &base());
        assert_eq!(p.title.as_deref(), Some("Tw"));
        assert_eq!(p.image.as_deref(), Some("https://cdn.x/y.png"));
    }

    #[test]
    fn recovers_reddit_permalink_from_verification_page() {
        let mut p = LinkPreview {
            url: "https://www.reddit.com/r/running/comments/usc5o3/does_running_in_warm_weather_like_25_celsius_make/".to_string(),
            title: Some("Reddit - Please wait for verification".to_string()),
            description: None,
            image: None,
            site_name: Some("reddit.com".to_string()),
            favicon: None,
        };
        assert!(is_verification_preview(&p));

        p = reddit_permalink_preview(&ParsedUrl {
            host: "www.reddit.com".to_string(),
            path: "/r/running/comments/usc5o3/does_running_in_warm_weather_like_25_celsius_make/".to_string(),
            full: "https://www.reddit.com/r/running/comments/usc5o3/does_running_in_warm_weather_like_25_celsius_make/".to_string(),
            addrs: Vec::new(),
        })
        .expect("Reddit permalink fallback");

        assert_eq!(
            p.title.as_deref(),
            Some("Does running in warm weather like 25 celsius make")
        );
        assert_eq!(p.site_name.as_deref(), Some("r/running · Reddit"));
    }

    #[test]
    fn does_not_treat_regular_verification_discussion_as_a_challenge() {
        let p = LinkPreview {
            url: "https://example.com/article".to_string(),
            title: Some("A guide to verification".to_string()),
            description: None,
            image: None,
            site_name: None,
            favicon: None,
        };
        assert!(!is_verification_preview(&p));
    }

    #[test]
    fn percent_decodes_reddit_slugs() {
        assert_eq!(percent_decode("caf%C3%A9%20run"), "café run");
        assert_eq!(percent_decode("literal%zz"), "literal%zz");
    }

    #[test]
    fn resolves_relative_and_protocol_relative_urls() {
        let b = base();
        assert_eq!(b.resolve("/x.png"), "https://example.com/x.png");
        assert_eq!(b.resolve("//cdn.com/x.png"), "https://cdn.com/x.png");
        assert_eq!(b.resolve("x.png"), "https://example.com/a/x.png");
        assert_eq!(b.resolve("https://z.com/q"), "https://z.com/q");
    }

    #[test]
    fn find_ci_matches_case_insensitively() {
        assert_eq!(find_ci(b"abc</HEAD>xyz", b"</head>"), Some(3));
        assert_eq!(find_ci(b"abc</head>xyz", b"</head>"), Some(3));
        assert_eq!(find_ci(b"no closing tag here", b"</head>"), None);
        assert_eq!(find_ci(b"", b"</head>"), None);
    }

    #[test]
    fn page_text_drops_markup_and_non_content_elements() {
        let html = r"<html><head><title>Hidden</title></head><body><header>Kept header</header><main>Hello &amp; welcome.<script>ignore me</script><style>.nope{}</style><p>Second line.</p></main></body></html>";
        assert_eq!(
            extract_page_text(html),
            "Kept header Hello & welcome. Second line."
        );
    }

    #[tokio::test]
    async fn ssrf_guard_rejects_loopback_and_private() {
        assert!(
            validate_public_http_url("http://localhost/x", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("http://127.0.0.1/x", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("http://10.0.0.5/x", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("http://192.168.1.1/x", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("http://169.254.1.1/x", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("http://[::1]/x", false)
                .await
                .is_err()
        );
        // Non-http schemes are refused regardless.
        assert!(
            validate_public_http_url("file:///etc/passwd", false)
                .await
                .is_err()
        );
        assert!(
            validate_public_http_url("ftp://example.com/x", false)
                .await
                .is_err()
        );
    }

    #[tokio::test]
    async fn ssrf_guard_allows_private_when_opted_in() {
        assert!(
            validate_public_http_url("http://127.0.0.1:8080/x", true)
                .await
                .is_ok()
        );
    }

    #[test]
    fn decodable_mime_trusts_known_content_types() {
        assert_eq!(decodable_image_mime("image/png", b""), Some("image/png"));
        assert_eq!(
            decodable_image_mime("image/jpeg; charset=binary", b""),
            Some("image/jpeg")
        );
        assert_eq!(decodable_image_mime("IMAGE/WEBP", b""), Some("image/webp"));
        // Formats Flutter can't decode are rejected so the caller keeps the URL.
        assert_eq!(decodable_image_mime("image/x-icon", b""), None);
        assert_eq!(decodable_image_mime("image/svg+xml", b"<svg/>"), None);
    }

    /// Minimal HTTP/1.1 server: serves `page_html` at `/` and `image_bytes`
    /// (as image/png) at `/fav.png` or `/cover.png`. Returns its base URL.
    /// Handles one request per connection, enough connections for a full
    /// unfurl (page + thumbnail + favicon).
    async fn serve_page(page_html: String, favicon_bytes: Vec<u8>) -> String {
        use tokio::io::{AsyncReadExt, AsyncWriteExt};
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        tokio::spawn(async move {
            loop {
                let Ok((mut sock, _)) = listener.accept().await else {
                    return;
                };
                let (html, fav) = (page_html.clone(), favicon_bytes.clone());
                tokio::spawn(async move {
                    let mut buf = [0u8; 1024];
                    let n = sock.read(&mut buf).await.unwrap_or(0);
                    let req = String::from_utf8_lossy(&buf[..n]);
                    let wants_image =
                        req.starts_with("GET /fav.png") || req.starts_with("GET /cover.png");
                    let (ctype, body) = if wants_image {
                        ("image/png".to_string(), fav)
                    } else {
                        ("text/html; charset=utf-8".to_string(), html.into_bytes())
                    };
                    let head = format!(
                        "HTTP/1.1 200 OK\r\nContent-Type: {ctype}\r\nContent-Length: {}\r\nConnection: close\r\n\r\n",
                        body.len()
                    );
                    let _ = sock.write_all(head.as_bytes()).await;
                    let _ = sock.write_all(&body).await;
                    let _ = sock.flush().await;
                });
            }
        });
        format!("http://{addr}/")
    }

    #[tokio::test]
    async fn preview_inlines_a_png_favicon_as_data_uri() {
        // Bytes only need the PNG magic header, the server labels them image/png
        // and the inliner never decodes, it just base64s.
        let png = [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
        let html = r#"<html><head><title>T</title><link rel="icon" href="/fav.png"></head></html>"#;
        let base = serve_page(html.to_string(), png.to_vec()).await;

        let p = preview_for(&base, true).await.unwrap();
        let fav = p.favicon.expect("favicon present");
        assert!(fav.starts_with("data:image/png;base64,"), "got {fav}");
        assert_eq!(
            fav,
            format!("data:image/png;base64,{}", STANDARD.encode(png))
        );
    }

    #[tokio::test]
    async fn preview_inlines_a_png_open_graph_image_as_data_uri() {
        // Like a favicon, an OG image needs to become same-origin data for
        // Flutter web; otherwise a CDN that omits CORS headers becomes a globe.
        let png = [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 5, 6, 7, 8];
        let html = r#"<html><head><title>T</title><meta property="og:image" content="/cover.png"></head></html>"#;
        let base = serve_page(html.to_string(), png.to_vec()).await;

        let p = preview_for(&base, true).await.unwrap();
        assert_eq!(
            p.image,
            Some(format!("data:image/png;base64,{}", STANDARD.encode(png)))
        );
    }

    #[tokio::test]
    async fn preview_keeps_url_when_favicon_missing() {
        // No /fav.png route → the default /favicon.ico 404s → keep the URL, and
        // an .ico wouldn't be inlined even if served (Flutter can't decode it).
        let html = "<html><head><title>T</title></head></html>";
        let base = serve_page(html.to_string(), Vec::new()).await;

        let p = preview_for(&base, true).await.unwrap();
        assert_eq!(p.favicon, Some(format!("{base}favicon.ico")));
    }

    #[test]
    fn decodable_mime_sniffs_when_header_is_wrong() {
        // Servers routinely mislabel favicons; magic bytes win over the header.
        let png = [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0];
        assert_eq!(
            decodable_image_mime("application/octet-stream", &png),
            Some("image/png")
        );
        assert_eq!(
            decodable_image_mime("text/plain", &[0xFF, 0xD8, 0xFF, 0]),
            Some("image/jpeg")
        );
        assert_eq!(decodable_image_mime("", b"GIF89a...."), Some("image/gif"));
        // Genuinely unknown bytes stay rejected.
        assert_eq!(decodable_image_mime("", b"not an image"), None);
    }
