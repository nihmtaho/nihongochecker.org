# Storage — IndexedDB & Dexie.js

## Overview

All persistent user data (settings and history) lives in **IndexedDB** via the **Dexie.js** wrapper. The backend (Elixir/Phoenix) has zero knowledge of this data — it is entirely client-side.

### Why IndexedDB?
- Capacity: unlimited (user's disk size), vs localStorage ~5–10 MB
- API: promise-based async/await, vs localStorage's blocking sync API
- Queries: supports filtering, sorting, and indexing via Dexie.js
- Migration from v1.2: localStorage is deprecated; auto-migrated on first load

### Why Dexie.js?
- Dramatically simpler API than raw IndexedDB
- Automatic schema versioning and migrations
- Small bundle size (~50 KB, gzips to ~18 KB)
- Loadable from CDN or bundled into Phoenix assets

---

## Database Definition

**File:** `assets/js/db.js`

```javascript
import Dexie from 'dexie';

const db = new Dexie('nihongo_checker');

db.version(1).stores({
  settings: 'id',                         // primary key only
  history: '++id, timestamp, tone, model' // auto-increment + indices
});

export default db;
```

### Tables

#### `settings` — Singleton configuration

| Field | Type | Required | Description |
|---|---|---|---|
| `id` | string | ✓ | Always `'default'` — only one settings record |
| `ollama_url` | string | ✓ | Ollama endpoint, e.g. `http://localhost:11434` |
| `model_name` | string | ✓ | Selected model, e.g. `qwen3:8b` |
| `setup_complete` | boolean | ✓ | `true` if connection test passed |
| `last_tested` | string | optional | ISO 8601 timestamp of last successful test |

**Rules:**
- Always use **upsert** (insert or update) — never insert multiple records with different IDs
- When saving settings, first check if `id: 'default'` exists; if yes, update; if no, insert
- Never delete the settings record — users may unintentionally clear all data

**Example (Dexie):**
```javascript
// Save settings
await db.settings.put({
  id: 'default',
  ollama_url: 'http://localhost:11434',
  model_name: 'qwen3:8b',
  setup_complete: true,
  last_tested: new Date().toISOString()
});

// Load settings
const settings = await db.settings.get('default');
```

---

#### `history` — Grammar check records

| Field | Type | Required | Description |
|---|---|---|---|
| `id` | number | ✓ | Auto-increment primary key (not user-supplied) |
| `timestamp` | string | ✓ | ISO 8601 datetime, e.g. `"2026-03-30T14:23:45Z"` |
| `input` | string | ✓ | Original Japanese text (full, not truncated) |
| `corrected` | string | ✓ | Corrected version of the input |
| `corrections` | array | ✓ | Array of `{ original, fixed, reason, type }` objects |
| `tone` | string | ✓ | One of: `'formal'`, `'casual'`, `'keigo'` |
| `model` | string | ✓ | Model used, e.g. `'qwen3:8b'` |
| `no_errors` | boolean | ✓ | `true` if no errors were found (corrections array may be empty) |

**Indices (in `db.version(1).stores`):**
- `++id`: auto-increment, primary key
- `timestamp`: enables date-range filtering and sorting
- `tone`: enables filtering by tone (formal/casual/keigo)
- `model`: enables filtering by model used

**Rules:**
- Always auto-generate `id` via `++id` — never set manually
- Always set `timestamp` to current time when inserting; use ISO 8601 format (`new Date().toISOString()`)
- `input` and `corrected` must be the **full** text, not truncated
- `corrections` array must follow the schema below
- `tone` must be exactly one of: `'formal'`, `'casual'`, `'keigo'` (no other values)
- `model` should match the model name from settings (for filtering consistency)
- No size limits enforced by v1.3; users manage deletion themselves (see history deletion rules below)

**Corrections Array Schema:**

Each element in `corrections[]`:

| Field | Type | Required | Description |
|---|---|---|---|
| `original` | string | ✓ | Original text segment with error |
| `fixed` | string | ✓ | Corrected text segment |
| `reason` | string | ✓ | Explanation of the correction (Vietnamese or Japanese preferred) |
| `type` | string | ✓ | One of: `'grammar'`, `'politeness'`, `'word_choice'`, `'kanji'` |

**Example:**
```javascript
corrections: [
  {
    original: 'これは本です',
    fixed: 'これは本だ',
    reason: 'Sai hoàn thành thì',
    type: 'grammar'
  },
  {
    original: 'ありがとう',
    fixed: 'ありがとうございます',
    reason: 'Cần tôn trọng hơn trong ngữ cảnh chính thức',
    type: 'politeness'
  }
]
```

**Example (Dexie insert):**
```javascript
// Save a history entry
await db.history.add({
  timestamp: new Date().toISOString(),
  input: 'これは本です',
  corrected: 'これは本だ',
  corrections: [...],
  tone: 'formal',
  model: 'qwen3:8b',
  no_errors: false
});

// Query history by tone
const formalHistory = await db.history.where('tone').equals('formal').toArray();

// Query with limit and reverse order (most recent first)
const recent = await db.history.orderBy('timestamp').reverse().limit(20).toArray();

// Delete a single record
await db.history.delete(recordId);

// Clear all history
await db.history.clear();
```

---

## Migration Strategy

**File:** `assets/js/migration.js`

Runs automatically on app load (before any other code). Must:

1. Check localStorage for `nihongo_migrated_v13` flag
2. If flag exists, skip migration (already done)
3. If flag does not exist:
   - Migrate settings from `localStorage.nihongo_checker_settings` (JSON string) to `db.settings` table
   - Migrate history from `localStorage.nihongo_checker_history` (JSON array) to `db.history` table
   - **Drop old IDs** — let Dexie auto-generate new ones
   - Set `localStorage.nihongo_migrated_v13 = 'true'`
   - Remove old localStorage keys (`nihongo_checker_settings`, `nihongo_checker_history`)

**Rules:**
- Wrap migration in try-catch; log errors but do not block app startup
- Do **not** show migration status to user (run silently)
- Old localStorage data becomes inaccessible after migration completes (deletion is optional but recommended to save space)

**Example:**
```javascript
export async function migrateFromLocalStorage() {
  if (localStorage.getItem('nihongo_migrated_v13')) {
    console.log('Migration already complete');
    return;
  }

  try {
    // Migrate settings
    const oldSettings = localStorage.getItem('nihongo_checker_settings');
    if (oldSettings) {
      const parsed = JSON.parse(oldSettings);
      await db.settings.put({
        id: 'default',
        ollama_url: parsed.ollama_url || 'http://localhost:11434',
        model_name: parsed.model_name || '',
        setup_complete: parsed.setup_complete || false
      });
    }

    // Migrate history
    const oldHistory = localStorage.getItem('nihongo_checker_history');
    if (oldHistory) {
      const parsed = JSON.parse(oldHistory);
      // Drop old IDs, keep other fields
      const newRecords = parsed.map(record => ({
        timestamp: record.timestamp || new Date().toISOString(),
        input: record.input,
        corrected: record.corrected,
        corrections: record.corrections || [],
        tone: record.tone || 'formal',
        model: record.model || '',
        no_errors: record.no_errors || false
      }));
      await db.history.bulkAdd(newRecords);
    }

    // Mark migration complete
    localStorage.setItem('nihongo_migrated_v13', 'true');
    localStorage.removeItem('nihongo_checker_settings');
    localStorage.removeItem('nihongo_checker_history');
    console.log('Migration to IndexedDB complete');
  } catch (error) {
    console.error('Migration failed:', error);
    // Do NOT throw — app should continue even if migration fails
  }
}
```

---

## Phoenix LiveView Integration

**File:** `assets/js/hooks/db_hook.js`

A single JavaScript Hook bridges Phoenix LiveView ↔ IndexedDB. All database operations are triggered by LiveView `push` events.

### Hook Events (sent from LiveView to JS)

| Event | Params | Response |
|---|---|---|
| `db:load_settings` | `{}` | Loads settings from DB, pushes back `db:settings_loaded` |
| `db:save_settings` | `{ ollama_url, model_name, setup_complete?, last_tested? }` | Saves to DB, pushes back `db:settings_saved` |
| `db:save_history` | `{ input, corrected, corrections, tone, model, no_errors }` | Adds record to DB, pushes back `db:history_saved` |
| `db:load_history` | `{ tone?, model?, limit? }` | Queries DB (optional filters), pushes back `db:history_loaded` |
| `db:delete_history` | `{ id? }` | Deletes one record (if `id`) or all (if omitted), pushes back `db:deleted` |

### Hook Implementation Pattern

```javascript
// assets/js/hooks/db_hook.js
import db from '../db.js';

export default {
  mounted() {
    this.handleEvent('db:load_settings', async (data) => {
      try {
        const settings = await db.settings.get('default');
        this.pushEvent('db:settings_loaded', { settings });
      } catch (error) {
        console.error('Load settings failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:save_settings', async (data) => {
      try {
        await db.settings.put({
          id: 'default',
          ...data
        });
        this.pushEvent('db:settings_saved', { ok: true });
      } catch (error) {
        console.error('Save settings failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    // ... similar for history
  }
};
```

### LiveView Handler Pattern (`lib/nihongo_check_web/live/checker_live.ex`)

```elixir
def handle_event("db:settings_loaded", %{"settings" => settings}, socket) do
  # Use settings in state
  {:noreply, assign(socket, settings: settings)}
end

def handle_event("check", %{"input" => input, "tone" => tone}, socket) do
  # Call Ollama, get corrections
  case Ollama.check_grammar(input, tone, socket.assigns.settings.model_name) do
    {:ok, corrected, corrections} ->
      # Save to IndexedDB via hook
      push_event(socket, "db:save_history", %{
        input: input,
        corrected: corrected,
        corrections: corrections,
        tone: tone,
        model: socket.assigns.settings.model_name,
        no_errors: Enum.empty?(corrections)
      })
      {:noreply, assign(socket, corrected_text: corrected)}
    {:error, reason} ->
      {:noreply, put_flash(socket, :error, reason)}
  end
end
```

---

## Rules for Data Persistence

### ✅ DO
- Always use Dexie.js for IndexedDB operations — never raw IndexedDB API
- Use async/await syntax in hooks and migration script
- Keep `timestamp` in ISO 8601 format for consistency
- Validate `tone` is one of: `'formal'`, `'casual'`, `'keigo'`
- Validate `type` in corrections is one of: `'grammar'`, `'politeness'`, `'word_choice'`, `'kanji'`
- Warn users before clearing history (destructive operation)
- Run migration silently; log errors but do not block startup

### ❌ DO NOT
- Use localStorage for any new data types — it's deprecated
- Store Ollama response directly without extracting corrections — always normalize to schema
- Set `id` manually in history records — Dexie auto-generates
- Allow multiple settings records — always use `id: 'default'`
- Assume IndexedDB is available in private/incognito mode — show graceful error if not
- Modify the schema version (currently `1`) without planning for future migrations

---

## Testing IndexedDB

### Manual (Browser Console)
```javascript
import db from './assets/js/db.js';

// Check schema
db.tables;

// Inspect settings
db.settings.toArray();

// Inspect history
db.history.toArray();

// Count records
db.history.count();

// Clear all (for testing)
db.delete().then(() => db.open());
```

### Integration Tests
If Elixir tests need to verify LiveView → IndexedDB flow:
- Use headless browser (Playwright, Cypress) to drive the UI
- Inspect IndexedDB state via browser DevTools or Dexie CLI
