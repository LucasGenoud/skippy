//! Integration tests for the HTTP API, one module per area.
//! The shared harness (in-memory app, request helpers, fakes) lives in
//! [`helpers`].

mod collections;
mod helpers;

mod assignees;
mod attachments;
mod avatars;
mod audio;
mod auth;
mod chat;
mod checklist_history;
mod cors;
mod data_notes;
mod events;
mod labels;
mod llm;
mod mcp;
mod notes;
mod notify;
mod ocr;
mod password_reset;
mod rewrite;
mod search;
mod services;
mod settings;
mod share_links;
mod sharing;
mod sso;
mod stages;
mod templates;
mod unfurl;
mod versions;
mod workspace_ai;
mod workspaces;
