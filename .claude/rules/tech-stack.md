# Tech Stack

## Confirmed Stack (v1.3)

| Layer | Technology | Notes |
|---|---|---|
| **Framework** | Elixir + Phoenix LiveView | Server-side LiveView components, client-side JS hooks |
| **Language** | Elixir (backend) + JavaScript (client) | TypeScript not currently used |
| **Styling** | Tailwind CSS | Utility-first CSS framework |
| **Client Storage** | IndexedDB via Dexie.js | Replaces localStorage (v1.2); persistent, async, queryable |
| **AI** | Ollama (localhost) | User-installed and configured; NOT managed by the app |
| **Hosting** | Fly.io free tier | Single dyno; environment variables for Ollama proxy settings |
| **Database** | None (client-only) | All user data lives in IndexedDB on the client |

---

## Directory Structure

```
nihongochecker.org/
├── lib/
│   ├── nihongo_check/          # Core business logic
│   └── nihongo_check_web/       # Phoenix web layer
│       ├── live/                # LiveView components (*.ex and *.heex)
│       ├── controllers/         # HTTP controllers (if any)
│       └── templates/           # Other HTML templates
├── assets/
│   ├── js/
│   │   ├── app.js              # Main JS entry, hook registration
│   │   ├── db.js               # Dexie.js database definition
│   │   ├── migration.js         # localStorage → IndexedDB migration
│   │   └── hooks/              # Phoenix LiveView JS hooks
│   │       └── db_hook.js       # DbHook for IndexedDB operations
│   ├── css/
│   │   └── app.css             # Tailwind directives and overrides
│   └── vendor/                 # Third-party assets (if any)
├── priv/
│   ├── static/                 # Built assets (compiled from assets/)
│   └── repo/                   # Database migrations (if applicable)
├── .claude/
│   ├── rules/                  # Rules and conventions
│   ├── commands/               # Custom slash commands (if any)
│   └── skills/                 # Reusable skill definitions
├── .github/
│   ├── workflows/              # GitHub Actions (branch policy, CI)
│   └── PULL_REQUEST_TEMPLATE.md
├── .docs/                      # Product docs and PRD
├── scripts/
│   └── git-flow.sh             # Git workflow helper
├── config/                     # Elixir configuration
├── test/                       # Elixir tests
├── CLAUDE.md                   # This project's Claude instructions
└── ...
```

---

## Key Conventions

### Elixir/Phoenix
- All LiveView components: `lib/nihongo_check_web/live/`, file pattern `*_live.ex` with paired `.heex` template
- All business logic: `lib/nihongo_check/`, organized by domain (e.g. `lib/nihongo_check/ollama.ex`)
- Configuration: `config/*.exs` for environment-specific settings (dev, test, prod)
- Tests: `test/` mirrored to `lib/` structure

### JavaScript/Client
- All DB-related code: `assets/js/db.js` (Dexie.js schema) and `assets/js/migration.js` (migration logic)
- All hooks: `assets/js/hooks/` — file pattern `*_hook.js`, exported as `hook_name: HookClass` in `app.js`
- TypeScript is not currently used — write plain JavaScript
- Dexie.js version: pinned in `assets/package.json` (do not upgrade without testing)

### Tailwind CSS
- Configuration: `tailwind.config.js` (check for existence; if missing, Tailwind runs with defaults)
- Styles: `assets/css/app.css` — import directives, no inline styles
- Classes: always use Tailwind utility classes; custom CSS only for components that cannot be built from utilities

---

## Important Rules

### ❌ DO NOT
- Suggest localStorage for any new features — it's deprecated (v1.2) and replaced by IndexedDB
- Suggest adding a backend database (PostgreSQL, etc.) for user data — all data is client-only in v1.x
- Add SQLite WASM or other local database solutions — out of scope; IndexedDB is sufficient
- Add TypeScript without explicit user request — project uses plain JavaScript
- Assume Ollama is always available or online — users may be offline or have misconfigured Ollama

### ✅ DO
- Check `tech-stack.md` before suggesting dependencies or architecture
- Use IndexedDB + Dexie.js for client-side data persistence
- Use Phoenix LiveView hooks to communicate between Elixir and the browser
- Keep AI integration through Ollama, respecting the localhost-only constraint
- Use Tailwind CSS utilities; extend `tailwind.config.js` only if a utility class doesn't exist

---

## Dependency Management

### JavaScript (`assets/package.json`)
- `dexie`: IndexedDB wrapper, pinned version
- Other libraries: only add with explicit user request

### Elixir (`mix.exs`)
- Core dependencies: `phoenix`, `phoenix_ecto`, `ecto_sql`, `telemetry`
- HTTP client: typically `httpoison` or `finch` (check existing code)
- Only modify with explicit user request

---

## Development Workflow

### Local Setup
```bash
# Elixir dependencies
mix deps.get

# JavaScript dependencies
cd assets && npm install

# Start dev server
mix phx.server
```

Phoenix runs on `localhost:4000` by default; Ollama should be running on `localhost:11434` (configurable by user).

### Testing
```bash
# Elixir tests
mix test

# JavaScript tests (if configured)
cd assets && npm test
```

---

## Deployment (Fly.io)

Environment variables (`fly.toml` or via `fly secrets`):
- `PHX_HOST`: Production domain (e.g. `nihongo-checker.fly.dev`)
- `SECRET_KEY_BASE`: Generated during init
- Ollama is NOT deployed — it's user-local; the Fly app only proxies requests if the user configures it

No database migrations needed (client-only data).
