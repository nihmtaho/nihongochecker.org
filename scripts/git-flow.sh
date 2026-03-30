#!/usr/bin/env bash
# =============================================================================
# git-flow.sh — Git Workflow Helper
# =============================================================================
# Usage:
#   ./scripts/git-flow.sh <command> [arguments]
#
# Commands:
#   feature  <name>          Start a new feature branch from develop
#   bugfix   <name>          Start a new bugfix branch from develop
#   hotfix   <name>          Start a new hotfix branch from main
#   release  <version>       Start a new release branch from develop
#   finish   <type> <name>   Finish and push a branch, open PR instructions
#   tag      <version> <msg> Tag a release on main
#   sync                     Sync develop and main with remote
#   status                   Show current branch and its base info
#   help                     Show this help message
# =============================================================================

set -euo pipefail

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------
MAIN_BRANCH="main"
DEVELOP_BRANCH="develop"
REMOTE="origin"

# ---------------------------------------------------------------------------
# Colors
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
info()    { echo -e "${BLUE}ℹ ${RESET}${1}"; }
success() { echo -e "${GREEN}✔ ${RESET}${1}"; }
warn()    { echo -e "${YELLOW}⚠ ${RESET}${1}"; }
error()   { echo -e "${RED}✖ ${RESET}${1}" >&2; exit 1; }
step()    { echo -e "\n${BOLD}${CYAN}▶ ${1}${RESET}"; }
divider() { echo -e "${CYAN}──────────────────────────────────────────────────${RESET}"; }

require_git() {
  git rev-parse --is-inside-work-tree > /dev/null 2>&1 \
    || error "Not inside a Git repository."
}

require_clean() {
  if ! git diff --quiet || ! git diff --cached --quiet; then
    error "Working directory is not clean. Please commit or stash your changes first."
  fi
}

branch_exists_local() {
  git show-ref --verify --quiet "refs/heads/$1"
}

branch_exists_remote() {
  git ls-remote --exit-code --heads "$REMOTE" "$1" > /dev/null 2>&1
}

current_branch() {
  git rev-parse --abbrev-ref HEAD
}

validate_name() {
  local name="$1"
  if [[ ! "$name" =~ ^[a-z0-9]([a-z0-9._/-]*[a-z0-9])?$ ]]; then
    error "Invalid branch name '${name}'. Use lowercase letters, numbers, hyphens only."
  fi
}

validate_version() {
  local version="$1"
  if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    error "Invalid version '${version}'. Use SemVer format: MAJOR.MINOR.PATCH (e.g. 1.3.0)"
  fi
}

pull_latest() {
  local branch="$1"
  step "Switching to '${branch}' and pulling latest..."
  git checkout "$branch"
  git pull "$REMOTE" "$branch"
  success "Branch '${branch}' is up to date."
}

start_branch() {
  local type="$1"
  local name="$2"
  local base="$3"
  local full_name="${type}/${name}"

  validate_name "$name"
  require_clean

  if branch_exists_local "$full_name"; then
    error "Branch '${full_name}' already exists locally."
  fi

  pull_latest "$base"

  step "Creating branch '${full_name}' from '${base}'..."
  git checkout -b "$full_name"
  git push --set-upstream "$REMOTE" "$full_name"
  success "Branch '${full_name}' created and pushed to remote."

  divider
  echo -e "${BOLD}Next steps:${RESET}"
  echo -e "  1. Make your changes and commit:"
  echo -e "     ${CYAN}git add . && git commit -m '${type}: <description>'${RESET}"
  echo -e "  2. Push your commits:"
  echo -e "     ${CYAN}git push${RESET}"
  echo -e "  3. Open a Pull Request → ${BOLD}${base}${RESET}"
  divider
}

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

cmd_feature() {
  [[ $# -lt 1 ]] && error "Usage: $0 feature <name>"
  local name="$1"
  step "Starting feature: ${name}"
  start_branch "feature" "$name" "$DEVELOP_BRANCH"
}

cmd_bugfix() {
  [[ $# -lt 1 ]] && error "Usage: $0 bugfix <name>"
  local name="$1"
  step "Starting bugfix: ${name}"
  start_branch "bugfix" "$name" "$DEVELOP_BRANCH"
}

cmd_hotfix() {
  [[ $# -lt 1 ]] && error "Usage: $0 hotfix <name>"
  local name="$1"
  step "Starting hotfix: ${name}"
  start_branch "hotfix" "$name" "$MAIN_BRANCH"

  divider
  warn "Hotfix branches must be merged into BOTH '${MAIN_BRANCH}' and '${DEVELOP_BRANCH}'."
  echo -e "  Open PR 1: ${CYAN}hotfix/${name}${RESET} → ${BOLD}${MAIN_BRANCH}${RESET}"
  echo -e "  Open PR 2: ${CYAN}hotfix/${name}${RESET} → ${BOLD}${DEVELOP_BRANCH}${RESET}"
  echo -e "  After merging into '${MAIN_BRANCH}', tag the release:"
  echo -e "     ${CYAN}$0 tag <version> 'Hotfix: ${name}'${RESET}"
  divider
}

cmd_release() {
  [[ $# -lt 1 ]] && error "Usage: $0 release <version>"
  local version="$1"
  validate_version "$version"
  step "Starting release: ${version}"
  start_branch "release" "$version" "$DEVELOP_BRANCH"

  divider
  warn "Release branches must be merged into BOTH '${MAIN_BRANCH}' and '${DEVELOP_BRANCH}'."
  echo -e "  Open PR 1: ${CYAN}release/${version}${RESET} → ${BOLD}${MAIN_BRANCH}${RESET}"
  echo -e "  Open PR 2: ${CYAN}release/${version}${RESET} → ${BOLD}${DEVELOP_BRANCH}${RESET}"
  echo -e "  After merging into '${MAIN_BRANCH}', tag the release:"
  echo -e "     ${CYAN}$0 tag ${version} 'Release v${version}'${RESET}"
  divider
}

cmd_finish() {
  [[ $# -lt 2 ]] && error "Usage: $0 finish <type> <name>"
  local type="$1"
  local name="$2"
  local full_name="${type}/${name}"

  require_clean

  if ! branch_exists_local "$full_name"; then
    error "Branch '${full_name}' does not exist locally."
  fi

  step "Finishing branch '${full_name}'..."

  git checkout "$full_name"
  git push "$REMOTE" "$full_name"
  success "Branch '${full_name}' pushed to remote."

  divider
  echo -e "${BOLD}Now open your Pull Request(s):${RESET}"

  case "$type" in
    feature|bugfix)
      echo -e "  PR: ${CYAN}${full_name}${RESET} → ${BOLD}${DEVELOP_BRANCH}${RESET}"
      ;;
    hotfix)
      echo -e "  PR 1: ${CYAN}${full_name}${RESET} → ${BOLD}${MAIN_BRANCH}${RESET}"
      echo -e "  PR 2: ${CYAN}${full_name}${RESET} → ${BOLD}${DEVELOP_BRANCH}${RESET}"
      warn "Tag the release after merging into '${MAIN_BRANCH}'."
      ;;
    release)
      echo -e "  PR 1: ${CYAN}${full_name}${RESET} → ${BOLD}${MAIN_BRANCH}${RESET}"
      echo -e "  PR 2: ${CYAN}${full_name}${RESET} → ${BOLD}${DEVELOP_BRANCH}${RESET}"
      warn "Tag the release after merging into '${MAIN_BRANCH}'."
      ;;
    *)
      warn "Unknown branch type '${type}'. Verify the target branch manually."
      ;;
  esac

  echo ""
  echo -e "  After PR is merged, delete the branch:"
  echo -e "     ${CYAN}git branch -d ${full_name}${RESET}"
  echo -e "     ${CYAN}git push ${REMOTE} --delete ${full_name}${RESET}"
  divider
}

cmd_tag() {
  [[ $# -lt 2 ]] && error "Usage: $0 tag <version> \"<message>\""
  local version="$1"
  local message="$2"

  validate_version "$version"
  require_clean

  local tag_name="v${version}"

  if git tag | grep -q "^${tag_name}$"; then
    error "Tag '${tag_name}' already exists."
  fi

  step "Tagging release on '${MAIN_BRANCH}'..."
  pull_latest "$MAIN_BRANCH"

  git tag -a "$tag_name" -m "$message"
  git push "$REMOTE" "$tag_name"

  success "Tag '${tag_name}' created and pushed."
  divider
  echo -e "  Tag : ${CYAN}${tag_name}${RESET}"
  echo -e "  Msg : ${message}"
  divider
}

cmd_sync() {
  require_clean
  step "Syncing '${MAIN_BRANCH}' and '${DEVELOP_BRANCH}' with remote..."
  pull_latest "$MAIN_BRANCH"
  pull_latest "$DEVELOP_BRANCH"
  success "Both branches are up to date."
}

cmd_status() {
  require_git
  local branch
  branch=$(current_branch)

  divider
  echo -e "${BOLD}Current branch:${RESET} ${CYAN}${branch}${RESET}"

  local base=""
  case "$branch" in
    feature/*)  base="$DEVELOP_BRANCH" ;;
    bugfix/*)   base="$DEVELOP_BRANCH" ;;
    hotfix/*)   base="$MAIN_BRANCH" ;;
    release/*)  base="$MAIN_BRANCH and $DEVELOP_BRANCH" ;;
    "$DEVELOP_BRANCH") base="$MAIN_BRANCH" ;;
    "$MAIN_BRANCH")    base="(root)" ;;
    *)          base="unknown" ;;
  esac

  echo -e "${BOLD}Base branch:${RESET}    ${base}"
  echo ""

  echo -e "${BOLD}Recent commits:${RESET}"
  git log --oneline -7

  echo ""
  echo -e "${BOLD}Working tree:${RESET}"
  git status --short
  divider
}

cmd_help() {
  divider
  echo -e "${BOLD}${CYAN}git-flow.sh${RESET} — Git Workflow Helper"
  divider
  echo ""
  echo -e "${BOLD}Usage:${RESET}  ./scripts/git-flow.sh <command> [arguments]"
  echo ""
  echo -e "${BOLD}Commands:${RESET}"
  echo ""
  printf "  ${CYAN}%-30s${RESET} %s\n" "feature  <name>"        "Start a feature branch from '${DEVELOP_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "bugfix   <name>"        "Start a bugfix branch from '${DEVELOP_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "hotfix   <name>"        "Start a hotfix branch from '${MAIN_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "release  <version>"     "Start a release branch from '${DEVELOP_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "finish   <type> <name>" "Push branch and show PR instructions"
  printf "  ${CYAN}%-30s${RESET} %s\n" "tag      <version> <m>" "Create and push an annotated tag on '${MAIN_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "sync"                   "Pull latest '${MAIN_BRANCH}' and '${DEVELOP_BRANCH}'"
  printf "  ${CYAN}%-30s${RESET} %s\n" "status"                 "Show current branch info and recent commits"
  printf "  ${CYAN}%-30s${RESET} %s\n" "help"                   "Show this help message"
  echo ""
  echo -e "${BOLD}Branch Naming:${RESET}"
  printf "  ${GREEN}%-34s${RESET} %s\n" "feature/<name>"              "e.g. feature/user-authentication"
  printf "  ${GREEN}%-34s${RESET} %s\n" "feature/<ticket>-<name>"     "e.g. feature/NC-42-grammar-checker"
  printf "  ${GREEN}%-34s${RESET} %s\n" "bugfix/<name>"               "e.g. bugfix/fix-login-redirect"
  printf "  ${GREEN}%-34s${RESET} %s\n" "hotfix/<name>"               "e.g. hotfix/fix-crash-on-submit"
  printf "  ${GREEN}%-34s${RESET} %s\n" "release/<version>"           "e.g. release/1.3.0"
  echo ""
  echo -e "${BOLD}Examples:${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh feature NC-42-grammar-checker${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh bugfix  fix-null-kanji-result${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh hotfix  fix-api-timeout${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh release 1.3.0${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh finish  feature NC-42-grammar-checker${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh tag     1.3.0 'Release v1.3.0'${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh sync${RESET}"
  echo -e "  ${CYAN}./scripts/git-flow.sh status${RESET}"
  echo ""
  divider
}

# ---------------------------------------------------------------------------
# Entry Point
# ---------------------------------------------------------------------------
main() {
  require_git

  local command="${1:-help}"
  shift || true

  case "$command" in
    feature)  cmd_feature  "$@" ;;
    bugfix)   cmd_bugfix   "$@" ;;
    hotfix)   cmd_hotfix   "$@" ;;
    release)  cmd_release  "$@" ;;
    finish)   cmd_finish   "$@" ;;
    tag)      cmd_tag      "$@" ;;
    sync)     cmd_sync ;;
    status)   cmd_status ;;
    help|--help|-h) cmd_help ;;
    *)
      error "Unknown command '${command}'. Run '$0 help' for usage."
      ;;
  esac
}

main "$@"