# Git Workflow

## Remote Repository

```
https://github.com/nihmtaho/nihongochecker.org.git
```

Set up the remote:
```bash
git remote add origin https://github.com/nihmtaho/nihongochecker.org.git
```

## Branch Strategy

This project follows a structured Git branching model based on GitFlow.

---

## Branches Overview

| Branch | Base Branch | Purpose |
|---|---|---|
| `main` | — | Production-ready code. Always stable. |
| `develop` | `main` | Integration branch for features. Latest development state. |
| `feature/**` | `develop` | New features or enhancements. |
| `bugfix/**` | `develop` | Non-critical bug fixes targeted at the next release. |
| `hotfix/**` | `main` | Critical production fixes. Must be merged into both `main` and `develop`. |
| `release/**` | `develop` | Release preparation, version bumps, and final QA. |

---

## Branch Naming Conventions

```
feature/<short-description>         e.g. feature/user-authentication
feature/<ticket-id>-<description>   e.g. feature/NC-42-grammar-checker

bugfix/<short-description>          e.g. bugfix/fix-login-redirect
bugfix/<ticket-id>-<description>    e.g. bugfix/NC-88-null-kanji-result

hotfix/<short-description>          e.g. hotfix/fix-crash-on-submit
hotfix/<version>-<description>      e.g. hotfix/1.2.1-fix-api-timeout

release/<version>                   e.g. release/1.3.0
```

Rules:
- Use **lowercase** letters only.
- Use **hyphens** (`-`) to separate words, never underscores or spaces.
- Be **concise but descriptive** — the branch name should communicate the intent.
- Prefix with a ticket/issue ID when applicable.

---

## Workflow Details

### Feature Development

1. Always branch off from `develop`:
   ```
   git checkout develop
   git pull origin develop
   git checkout -b feature/<name>
   ```
2. Push the branch and open a **Pull Request (PR) → `develop`**.
3. Require at least **1 code review approval** before merging.
4. Merge strategy: **Squash and Merge** (keeps `develop` history clean).
5. Delete the branch after merging.

---

### Bugfix

1. Branch off from `develop`:
   ```
   git checkout develop
   git pull origin develop
   git checkout -b bugfix/<name>
   ```
2. Open a **PR → `develop`**.
3. Merge strategy: **Squash and Merge**.
4. Delete the branch after merging.

---

### Hotfix (Critical Production Fix)

1. Branch off from `main`:
   ```
   git checkout main
   git pull origin main
   git checkout -b hotfix/<name>
   ```
2. Apply the fix, then open **two PRs**:
   - PR 1: `hotfix/<name>` → `main`
   - PR 2: `hotfix/<name>` → `develop`
3. Merge strategy: **Merge Commit** (preserves traceability on `main`).
4. Tag the new release on `main` after merging:
   ```
   git tag -a v<version> -m "Hotfix: <description>"
   git push origin v<version>
   ```
5. Delete the branch after both merges are complete.

---

### Release

1. Branch off from `develop`:
   ```
   git checkout develop
   git pull origin develop
   git checkout -b release/<version>
   ```
2. Perform version bumps, changelog updates, and final QA on this branch.
3. Open **two PRs**:
   - PR 1: `release/<version>` → `main`
   - PR 2: `release/<version>` → `develop`
4. After merging into `main`, tag the release:
   ```
   git tag -a v<version> -m "Release v<version>"
   git push origin v<version>
   ```
5. Delete the branch after both merges are complete.

---

## Commit Author Rules

- ❌ **NEVER set the commit author to an AI model** (e.g., Claude, GPT, Gemini, or any AI assistant name).
- ❌ **NEVER add `Co-Authored-By:` trailers with AI model names** in commit footers.
- ✅ **All commits must be authored by a real human** using their real name and email.
- If an AI assistant helped write code, that is acceptable — but the human doing the commit is the author, not the AI.

---

## Commit Message Convention

Follow the **Conventional Commits** specification:

```
<type>(<scope>): <short summary>

[optional body]

[optional footer / breaking changes / issue refs]
```

### Types

| Type | When to Use |
|---|---|
| `feat` | A new feature |
| `fix` | A bug fix |
| `docs` | Documentation changes only |
| `style` | Formatting, missing semicolons, etc. (no logic change) |
| `refactor` | Code restructuring without feature or bug changes |
| `test` | Adding or updating tests |
| `chore` | Build process, dependency updates, tooling |
| `perf` | Performance improvements |
| `ci` | CI/CD configuration changes |
| `revert` | Reverting a previous commit |

### Examples

```
feat(grammar): add passive voice detection

fix(kanji): handle null result when input is empty

docs(readme): update setup instructions for macOS

chore(deps): upgrade next.js to 14.2.0

hotfix(api): fix timeout on large text submission

Closes #42
```

Rules:
- Use the **imperative mood** in the summary ("add" not "added", "fix" not "fixed").
- Keep the summary line **under 72 characters**.
- Reference issue/ticket numbers in the footer when applicable.

---

## Pull Request Rules

- **Title**: Mirror the commit convention — `type(scope): description`.
- **Description**: Must include:
  - What was changed and why.
  - How to test the change.
  - Screenshots or recordings (for UI changes).
  - Related issue/ticket links.
- **Draft PRs**: Use for work-in-progress. Mark ready only when all checks pass.
- **Review**: At least **1 approval** required before merging.
- **CI must pass** before merging.
- **No force-push** on shared branches (`main`, `develop`, `release/**`).

---

## Protected Branches

| Branch | Rules |
|---|---|
| `main` | No direct push. Requires PR + approval + passing CI. **Never delete.** |
| `develop` | No direct push. Requires PR + approval + passing CI. **Never delete.** |
| `release/**` | No direct push to finalized releases. **Never delete.** |

### Branch Deletion Rules

- ❌ **NEVER delete `main`** — this is the production branch; deleting it destroys the entire release history.
- ❌ **NEVER delete `develop`** — this is the integration branch; deleting it destroys all in-progress work.
- ❌ **NEVER delete `release/**` branches** — these are tagged release snapshots; they exist for traceability.
- ✅ **Only delete** `feature/**`, `bugfix/**`, and `hotfix/**` branches — and only after they have been fully merged.

---

## Versioning

This project uses **Semantic Versioning (SemVer)**:

```
MAJOR.MINOR.PATCH

e.g. 1.3.0
```

| Increment | When |
|---|---|
| `MAJOR` | Breaking changes or significant redesign |
| `MINOR` | New backward-compatible features |
| `PATCH` | Backward-compatible bug fixes or hotfixes |

---

## Quick Reference

```
# Start a new feature
git checkout develop && git pull origin develop
git checkout -b feature/<name>

# Start a bugfix
git checkout develop && git pull origin develop
git checkout -b bugfix/<name>

# Start a hotfix from production
git checkout main && git pull origin main
git checkout -b hotfix/<name>

# Start a release
git checkout develop && git pull origin develop
git checkout -b release/<version>

# Tag a release on main
git tag -a v<version> -m "Release v<version>"
git push origin v<version>
```
```

Here's a summary of what was written into `.claude/rules/git-workflow.md`:

---

## What's Included

### 🌿 Branch Strategy
| Branch | Base | Purpose |
|---|---|---|
| `main` | — | Stable production code |
| `develop` | `main` | Integration branch |
| `feature/**` | `develop` | New features |
| `bugfix/**` | `develop` | Non-critical fixes |
| `hotfix/**` | `main` | Critical production patches |
| `release/**` | `develop` | Release prep & version bumps |

### 📐 Key Rules Defined

1. **Naming conventions** — lowercase, hyphen-separated, ticket-prefixed when applicable (e.g. `feature/NC-42-grammar-checker`).

2. **Feature / Bugfix flow** — branch from `develop` → PR back to `develop` → Squash and Merge → delete branch.

3. **Hotfix flow** — branch from `main` → two PRs (one to `main`, one to `develop`) → tag the release on `main`.

4. **Release flow** — branch from `develop` → two PRs (one to `main`, one to `develop`) → tag on `main`.

5. **Commit messages** — follows **Conventional Commits** (`feat`, `fix`, `docs`, `chore`, `hotfix`, etc.) with imperative mood and 72-char summary limit.

6. **PR rules** — require description, testing notes, screenshots (UI), 1 approval minimum, CI must pass, no force-push on protected branches.

7. **Protected branches** — `main` and `develop` require PR + approval + CI.

8. **SemVer tagging** — `MAJOR.MINOR.PATCH` with clear rules on when to increment each.

9. **Quick reference** — copy-paste commands at the bottom for all common workflows.