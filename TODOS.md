# TODOS

## Engineering Tasks (Priority)

- [ ] **Build Apple Notes SQLite parser module** — Standalone Swift module that reads `NoteStore.sqlite`, decompresses gzip+protobuf `ZICNOTEDATA.ZDATA` blobs, and extracts plain text + metadata (title, creation date). This is the highest-risk engineering task — the format is undocumented and could break between macOS versions. Build this first with a sample database for testing. Reference: `apple_cloud_notes_parser` (Ruby, open-source) for format understanding. Must handle: file locks (copy to temp dir), permission denied, corrupt data, empty notes, image-only notes.

## Design Tasks

- [ ] **Create hero preview animation** — Design and build the 5-second looping animation of a sample tree building itself, shown before the import selector. This is the first thing users see and sets the emotional tone for the entire product. Requires sample note data and reuses the real tree component. Should be built early — before the import flow is complete — so it can be tested independently.
