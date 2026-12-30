---
hide:
  - navigation
---

# Skippy

Skippy is a self-hosted notes app for the web, iOS, Android, macOS, and
Windows. It works offline and syncs when a device reconnects.

<a href="https://apps.apple.com/us/app/skippy-notes/id6829535007" target="_blank" rel="noopener"><img src="assets/app-store-badge.svg" alt="Download on the App Store" height="40"></a>

## Tour

These screenshots show the demo workspace. To get one in your own account,
tick **Fill with demo items** when you create it.

=== "Desktop"

    <div class="carousel">
      <div class="carousel__track" tabindex="0" role="region" aria-label="Desktop screenshots">
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-notes.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-notes.webp" alt="Your notes at a glance" loading="lazy"></a>
          <figcaption><strong>Your notes at a glance</strong>Checklists, Markdown, photos and trackers side by side, with pinned notes, labels and colours.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-note-kinds.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-note-kinds.webp" alt="Every kind of note" loading="lazy"></a>
          <figcaption><strong>Every kind of note</strong>Drawings, counters and habit streaks, link bookmarks, and reminders that repeat.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-board-dark.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-board-dark.webp" alt="Boards" loading="lazy"></a>
          <figcaption><strong>Boards</strong>Drag notes between columns. Shown here in dark mode with a blue accent.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-journal.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-journal.webp" alt="A calendar for journaling" loading="lazy"></a>
          <figcaption><strong>A calendar for journaling</strong>Entries filed by day, a writing streak, and what you wrote on this day in earlier years.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-markdown.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-markdown.webp" alt="Markdown and note links" loading="lazy"></a>
          <figcaption><strong>Markdown and note links</strong>Type <code>[[</code> to link another note. Each note lists the notes linking to it.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-checklist.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-checklist.webp" alt="Nested checklists" loading="lazy"></a>
          <figcaption><strong>Nested checklists</strong>Three levels of subtasks, with a reminder on any single item.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-chat.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-chat.webp" alt="Chat with your notes" loading="lazy"></a>
          <figcaption><strong>Chat with your notes</strong>Answers cite the notes they come from, and the assistant can create a note for you.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-search.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-search.webp" alt="Search by meaning" loading="lazy"></a>
          <figcaption><strong>Search by meaning</strong>“trip to Portugal” finds the Lisbon notes without sharing a word with them.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-reminders.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-reminders.webp" alt="Reminders" loading="lazy"></a>
          <figcaption><strong>Reminders</strong>Everything that is due, by day, beside a month calendar.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/desktop-history.webp" target="_blank" rel="noopener"><img src="assets/screenshots/desktop-history.webp" alt="Version history" loading="lazy"></a>
          <figcaption><strong>Version history</strong>Every earlier copy of a note, ready to restore.</figcaption>
        </figure>
      </div>
    </div>

=== "Phone"

    <div class="carousel carousel--phone">
      <div class="carousel__track" tabindex="0" role="region" aria-label="Phone screenshots">
        <figure class="carousel__slide">
          <a href="assets/screenshots/phone-notes.webp" target="_blank" rel="noopener"><img src="assets/screenshots/phone-notes.webp" alt="Notes" loading="lazy"></a>
          <figcaption><strong>Notes</strong>The same notes, laid out for a phone.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/phone-checklist.webp" target="_blank" rel="noopener"><img src="assets/screenshots/phone-checklist.webp" alt="Checklists" loading="lazy"></a>
          <figcaption><strong>Checklists</strong>Drag to reorder or nest, and set a reminder per item.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/phone-board.webp" target="_blank" rel="noopener"><img src="assets/screenshots/phone-board.webp" alt="Boards" loading="lazy"></a>
          <figcaption><strong>Boards</strong>One column at a time; tap a column name to jump to it.</figcaption>
        </figure>
        <figure class="carousel__slide">
          <a href="assets/screenshots/phone-chat.webp" target="_blank" rel="noopener"><img src="assets/screenshots/phone-chat.webp" alt="Chat" loading="lazy"></a>
          <figcaption><strong>Chat</strong>Ask about your notes from anywhere.</figcaption>
        </figure>
      </div>
    </div>

## Features

- Text, Markdown, checklist, audio, drawing, and counter/habit notes with files, images, and links. A note that is just a link shows as a bookmark. Markdown text can take a colour or a coloured background.
- Links between notes: type `[[` in a note to link another, and each note
  lists the notes linking to it.
- Workspaces, collections, labels, boards, reminders, search, and backups.
- Notes you can assign to someone in a shared workspace. They are notified, and
  `assignee:me` finds what is yours.
- Templates: keep a note as a template and start new ones from it. They have
  their own page, shared with the workspace, and stay out of search and boards.
- Import from Google Keep: in Settings, open Backup & import, choose Import
  from Google Keep, and pick the Keep zip from
  [Google Takeout](https://takeout.google.com).
- Real-time collaboration and offline edits.
- Opens without a connection, in the browser too. A browser only allows that
  over HTTPS (or on `localhost`), after one visit online.
- Start a note from outside the app: on iOS, ask Siri ("New note in Skippy")
  or add the New Note, New Checklist or Voice Note control to Control Center,
  the Lock Screen or the Action Button; on Android, add the New note
  quick-settings tile or long-press the app icon.
- Optional transcription, image text recognition, semantic search, and AI
  tools. The owner of a workspace sets up the AI once, and everyone in the
  workspace uses it. See [Voice, search and AI](services.md).
- An MCP server for AI assistants such as Claude. See
  [Connect an AI assistant](assistants.md).

!!! note "Mobile availability"

    The iOS app is on the [App Store](https://apps.apple.com/us/app/skippy-notes/id6829535007).
    Android needs more testers before a public release. Both can be installed
    directly; direct iOS installs need refreshing every seven days.

## Find your way

| To | Read |
| --- | --- |
| Get Skippy running | [Set up Skippy](setup.md) |
| Add transcription, search by meaning or AI | [Voice, search and AI](services.md) |
| Let Claude or another assistant use your notes | [Connect an AI assistant](assistants.md) |
| Install the phone app | [Mobile apps](devices.md) |
| Restore a backup, or move to another machine | [Backups](backups.md) |
| Look up a server setting | [Configuration](configuration.md) |
