# User Stories — Nihongo Checker v1.3

> Generated from PRD v1.3 (March 2026)
> Status legend: `[ ]` = not started · `[~]` = in progress · `[x]` = done

---

## Epic 1: Grammar Checking (Sprint 1 — P0)

### US-01: Check Japanese text for errors
**As a** Japanese language learner,
**I want to** paste my Japanese text and receive grammar corrections,
**so that** I can identify and learn from my mistakes.

**Acceptance Criteria:**
- [x] User can input Japanese text into a textarea
- [x] User can click a "Check" button to submit
- [x] App sends text to Ollama and receives structured corrections
- [x] Loading state is shown while waiting for Ollama response
- [x] Corrected text is displayed alongside original

**Branch:** `feature/grammar-check-core`

---

### US-02: View detailed error explanations
**As a** Japanese language learner,
**I want to** see each individual error with an explanation,
**so that** I understand why a correction was made.

**Acceptance Criteria:**
- [x] Each correction shows: original text, fixed text, reason, error type
- [x] Error type is one of: `grammar`, `politeness`, `word_choice`, `kanji`
- [x] Reason is displayed in Vietnamese (user's native language)
- [x] When no errors are found, show a "No errors found" message

**Branch:** `feature/error-explanation-display`

---

### US-03: Select writing tone
**As a** Japanese language learner,
**I want to** select the tone/register before checking my text,
**so that** corrections match the context I'm writing in.

**Acceptance Criteria:**
- [x] Tone selector with three options: Formal / Casual / Keigo
- [x] Selected tone is sent to Ollama with the grammar check request
- [x] Default tone is `formal`
- [x] Tone selection persists within the session

**Branch:** `feature/tone-selector`

---

## Epic 2: Settings & Setup (Sprint 1 — P0)

### US-04: Configure Ollama URL
**As a** user setting up the app for the first time,
**I want to** enter the URL where my Ollama instance is running,
**so that** the app can connect to it for grammar checking.

**Acceptance Criteria:**
- [x] Settings page/modal allows entering Ollama URL
- [x] Default value pre-filled: `http://localhost:11434`
- [x] URL is saved to IndexedDB `settings` table on save
- [x] URL is loaded from IndexedDB on app startup

**Branch:** `feature/settings-ollama-url`

---

### US-05: Select AI model
**As a** user,
**I want to** choose which Ollama model to use for grammar checking,
**so that** I can pick a model I've already downloaded.

**Acceptance Criteria:**
- [x] Settings allows entering/selecting model name (e.g. `qwen3:8b`)
- [x] Selected model is saved to IndexedDB settings
- [x] Model name is sent with every grammar check request
- [x] Previously selected model is restored on next visit

**Branch:** `feature/settings-model-selection`

---

### US-06: Test Ollama connection
**As a** user configuring settings,
**I want to** test my Ollama connection before using the app,
**so that** I know it's working correctly.

**Acceptance Criteria:**
- [x] "Test Connection" button in settings
- [x] App calls Ollama endpoint and shows success/failure
- [x] `setup_complete` is set to `true` in IndexedDB on success
- [x] `last_tested` timestamp is saved on successful test
- [x] Grammar check is disabled if `setup_complete` is false

**Branch:** `feature/connection-test`

---

### US-07: Onboarding guide for new users
**As a** first-time user,
**I want to** see clear instructions for installing Ollama and pulling a model,
**so that** I can get started without needing external documentation.

**Acceptance Criteria:**
- [x] Onboarding screen shown when `setup_complete` is false
- [x] Step-by-step instructions for: install Ollama → pull model → configure URL
- [x] Link or command shown for each step
- [x] Can be dismissed once setup is complete
- [x] Can be re-accessed from settings

**Branch:** `feature/onboarding-guide`

---

## Epic 3: History Management (Sprint 2 — P1)

### US-08: Auto-save grammar check history
**As a** user,
**I want** each grammar check to be automatically saved,
**so that** I can review my corrections later.

**Acceptance Criteria:**
- [x] Every successful grammar check saves to IndexedDB `history` table
- [x] Record includes: `input`, `corrected`, `corrections[]`, `tone`, `model`, `timestamp`, `no_errors`
- [x] Saving is silent (no confirmation prompt)
- [x] No FIFO limit — all records are kept

**Branch:** `feature/history-auto-save`

---

### US-09: View and filter history
**As a** user,
**I want to** browse my grammar check history with filters,
**so that** I can find and review specific past checks.

**Acceptance Criteria:**
- [x] History page shows all past checks (most recent first)
- [x] Filters: by tone (`formal`/`casual`/`keigo`), by model, by date range (today/this week/this month)
- [x] Each record shows: timestamp, first line of input (truncated), tone, model
- [x] Expanding a record shows full details (all corrections)
- [x] Total record count shown on history page
- [x] All filtering is client-side (no server calls)

**Branch:** `feature/history-view-filter`

---

### US-10: Delete history entries
**As a** user,
**I want to** delete individual or all history entries,
**so that** I can manage my stored data.

**Acceptance Criteria:**
- [x] Delete button on each history record
- [x] "Clear All History" button on history page
- [x] Confirmation prompt before clearing all history
- [x] No confirmation needed for single record deletion
- [x] UI updates immediately after deletion

**Branch:** `feature/history-delete`

---

### US-11: Export history as JSON
**As a** user,
**I want to** export my history to a JSON file,
**so that** I can back up my data or use it elsewhere.

**Acceptance Criteria:**
- [x] "Export JSON" button on history page
- [x] Exports all history records as a JSON file
- [x] Filename format: `nihongo_checker_history_YYYYMMDD.json`
- [x] Export runs entirely in-browser (no server needed)
- [x] File is downloaded directly by the browser

**Branch:** `feature/history-export`

---

### US-12: Model suggestions based on RAM
**As a** new user setting up Ollama,
**I want to** receive model recommendations based on my available RAM,
**so that** I choose a model that will run well on my machine.

**Acceptance Criteria:**
- [x] Input field for user to enter their available RAM (GB)
- [x] Suggestions shown:
  - < 4 GB → `mistral:7b`
  - 4–8 GB → `qwen3:8b`
  - 8+ GB → `qwen3:72b` or `llama2:13b`
- [x] Suggestion includes the `ollama pull <model>` command
- [x] Suggestions shown during onboarding and in settings

**Branch:** `feature/model-suggestions`

---

## Epic 4: UI Polish (Sprint 3 — P2)

### US-13: Inline diff highlighting
**As a** user reviewing corrections,
**I want to** see the exact characters that changed highlighted inline,
**so that** I can quickly spot what was corrected.

**Acceptance Criteria:**
- [ ] Changed words/characters highlighted in the corrected text view
- [ ] Additions shown in green, removals shown in red (or strikethrough)
- [ ] Works for both full-text diff and per-correction diff

**Branch:** `feature/diff-highlight`

---

### US-14: Copy result to clipboard
**As a** user,
**I want to** copy the corrected text with one click,
**so that** I can use it immediately without selecting manually.

**Acceptance Criteria:**
- [x] "Copy" button next to corrected text output
- [x] Copies corrected text to clipboard on click
- [x] Visual confirmation shown after copying (e.g. button text changes to "Copied!")
- [x] Resets after 2 seconds

**Branch:** `feature/copy-result`

---

### US-15: Responsive mobile UI
**As a** user on a mobile device,
**I want** the app to work well on a small screen,
**so that** I can check Japanese text from my phone.

**Acceptance Criteria:**
- [ ] All core features usable on screens 375px wide and above
- [ ] Text input is touch-friendly
- [ ] Tone selector is accessible on mobile
- [ ] History page scrollable and readable on mobile
- [ ] No horizontal overflow

**Branch:** `feature/responsive-ui`

---

## Epic 5: Infrastructure (Spans all Sprints)

### US-16: Migrate from localStorage to IndexedDB
**As a** returning user upgrading from v1.2,
**I want** my existing settings and history to be automatically migrated,
**so that** I don't lose any data when the app updates.

**Acceptance Criteria:**
- [x] Migration runs silently on first load after update
- [x] Settings migrated from `nihongo_checker_settings` localStorage key
- [x] History migrated from `nihongo_checker_history` localStorage key
- [x] Migration flag `nihongo_migrated_v13` set after completion
- [x] Old localStorage keys removed after migration
- [x] App continues normally even if migration fails (no blocking)

**Branch:** `feature/localstorage-migration`

---

### US-17: IndexedDB schema setup
**As a** developer,
**I want** the IndexedDB database and schema defined correctly,
**so that** all data operations work reliably across the app.

**Acceptance Criteria:**
- [x] `assets/js/db.js` defines Dexie database `nihongo_checker`
- [x] `settings` table with `id` primary key
- [x] `history` table with `++id`, `timestamp`, `tone`, `model` indices
- [x] Database exported as singleton from `db.js`
- [x] Dexie.js version pinned in `package.json`

**Branch:** `feature/indexeddb-schema`

---

### US-18: LiveView ↔ IndexedDB bridge hook
**As a** developer,
**I want** a Phoenix LiveView hook that bridges Elixir events to IndexedDB,
**so that** the server-side LiveView can trigger client-side data operations.

**Acceptance Criteria:**
- [x] `assets/js/hooks/db_hook.js` implements `DbHook`
- [x] Handles events: `db:load_settings`, `db:save_settings`, `db:save_history`, `db:load_history`, `db:delete_history`
- [x] Each handler pushes result back to LiveView: `db:settings_loaded`, `db:settings_saved`, `db:history_saved`, `db:history_loaded`, `db:deleted`
- [x] Hook registered in `app.js` as `DbHook`
- [x] Hook mounted via `phx-hook="DbHook"` in template

**Branch:** `feature/db-hook`

---
