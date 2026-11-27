# Notion Clean Writer

TextKit 2 editor pulls a real Notion page, colors parts of speech and deletes struck lines in one tap.

**Reviewed 2026-11-27** · 2026-08-20 → 2026-08-20 · 1 commit

- **What it is** — SwiftUI iOS editor backed by Notion's public API, with the token in the Keychain.
- **Focus** — Clean writing without Notion's Electron editor: decide what to cut by striking it.
- **Learning outcome** — Pull, strike, run Magic Clean and push a page back with real Notion annotations.
- **Innovation** — Pages with unsupported block types are refused on pull, so nothing round-trips into data the app cannot restore.
- **Build** — one-day build, 1 commit

## Screenshots / evidence

No captured visual surface — native TextKit 2 editor; no screenshots committed.

## Run

```bash
xcodegen generate
open NotionCleanWriter.xcodeproj   # or: flowdeck run -w NotionCleanWriter.xcodeproj -s NotionCleanWriter -S "iPhone Air"
flowdeck test -w NotionCleanWriter.xcodeproj -s NotionCleanWriter -S "iPhone Air"
```

## Details

Create an internal integration at notion.so/my-integrations and connect it to the page under ••• → Connections. Push replaces all page children — use a dedicated writing page.
