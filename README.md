# Notion Clean Writer

**A native SwiftUI writing surface for Notion pages — with the clean-writing mode Notion doesn't have.**

Notion's desktop app is an Electron wrapper; even its iOS app renders the editor as web
content. This is a clean-room, fully native (TextKit 2) editor that pulls a real Notion
page over the public API, lets you write with live part-of-speech highlighting and a
glowing caret, strike out text you're unsure about, and then **Magic Clean** — one tap
deletes everything you struck, and pushes the clean page back to Notion.

Strike/keep is the whole interaction. Everything else stays out of the way.

## The loop

1. **Pull** — the page's blocks come down via `GET /blocks/{id}/children`; Notion's
   `strikethrough: true` rich-text annotations become `~~...~~` marks, headings become
   `#`/`##`/`###` lines.
2. **Write** — one native text view. Nouns, verbs, and adjectives get color
   (on-device `NaturalLanguage`, debounced off the main thread). Struck text renders
   dimmed and lined-through. No format menus.
3. **Strike** — select, tap ~~S~~. Deciding what to cut *is* the editing.
4. **Magic Clean** — removes every complete `~~...~~` block, collapses the seams,
   drops fully-struck lines. Pure function, pinned by tests, idempotent.
5. **Push** — blocks are replaced on the Notion page (real `strikethrough`
   annotations, not markers), then re-pulled so the editor shows exactly what Notion
   stored.

## Setup

```bash
xcodegen generate
open NotionCleanWriter.xcodeproj   # or: flowdeck run -w NotionCleanWriter.xcodeproj -s NotionCleanWriter -S "iPhone Air"
```

1. Create an internal integration at [notion.so/my-integrations](https://www.notion.so/my-integrations).
2. In Notion, open the page you want to write in → `•••` → Connections → add the integration.
3. Launch the app, paste the token (stored in the Keychain), pick the page.

## Constraints (v1, by design)

- Paragraphs and headings 1–3 only. A page containing any other block type is
  **refused on pull** — the app never edits what it can't round-trip safely.
- Push is a full replace of the page's children. Use a dedicated writing page.
- A literal `~~text~~` typed in Notion round-trips into a real strikethrough
  annotation — same convention as the [Clean Writer web app](https://clean-writer.vercel.app).

## Tests

```bash
flowdeck test -w NotionCleanWriter.xcodeproj -s NotionCleanWriter -S "iPhone Air"
```

19 tests pin the pure core: `MagicClean` semantics, `NotionMarkdown` blocks↔text
round-trip, and `SyntaxStyler` tokenization (which mirrors the mapper exactly, so
what the editor styles is precisely what push sends).
