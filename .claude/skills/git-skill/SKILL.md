---
name: git-skill
description: Git operations helper — branch management, commits, PRs, and workflows
category: development
triggers:
  - "user mentions: create branch, new branch, start feature, start bugfix"
  - "user mentions: commit, push, git commit, git push"
  - "user mentions: pull request, open PR, create PR, merge"
  - "user mentions: checkout, switch branch, git checkout"
  - "user mentions: rebase, merge, git log, git status"
  - "user wants to follow the git-workflow rules"
related_rules:
  - ".claude/rules/git-workflow.md"
---

# Git-Skill

A helper skill for managing Git operations in this project following the GitFlow workflow defined in `.claude/rules/git-workflow.md`.

## When to Use

Use this skill when you need to:
- Create feature, bugfix, hotfix, or release branches
- Write commits in Conventional Commits format
- Push and create pull requests
- Check git status or history
- Switch branches or manage worktrees
- Tag releases with SemVer

## Key Principles

1. **Follow GitFlow** — always use the correct branch type (feature, bugfix, hotfix, release)
2. **Conventional Commits** — commit messages must follow `type(scope): summary` format
3. **PR-based workflow** — never push directly to `main` or `develop`
4. **SemVer tagging** — tag releases with `v*.*.*` format
5. **Helper script** — use `./scripts/git-flow.sh` for branch creation and management

## Quick Reference

| Task | Branch Type | Base Branch | Merge Back To |
|---|---|---|---|
| New feature | `feature/**` | `develop` | `develop` (via PR) |
| Bug fix | `bugfix/**` | `develop` | `develop` (via PR) |
| Hot fix | `hotfix/**` | `main` | `main` + `develop` (2 PRs) |
| Release prep | `release/**` | `develop` | `main` + `develop` (2 PRs) |

## Usage Examples

```bash
# Start a new feature (recommended)
./scripts/git-flow.sh feature my-feature-name

# Or manually
git checkout develop && git pull origin develop
git checkout -b feature/my-feature-name

# Commit with Conventional Commits
git commit -m "feat(grammar): add passive voice detection"

# Push and open PR (to develop for features/bugfixes)
git push -u origin feature/my-feature-name
gh pr create --base develop

# Hotfix example
./scripts/git-flow.sh hotfix fix-crash-on-submit
git push -u origin hotfix/fix-crash-on-submit
# Create TWO PRs: one to main, one to develop

# Tag a release (after merging to main)
git tag -a v1.3.0 -m "Release v1.3.0"
git push origin v1.3.0
```

## Commit Types

| Type | Example | When |
|---|---|---|
| `feat` | `feat(grammar): add passive voice` | New feature |
| `fix` | `fix(kanji): handle null result` | Bug fix |
| `docs` | `docs(readme): update setup` | Documentation |
| `style` | `style: format code` | No logic change |
| `refactor` | `refactor(ollama): simplify prompt` | Restructure code |
| `test` | `test(storage): add migration tests` | Tests |
| `chore` | `chore(deps): upgrade phoenix` | Tooling/deps |
| `perf` | `perf(db): optimize query` | Performance |
| `ci` | `ci(github): update branch policy` | CI/CD |

## Hard Rules — Never Violate

- ❌ **NEVER set commit author or co-author to an AI model** — all commits must be authored by a real human. Do not add `Co-Authored-By: Claude` or any AI model name to commits.
- ❌ **NEVER delete `main`, `develop`, or any `release/**` branch** — these are protected branches. Deleting them is irreversible and will destroy project history.

## Rules Checklist

Before committing or pushing:
- ✅ Branch name is lowercase, hyphen-separated (e.g., `feature/grammar-checker`)
- ✅ Commit summary is imperative mood, under 72 characters
- ✅ Commit type is one of the standard types above
- ✅ Scope describes the component or area affected
- ✅ Not pushing directly to `main` or `develop`
- ✅ PR title mirrors commit convention
- ✅ PR includes description, test plan, related issues
- ✅ Hotfixes create 2 PRs (main + develop), then tag release
- ✅ Commit author is a real human — no AI model names in author or co-author fields
- ✅ Protected branches (`main`, `develop`, `release/**`) are never deleted

## Helper Script

```bash
./scripts/git-flow.sh help          # Show all commands
./scripts/git-flow.sh feature name  # Start feature branch
./scripts/git-flow.sh bugfix name   # Start bugfix branch
./scripts/git-flow.sh hotfix name   # Start hotfix branch
./scripts/git-flow.sh release X.Y.Z # Start release branch
./scripts/git-flow.sh sync          # Sync all branches from remote
./scripts/git-flow.sh status        # Show current branch and status
```

---

See `.claude/rules/git-workflow.md` for complete details and advanced scenarios.
