# Implementation Plan — Nihongo Checker v1.3

> Based on PRD v1.3 (March 2026)
> Status legend: `[x]` = not started · `[~]` = in progress · `[x]` = done

---

## Overview

Three sprints to deliver a fully functional Nihongo Checker with IndexedDB storage, Ollama integration, and history management.

| Sprint | Theme | Stories | Priority |
|---|---|---|---|
| Sprint 1 | Core Foundation | US-17, US-18, US-16, US-04, US-05, US-06, US-07, US-01, US-02, US-03 | P0 |
| Sprint 2 | History & Features | US-08, US-09, US-10, US-11, US-12 | P1 |
| Sprint 3 | Polish & Mobile | US-13, US-14, US-15 | P2 |

---

## Sprint 1 — Core Foundation

**Goal:** A working grammar checker with Ollama integration, settings persisted in IndexedDB, and onboarding for new users.

### Phase 1.1 — Infrastructure Setup

#### Task 1: IndexedDB schema (`feature/indexeddb-schema`)
**Story:** US-17
**Files to create/modify:**
- `assets/js/db.js` — Dexie schema definition
- `assets/package.json` — add Dexie.js dependency (pinned version)

```
[x] Create assets/js/db.js with Dexie schema
[x] Add dexie to package.json (pin version ~4.x)
[x] Run npm install in assets/
[x] Verify db.js exports singleton db instance
```

#### Task 2: LiveView DB Hook (`feature/db-hook`)
**Story:** US-18
**Files to create/modify:**
- `assets/js/hooks/db_hook.js` — DbHook implementation
- `assets/js/app.js` — register DbHook

```
[x] Create assets/js/hooks/db_hook.js
[x] Implement db:load_settings handler
[x] Implement db:save_settings handler
[x] Implement db:save_history handler
[x] Implement db:load_history handler
[x] Implement db:delete_history handler
[x] Register DbHook in app.js
```

#### Task 3: localStorage Migration (`feature/localstorage-migration`)
**Story:** US-16
**Files to create/modify:**
- `assets/js/migration.js` — migration logic
- `assets/js/app.js` — call migration on startup

```
[x] Create assets/js/migration.js
[x] Implement migrateFromLocalStorage() function
[x] Check migration flag before running
[x] Migrate settings record
[x] Migrate history records (drop old IDs)
[x] Set migration flag after completion
[x] Remove old localStorage keys
[x] Wrap in try-catch (non-blocking)
[x] Call migration from app.js before LiveSocket init
```

---

### Phase 1.2 — Settings & Setup

#### Task 4: Settings — Ollama URL & Model (`feature/settings-ollama-url` + `feature/settings-model-selection`)
**Stories:** US-04, US-05
**Files to create/modify:**
- `lib/nihongo_check_web/live/checker_live.ex` — handle_event for settings
- `lib/nihongo_check_web/live/checker_live.html.heex` — settings UI

```
[x] Add settings form to checker_live.html.heex
[x] Pre-fill Ollama URL default (http://localhost:11434)
[x] Add model name input field
[x] Add save_settings LiveView event handler
[x] Push db:save_settings to hook on save
[x] Handle db:settings_loaded from hook on mount
[x] Load settings from IndexedDB on mount
```

#### Task 5: Connection Test (`feature/connection-test`)
**Story:** US-06
**Files to create/modify:**
- `lib/nihongo_check/ollama.ex` — test_connection/1 function
- `lib/nihongo_check_web/live/checker_live.ex` — test_connection event

```
[x] Add test_connection/1 to NihongoCheck.Ollama
[x] Call GET /api/tags on Ollama to verify it's running
[x] Return {:ok, models} or {:error, reason}
[x] Add test_connection event handler in LiveView
[x] Push db:save_settings with setup_complete: true on success
[x] Show success/failure flash message
[x] Disable grammar check if setup_complete is false
```

#### Task 6: Onboarding Guide (`feature/onboarding-guide`)
**Story:** US-07
**Files to create/modify:**
- `lib/nihongo_check_web/live/checker_live.html.heex` — onboarding UI
- `lib/nihongo_check_web/live/checker_live.ex` — show/hide logic

```
[x] Create onboarding section in template
[x] Show when settings.setup_complete == false (or settings nil)
[x] Step 1: Install Ollama — link to ollama.ai
[x] Step 2: Pull model — show ollama pull qwen3:8b command
[x] Step 3: Configure URL and test — point to settings
[x] Model suggestions based on RAM input (US-12 preview)
[x] Dismiss once setup_complete is true
```

---

### Phase 1.3 — Grammar Check Core

#### Task 7: Ollama Integration (`feature/grammar-check-core`)
**Story:** US-01
**Files to create/modify:**
- `lib/nihongo_check/ollama.ex` — check_grammar/4 function
- `mix.exs` — ensure HTTPoison/Finch dependency

```
[x] Create lib/nihongo_check/ollama.ex
[x] Implement check_grammar(text, tone, model, url) function
[x] Build prompt with tone and JSON output instruction
[x] POST to /api/generate with stream: false
[x] Parse JSON response (handle markdown wrapping)
[x] Validate response schema (corrected_text, corrections, no_errors)
[x] Return {:ok, corrected_text, corrections} or {:error, reason}
[x] Handle timeouts (30s) and connection errors
```

#### Task 8: Error Display (`feature/error-explanation-display`)
**Story:** US-02
**Files to create/modify:**
- `lib/nihongo_check_web/live/checker_live.html.heex` — corrections display
- `lib/nihongo_check_web/live/checker_live.ex` — handle check event

```
[x] Add grammar check form (textarea + submit) to template
[x] Show corrected text output section
[x] Render corrections list with: original, fixed, reason, type badge
[x] Show "No errors found" message when no_errors is true
[x] Show loading state during check
[x] Handle and display error messages (Ollama unavailable, timeout, etc.)
```

#### Task 9: Tone Selector (`feature/tone-selector`)
**Story:** US-03
**Files to modify:**
- `lib/nihongo_check_web/live/checker_live.html.heex` — tone UI
- `lib/nihongo_check_web/live/checker_live.ex` — state management

```
[x] Add tone selector (5 buttons: Email Keigo / Polite / Formal / Casual / Kansai)
[x] Default selection: formal
[x] Pass selected tone to grammar check handler
[x] Highlight selected tone button
```
> Note: Upgraded từ 3 tones (plan) lên 5 tones (email_keigo, polite, formal, casual, kansai) theo ai-integration.md.

---

## Sprint 2 — History & Features

**Goal:** Full history management (save, view, filter, delete, export) and model suggestions.

### Phase 2.1 — History Auto-Save

#### Task 10: Save history after check (`feature/history-auto-save`)
**Story:** US-08
**Files to modify:**
- `lib/nihongo_check_web/live/checker_live.ex` — push save event after check

```
[x] After successful grammar check, push db:save_history event
[x] Include all required fields: input, corrected, corrections, tone, model, no_errors
[x] Set timestamp to current ISO 8601 datetime
[x] Handle db:history_saved response (optional: show toast)
```

---

### Phase 2.2 — History View & Management

#### Task 11: History page/view (`feature/history-view-filter`)
**Story:** US-09
**Files to create/modify:**
- `lib/nihongo_check_web/live/history_live.ex` — history LiveView (or panel in checker_live)
- `lib/nihongo_check_web/live/history_live.html.heex` — history template

```
[x] Create history view (separate LiveView or tab in main view)
[x] Load history from IndexedDB on mount via db:load_history
[x] Display records list (most recent first)
[x] Each row: timestamp, input preview (truncated 80 chars), tone, model
[x] Expandable row: show full corrections details
[x] Filter UI: tone filter (All / 5 tones) — fixed tone mismatch (keigo→email_keigo)
[x] Apply filters client-side via JS / hook events
[x] Show total record count
[x] Show empty state when no records
[x] Filter by model dropdown
[x] Filter by date range (today/week/month)
```

#### Task 12: Delete history (`feature/history-delete`)
**Story:** US-10
**Files to modify:**
- History view template and LiveView

```
[x] Delete button on each history row
[x] Handle delete event: push db:delete_history with id
[x] Update UI on db:deleted response
[x] "Clear All" button with confirmation dialog
[x] Handle clear all: push db:delete_history without id
[x] Update UI after all cleared
```

#### Task 13: Export JSON (`feature/history-export`)
**Story:** US-11
**Files to modify:**
- History view template
- `assets/js/hooks/db_hook.js` — add export handler

```
[x] "Export JSON" button in history view
[x] Hook fetches all history records from IndexedDB
[x] Creates JSON Blob with all records
[x] Triggers browser download with filename nihongo_checker_history_YYYYMMDD.json
[x] No server involvement — pure client-side
```

---

### Phase 2.3 — Model Suggestions

#### Task 14: Model suggestions UI (`feature/model-suggestions`)
**Story:** US-12
**Files to modify:**
- Onboarding/settings UI
- `lib/nihongo_check_web/live/checker_live.ex` — RAM input handler

```
[x] Add RAM input field in onboarding and settings
[x] Calculate suggestion client-side (JS) or in LiveView handle_event
[x] Show recommended model and ollama pull command
[x] Suggestions:
    - < 4 GB: mistral:7b
    - 4–8 GB: qwen3:8b
    - 8+ GB: qwen3:72b or llama2:13b
[x] Allow user to copy the pull command
```

---

## Sprint 3 — Polish & Mobile

**Goal:** Visual polish, inline diff, copy feature, and responsive mobile layout.

### Phase 3.1 — Diff Highlighting

#### Task 15: Inline diff (`feature/diff-highlight`)
**Story:** US-13
**Files to modify:**
- Template for corrections display
- Possibly add a JS diff utility

```
[x] Choose a lightweight diff approach (character level, LCS algorithm)
[x] Highlight changed characters in corrected text vs original
[x] Style: additions in green, deletions in red/strikethrough
[x] Apply on full corrected text (DiffHook in assets/js/hooks/diff_hook.js)
```

---

### Phase 3.2 — Copy & UX

#### Task 16: Copy result (`feature/copy-result`)
**Story:** US-14
**Files to modify:**
- Corrected text output template
- Small JS snippet or hook event

```
[x] Add "Copy" button next to corrected text
[x] Use navigator.clipboard.writeText() on click
[x] Change button label to "Copied!" on success
[x] Reset back to "Copy" after 2 seconds
```

---

### Phase 3.3 — Responsive UI

#### Task 17: Mobile responsiveness (`feature/responsive-ui`)
**Story:** US-15
**Files to modify:**
- `lib/nihongo_check_web/live/checker_live.html.heex`
- `assets/css/app.css` (if custom CSS needed)

```
[x] Test at 375px width (iPhone SE baseline)
[x] Ensure textarea is full-width and touch-friendly
[x] Tone selector: grid-cols-3 on mobile, grid-cols-5 on sm+
[x] Corrections list: readable on small screens
[x] History view: filter dùng flex-wrap, usable on mobile
[x] No horizontal overflow
[ ] Verify on Safari iOS (IndexedDB behavior) — manual test cần thiết
```

---

### Phase 3.4 — Layout Redesign

#### Task 18: Result Panel Floating Layout (`feature/result-panel-floating`)
**Story:** (UI polish — không map trực tiếp vào user story hiện có)
**Files to create/modify:**
- `lib/nihongo_check_web/live/checker_live.html.heex` — restructure layout thành 2 cột, input trái / result phải
- `assets/css/app.css` — styles cho floating panel nếu Tailwind utilities không đủ

```
[x] Dời textarea input và tone selector sang cột bên trái
[x] Tạo floating panel bên phải hiển thị kết quả (corrected text + corrections list)
[x] Panel bên phải chỉ hiện khi có result (ẩn khi chưa check)
[x] Panel nổi: dùng sticky positioning, có shadow và border rõ ràng
[x] Scroll độc lập: panel phải scroll riêng, không ảnh hưởng trang
[x] Responsive: trên mobile (< lg) panel xếp dưới input thay vì floating
[x] Giữ nguyên các button Copy, diff highlight trong panel mới
[ ] Test layout ở các breakpoint: mobile 375px, tablet 768px, desktop 1280px
```

---

## File Map — What Needs to Be Created or Modified

### New Files
| File | Sprint | Purpose |
|---|---|---|
| `assets/js/db.js` | 1 | Dexie.js schema |
| `assets/js/migration.js` | 1 | localStorage → IndexedDB migration |
| `assets/js/hooks/db_hook.js` | 1 | LiveView ↔ IndexedDB bridge |
| `lib/nihongo_check/ollama.ex` | 1 | Ollama AI integration |
| `lib/nihongo_check_web/live/checker_live.ex` | 1 | Main grammar checker LiveView |
| `lib/nihongo_check_web/live/checker_live.html.heex` | 1 | Main template |

### Modified Files
| File | Sprint | Changes |
|---|---|---|
| `assets/js/app.js` | 1 | Register DbHook, call migration |
| `assets/package.json` | 1 | Add Dexie.js dependency |
| `mix.exs` | 1 | Verify HTTPoison or Finch present |

---

## Dependencies Between Tasks

```
Task 1 (db.js) ──────────────────────────────→ Task 2 (db_hook.js)
Task 1 (db.js) ──────────────────────────────→ Task 3 (migration.js)
Task 2 (db_hook.js) + Task 7 (ollama.ex) ──→ Task 8 (error display)
Task 8 (error display) + Task 9 (tone) ─────→ Task 10 (history save)
Task 10 (history save) ─────────────────────→ Task 11 (history view)
Task 11 (history view) ─────────────────────→ Task 12 (history delete)
Task 11 (history view) ─────────────────────→ Task 13 (history export)
Task 8 (check core) ────────────────────────→ Task 15 (diff highlight)
```

---

## Open Questions (from PRD)

| # | Question | Decision |
|---|---|---|
| 1 | Import JSON (restore from backup) — same sprint as export? | TBD |
| 2 | Max 1000 history records or let user manage? | TBD |
| 3 | Show IndexedDB storage estimate on history page? | TBD |
| 4 | v2 Vocabulary Deck — stay with IndexedDB or migrate to SQLite WASM? | TBD |
