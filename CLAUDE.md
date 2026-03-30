# Nihongo Checker — CLAUDE.md

This file provides project context and guidance for Claude (AI assistant) when working in this codebase.

---

## Project Overview

**Nihongo Checker** is a web application that helps users check and improve their Japanese language writing. Built with Elixir/Phoenix LiveView, it provides grammar checking, polite language suggestions, and detailed error explanations. The app is fully client-side — all user data (settings and check history) is stored in browser IndexedDB, and all grammar checking is powered by Ollama running on the user's local machine.

---

## Tech Stack (Confirmed — v1.3)

| Layer | Technology | Notes |
|---|---|---|
| **Backend** | Elixir + Phoenix LiveView | Server-side components + LiveView JS hooks |
| **Frontend** | JavaScript + Tailwind CSS | Plain JS (not TypeScript); Tailwind utilities |
| **Client Storage** | IndexedDB (Dexie.js) | Replaces localStorage (v1.2); async, queryable, unlimited capacity |
| **AI** | Ollama (localhost) | User-installed; runs on user's machine, not our server |
| **Hosting** | Fly.io free tier | Single dyno; stateless Phoenix app |
| **Database** | None (client-only) | All user data lives in browser IndexedDB |

---

## Repository Structure

```
nihongochecker.org/
├── lib/
│   ├── nihongo_check/              # Core business logic (Elixir)
│   │   └── ollama.ex               # Ollama AI integration
│   └── nihongo_check_web/          # Phoenix web layer
│       ├── live/                   # LiveView components (*.ex + *.heex)
│       │   └── checker_live.ex      # Main grammar checker component
│       ├── controllers/            # HTTP controllers (if any)
│       └── templates/              # Other HTML templates
├── assets/
│   ├── js/
│   │   ├── app.js                  # Main entry, hook registration
│   │   ├── db.js                   # Dexie.js database schema
│   │   ├── migration.js            # localStorage → IndexedDB migration
│   │   └── hooks/
│   │       └── db_hook.js          # LiveView ↔ IndexedDB bridge
│   ├── css/
│   │   └── app.css                 # Tailwind directives + overrides
│   └── vendor/                     # Third-party assets
├── priv/
│   ├── static/                     # Built assets (compiled from assets/)
│   └── repo/                       # Database migrations (if applicable)
├── config/                         # Elixir configuration (dev, test, prod)
├── test/                           # Elixir tests (mirrored to lib/)
├── .claude/
│   ├── rules/                      # Rules and conventions (Claude must follow)
│   ├── commands/                   # Custom slash commands (if any)
│   └── skills/                     # Reusable skill definitions
├── .github/
│   ├── workflows/                  # GitHub Actions (branch policy, CI)
│   └── PULL_REQUEST_TEMPLATE.md
├── .planning/                      # User stories and implementation plan
│   ├── user-stories.md             # All user stories with acceptance criteria
│   ├── implementation-plan.md      # Sprint breakdown, tasks, file map
│   └── README.md                   # Planning index
├── .docs/                          # Product requirements and PRD
├── scripts/
│   └── git-flow.sh                 # Git workflow helper CLI
├── CLAUDE.md                       # This file
├── mix.exs                         # Elixir dependencies
├── tailwind.config.js              # Tailwind CSS config
├── package.json                    # JavaScript dependencies (assets/)
└── ...
```

---

## Rules Claude Must Follow

All rules are defined in `.claude/rules/`. Claude must read and apply them at all times.

| Rule File | Description |
|---|---|
| `.claude/rules/git-workflow.md` | Git branching strategy, commit conventions, PR rules, SemVer tagging |
| `.claude/rules/tech-stack.md` | Confirmed tech stack, directory structure, file conventions, dependencies |
| `.claude/rules/storage.md` | IndexedDB/Dexie.js schema, migration strategy, LiveView integration |
| `.claude/rules/ai-integration.md` | Ollama AI integration, prompt format, error handling, tone management |

---

## Git Workflow Summary

Full details are in `.claude/rules/git-workflow.md`. Quick reference:

| Branch | Base | Purpose |
|---|---|---|
| `main` | — | Production-ready, always stable |
| `develop` | `main` | Active development integration |
| `feature/**` | `develop` | New features |
| `bugfix/**` | `develop` | Non-critical bug fixes |
| `hotfix/**` | `main` | Critical production patches |
| `release/**` | `develop` | Release prep and version bumps |

**Commit format:** `type(scope): short summary` (Conventional Commits)

**PR rules:** 1 approval minimum, CI must pass, no direct push to `main` or `develop`.

**Helper script:**
```
./scripts/git-flow.sh help
```

---

## Developer Workflow for Claude

When Claude is asked to implement a feature, fix a bug, or make any code change, it should:

1. **Identify the correct branch type** based on the task (feature, bugfix, hotfix).
2. **Suggest the correct branch name** following the naming convention.
3. **Write commit messages** in Conventional Commits format.
4. **Flag any changes** that should target `main` (hotfixes) vs `develop` (everything else).
5. **Never push directly** to `main` or `develop` — always suggest a PR.
6. **Reference issue numbers** in commit footers when a ticket/issue is known.

---

## Important Conventions

### Git & Commits
- All branch names: **lowercase, hyphen-separated** (e.g. `feature/grammar-checker`, `bugfix/null-check`)
- All commit summaries: **imperative mood**, max **72 characters** (e.g. "add tone selector", not "added" or "adds")
- SemVer tagging on `main` after every release or hotfix merge (e.g. `v1.3.0`)
- Hotfixes must always be back-merged into `develop` as well

### Elixir/Phoenix Code
- LiveView components: `.ex` file + `.heex` template
- File naming: `snake_case` for Elixir modules and files
- Business logic: `lib/nihongo_check/` (no web-specific code)
- Web layer: `lib/nihongo_check_web/` (LiveView, controllers, templates)

### JavaScript/Client Code
- Plain JavaScript — no TypeScript (unless explicitly requested)
- DB code: always use **Dexie.js**, never raw IndexedDB
- LiveView hooks: `assets/js/hooks/*_hook.js`
- Use async/await for all Promise-based code (Dexie.js operations, API calls)

### Styling
- Use **Tailwind CSS utilities** for all styling
- Extend `tailwind.config.js` only if a utility class doesn't exist
- No inline `<style>` tags or separate CSS files (use Tailwind in HTML/templates)

---

## Key Design Principles

1. **Client-First**: All user data (settings, history) is stored in browser IndexedDB. The server is stateless.
2. **Localhost AI**: Ollama runs on the user's machine. The app never assumes internet or cloud AI availability.
3. **Privacy-Focused**: No user data leaves their device except to their own Ollama instance.
4. **Lightweight**: IndexedDB (Dexie.js) is the sweet spot — more powerful than localStorage, simpler than SQLite WASM.
5. **Local-First Deployment**: Fly.io free tier is sufficient for the stateless Phoenix proxy.

---

## Getting Started

### Prerequisites
- Elixir 1.14+ and Erlang OTP 25+
- Node.js 18+ and npm
- Ollama (user-installed locally)

### Setup
```bash
# Clone the repo
git clone <repo-url>
cd nihongochecker.org

# Install dependencies
mix deps.get
cd assets && npm install && cd ..

# Make the workflow helper executable
chmod +x scripts/git-flow.sh

# Sync latest branches
./scripts/git-flow.sh sync

# Start the dev server
mix phx.server
```

Phoenix runs on `localhost:4000`. Ensure Ollama is running on `localhost:11434` before testing the grammar check feature.

### Starting New Work
```bash
# Start a new feature
./scripts/git-flow.sh feature <your-feature-name>

# Or manually
git checkout develop && git pull
git checkout -b feature/your-feature-name
```

---

## Rule Files Reference

**Before starting work, always read the relevant rule files:**

| When | Read |
|---|---|
| Adding features or bugs | `.claude/rules/tech-stack.md` |
| Working with settings or history | `.claude/rules/storage.md` |
| Modifying grammar check logic | `.claude/rules/ai-integration.md` |
| Creating branches or commits | `.claude/rules/git-workflow.md` |

---

## Planning & Task Status

All user stories and implementation tasks are tracked in `.planning/`:

| File | Description |
|---|---|
| `.planning/user-stories.md` | All user stories with acceptance criteria |
| `.planning/implementation-plan.md` | Sprint breakdown, tasks, file map |

### Rule: Always Update Task Status

**Claude must update the status of any task it completes in `.planning/` files.**

Status markers:
- `[ ]` — not started
- `[~]` — in progress
- `[x]` — done

**When to update:**
- When starting a task: change `[ ]` → `[~]` in `implementation-plan.md`
- When finishing a task: change `[~]` → `[x]` in `implementation-plan.md`
- When a user story is fully implemented: change `[ ]` → `[x]` on each acceptance criterion in `user-stories.md`

**This is mandatory.** Do not complete a task without updating its status in the planning files. If multiple tasks are completed in one session, update all of them before finishing.

---

## Contact / Ownership

> Team/maintainer information to be filled in.