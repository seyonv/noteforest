# Notes

A native macOS + iOS app that imports your existing notes and **auto-organizes them into a clean hierarchical tree** — powered by Claude.

Drop in 800 markdown notes from Apple Notes (or Bear, Obsidian, anything that exports `.md`) and watch them sort themselves into categories that actually make sense. No tagging. No manual filing. No keyword rules to maintain.

```
Poker
├── Strategy & Theory
├── Preflop
├── Postflop
└── Session Notes
Work & Projects
├── Sales & Outreach
├── Strategy & Planning
└── Tasks & Checklists
Personal
├── Travel
├── Health & Wellness
└── Shopping & Errands
Quick Captures
…
```

---

## Features

- **Two-pass categorization with Claude** — first builds a taxonomy from all your note titles, then assigns each note to a category in parallel batches.
- **Local fallback categorizer** — heuristic categorization (no API key required) for offline use or before you've added a key. Detects contacts, code, and ~25 topic patterns.
- **Streaming tree visualization** — the category tree builds itself live as notes flow in, with batched UI animations.
- **Two views: Original & Organized** — flip between source-order browsing and topic-grouped sections with synthesized highlights.
- **⌘K command palette** — fuzzy-search notes, jump to categories, run actions.
- **Menu bar quick capture** — `⌥⌘N` to drop a note from anywhere without opening the window.
- **TODO extraction** — pulls actionable items out of your notes into a unified list.
- **Markdown import** — works with any folder of `.md` files. Nested folders are walked recursively.
- **Local-first storage** — SwiftData persistence. Your notes never leave your machine except for the categorization API call.
- **API key in Keychain** — never written to disk in plaintext, never committed.

---

## Requirements

- macOS 14+ (Sonoma) or iOS 17+
- Xcode 15+
- Swift 5.9
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (for regenerating the `.xcodeproj` from `project.yml`)
- A [Claude API key](https://console.anthropic.com/) — optional, only needed for the LLM categorizer. The local heuristic categorizer works with no key.

---

## Install

```bash
# 1. Clone
git clone <your-repo-url> notes
cd notes

# 2. Install XcodeGen (one-time, if you don't have it)
brew install xcodegen

# 3. Generate the Xcode project
xcodegen generate

# 4. Open
open NotesApp.xcodeproj
```

In Xcode:

- Pick the **NotesApp** scheme for macOS, or **NotesAppiOS** for the iOS build.
- Hit **⌘R** to run.

### First-run setup

1. Launch the app — you'll see the import selector.
2. (Optional) Open **Settings → API Key** and paste your Claude API key. It's stored in the macOS Keychain.
3. Pick a folder of `.md` files (or import individual files).
4. Watch the tree build itself.

> No API key? The app falls back to the local heuristic categorizer — same UI, same streaming animation, no network calls.

---

## How it works

```
Markdown files
    │
    ▼
┌─────────────────┐
│ MarkdownParser  │  reads .md, extracts title/body, skips empties + image-only
└─────────────────┘
    │
    ▼
┌──────────────────────────────────────┐
│ CategorizationEngine (Claude)        │
│  Pass 1: build taxonomy from titles  │
│  Pass 2: assign notes (4× parallel)  │
│   ─or─                               │
│ LocalCategorizer (offline fallback)  │
└──────────────────────────────────────┘
    │
    ▼
┌──────────────────┐
│ CategoryTreeStore │  thread-safe tree mutation via Swift actor
└──────────────────┘
    │
    ▼
┌──────────────────┐
│ SwiftData store   │  CategoryNode + NoteEntry, persists locally
└──────────────────┘
    │
    ▼
   UI
```

### Key modules

| Module                                         | Role                                                        |
| ---------------------------------------------- | ----------------------------------------------------------- |
| `NotesApp/Services/MarkdownParser.swift`       | Walks a directory of `.md` files, extracts title/body       |
| `NotesApp/Services/CategorizationEngine.swift` | Two-pass Claude categorization with parallel batches        |
| `NotesApp/Services/LocalCategorizer.swift`     | Heuristic categorization (no API needed)                    |
| `NotesApp/Services/CategoryTreeStore.swift`    | Actor-isolated tree mutation; prevents duplicate categories |
| `NotesApp/Services/NoteSynthesizer.swift`      | Generates topic summaries for the Organized view            |
| `NotesApp/Services/TodoExtractor.swift`        | Pulls action items out of note bodies                       |
| `NotesApp/Services/ClaudeAPIClient.swift`      | Thin wrapper around `/v1/messages`                          |
| `NotesApp/Services/KeychainService.swift`      | Save/load/delete API key in macOS Keychain                  |

---

## Running the tests

The test bundle uses Swift Testing (`@Test`) and runs against the macOS target.

**Via Xcode:**

- Open `NotesApp.xcodeproj`, select the **NotesApp** scheme, and hit **⌘U**.

**Via command line:**

```bash
xcodebuild test \
  -project NotesApp.xcodeproj \
  -scheme NotesApp \
  -destination 'platform=macOS'
```

### What's covered

56 tests across 7 files:

| Test file                      | Coverage                                                        |
| ------------------------------ | --------------------------------------------------------------- |
| `MarkdownParserTests.swift`    | Title extraction, image-only skipping, nested directories       |
| `CategoryTreeStoreTests.swift` | Path creation, reuse, depth clamping, case-insensitive matching |
| `LocalCategorizerTests.swift`  | Errands, poker, contacts, code, fragments, conferences, sales   |
| `NoteSynthesizerTests.swift`   | Topic grouping, sub-section creation, bold highlights           |
| `TreeViewModelTests.swift`     | Streaming state, progress, expand/collapse, snapshot merging    |
| `TodoExtractorTests.swift`     | Action verbs, "need to" patterns, checkboxes, deduplication     |
| `NotesAppTests.swift`          | Build smoke test                                                |

The tests **don't hit the Claude API** — `CategorizationEngine` is exercised indirectly through the deterministic local categorizer and the tree store.

---

## Privacy

- **Notes stay local.** The only network call is to Claude's API, and only the titles + first 200 chars of each note's body are sent for categorization.
- **API key never written to disk in plaintext.** It lives in the macOS Keychain.
- **No telemetry.** No analytics, no crash reports, no third-party SDKs.
- **No notes are committed to this repo.** Sample notes under `Resources/SampleNotes/` are intentionally synthetic test fixtures. The `.gitignore` blocks personal note directories and exported note bundles.

---

## Project layout

```
NotesApp/                  shared Swift code (Models, Services, ViewModels, Views)
NotesAppMac/               macOS-only code: menu bar capture, entitlements
NotesAppiOS/               iOS-only Info.plist
Tests/                     XCTest / Swift Testing target
Resources/
  ├── Assets.xcassets/     app icons
  └── SampleNotes/         synthetic test fixtures
project.yml                XcodeGen spec — source of truth for the project
```

The `.xcodeproj` is not checked in. Regenerate it with `xcodegen generate` after pulling.

---

## Contributing

1. Edit Swift sources directly in Xcode (or your editor of choice).
2. If you add/remove source folders or targets, edit `project.yml` and re-run `xcodegen generate`.
3. Add tests for new services in `Tests/` — the file naming convention is `<ServiceName>Tests.swift`.
4. Run **⌘U** before opening a PR.

---

## License

MIT — see [LICENSE](LICENSE).
