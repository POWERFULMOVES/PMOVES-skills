#!/usr/bin/env bash
# pmoves-submodule-fleet — single-screen submodule audit.
# Always exits 0 (informational).
#
# Updated 2026-08-05: non-recursive, uses .gitmodules tracked branch,
# skips sync=false forks, NO per-submodule fetch (that hangs on nested
# repos with 60+ submodules). The fork-sync.yml workflow handles upstream
# drift; this script is a fast local gitlink-vs-tracked-branch comparison.
set -u

# Resolve the PMOVES.AI checkout to inspect, independent of where this skill
# is installed: $PMOVES_ROOT, then $CLAUDE_PROJECT_DIR, then the nearest
# parent of the working directory holding the marker, then the old
# install-relative path (project-local .claude/skills installs).
_pmoves_root() {
  local marker="$1" d
  for d in "${PMOVES_ROOT:-}" "${CLAUDE_PROJECT_DIR:-}"; do
    if [[ -n "${d}" && -e "${d}/${marker}" ]]; then (cd "${d}" && pwd); return; fi
  done
  d="${PWD}"
  while :; do
    if [[ -e "${d}/${marker}" ]]; then printf '%s\n' "${d}"; return; fi
    [[ "${d}" == "/" ]] && break
    d="$(dirname "${d}")"
  done
  d="$(cd "$(dirname "$0")/../../../.." && pwd)"
  if [[ -e "${d}/${marker}" ]]; then printf '%s\n' "${d}"; return; fi
  printf '%s\n' "${PWD}"
}
REPO_ROOT="$(_pmoves_root pmoves/Makefile)"
cd "${REPO_ROOT}" || exit 0

if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
  echo "ERROR: not a git repo at ${REPO_ROOT}" >&2
  exit 0
fi

# Build the sync=false set from fork_registry.json (if Python available)
SYNC_FALSE=""
if command -v python3 >/dev/null 2>&1; then
  PY=python3
elif command -v python >/dev/null 2>&1; then
  PY=python
else
  PY=""
fi

if [[ -n "$PY" && -f "${REPO_ROOT}/pmoves/config/fork_registry.json" ]]; then
  SYNC_FALSE="$($PY -c "
import json, sys
try:
    data = json.load(open(sys.argv[1], encoding='utf-8'))
    forks = data.get('forks', {})
    print(' '.join(name for name, info in forks.items() if not info.get('sync', True)))
except Exception:
    pass
" "${REPO_ROOT}/pmoves/config/fork_registry.json" 2>/dev/null)"
fi

# Top-level submodule status ONLY (NOT --recursive — that hangs)
status_out="$(git submodule status 2>/dev/null || true)"

if [[ -z "${status_out}" ]]; then
  echo "(no submodules registered)"
  exit 0
fi

printf "%-45s | %-12s | %-6s | %-9s | %-6s | %-25s\n" "path" "HEAD" "pin" "behind" "dirty" "tracked-branch"
printf -- "---------------------------------------------+--------------+--------+-----------+--------+-------------------------\n"

while IFS= read -r line; do
  [[ -z "${line}" ]] && continue
  prefix="${line:0:1}"
  rest="${line:1}"
  # Gitlink drift: `+` means the checkout is not the commit the parent pins.
  # Shown on its own, since a checkout that is up to date can hide a stale pin.
  case "${prefix}" in
    "+") pin="moved" ;;
    "U") pin="confl" ;;
    "-") pin="-" ;;
    *)   pin="ok" ;;
  esac
  sha="$(echo "${rest}" | awk '{print $1}')"
  sm_path="$(echo "${rest}" | awk '{print $2}')"

  if [[ -z "${sm_path}" || ! -d "${REPO_ROOT}/${sm_path}" ]]; then
    continue
  fi

  # Skip sync=false forks
  if [[ -n "$SYNC_FALSE" ]]; then
    sm_name="$(basename "$sm_path")"
    if [[ " $SYNC_FALSE " == *" ${sm_name} "* || " $SYNC_FALSE " == *" ${sm_path} "* ]]; then
      printf "%-45.45s | %-12s | %-6s | %-9s | %-6s | %-25s\n" "${sm_path}" "${sha:0:7}" "${pin}" "skip" "-" "sync=false"
      continue
    fi
  fi

  # Get tracked branch from .gitmodules
  # The key is submodule.<name>.branch, and a name can differ from its path:
  # find the section whose .path is this checkout path first.
  sm_cfg_name="$(git config --file "${REPO_ROOT}/.gitmodules" --get-regexp '^submodule\..*\.path$' 2>/dev/null \
    | awk -v p="${sm_path}" '$2 == p { n = $1; sub(/^submodule\./, "", n); sub(/\.path$/, "", n); print n; exit }')"
  tracked_branch="$(git config --file "${REPO_ROOT}/.gitmodules" "submodule.${sm_cfg_name:-$sm_path}.branch" 2>/dev/null || echo "main")"

  short_sha="${sha:0:7}"
  if [[ "${prefix}" == "-" ]]; then
    # No checkout: git -C on the empty directory would report the PARENT
    # repo's refs and changes, so there is nothing to measure here.
    printf "%-45.45s | %-12s | %-6s | %-9s | %-6s | %-25s\n" "${sm_path}" "uninit" "${pin}" "-" "-" "${tracked_branch}"
    continue
  fi

  # Compute commits behind using the TRACKED branch (NOT origin/main blindly)
  # No fetch — uses whatever refs are already local. For fresh upstream data,
  # run: gh workflow run fork-sync.yml --ref main -f dry_run=true -f max_forks=40
  # Only the configured tracked ref: comparing against another branch would
  # report a count under the wrong label. Unavailable stays "?".
  behind="?"
  ref="origin/${tracked_branch}"
  if git -C "${REPO_ROOT}/${sm_path}" rev-parse --verify "${ref}" >/dev/null 2>&1; then
    behind="$(git -C "${REPO_ROOT}/${sm_path}" rev-list --count "HEAD..${ref}" 2>/dev/null || echo '?')"
  fi

  # Dirty check
  if [[ -n "$(git -C "${REPO_ROOT}/${sm_path}" status --short 2>/dev/null)" ]]; then
    dirty="y"
  else
    dirty="n"
  fi

  printf "%-45.45s | %-12s | %-6s | %-9s | %-6s | %-25s\n" "${sm_path}" "${short_sha}" "${pin}" "${behind}" "${dirty}" "${tracked_branch}"
done <<< "${status_out}"

echo ""
echo "Notes:"
echo "  - Top-level only (NOT recursive). Use fork-sync.yml for upstream audit."
echo "  - 'skip' = fork_registry.json marks this fork sync=false"
echo "  - pin 'moved' = the checkout is not the commit the parent pins (gitlink drift)"
echo "  - 'behind' uses local refs only (no network fetch). Run fork-sync for fresh data."
echo "  - For full sync: gh workflow run fork-sync.yml --ref main -f dry_run=true -f max_forks=40"
echo ""
echo "(informational — exits 0 regardless of drift)"
exit 0
