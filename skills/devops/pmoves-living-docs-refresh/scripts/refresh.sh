#!/usr/bin/env bash
# pmoves-living-docs-refresh — surface stale living docs + their regen recipe.
set -u
set -o pipefail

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
REGISTRY="${REPO_ROOT}/pmoves/configs/living_docs_registry.yaml"
MAKE_DIR="${REPO_ROOT}/pmoves"

if [[ ! -d "${MAKE_DIR}" ]]; then
  echo "ERROR: pmoves/ not found at ${MAKE_DIR}" >&2
  exit 2
fi

# Capture make output (don't fail this script just because docs are stale — surface it).
# set -e is off here, so a failing make does not abort; $? keeps its real status.
make_out="$(make -C "${MAKE_DIR}" docs-reconcile-check 2>&1)"
make_exit=$?

echo "${make_out}"
echo "---"

# Extract candidate stale doc paths from the make output. Any repo-relative
# .md path counts: the registry also holds root and dot-folder docs
# (CLAUDE.md, .claude/CATALOG.md) and names with a `$` in them.
mapfile -t STALE_DOCS < <(
  echo "${make_out}" \
    | grep -oE '(\.?[A-Za-z0-9_$-]+/)*[A-Za-z0-9_.$-]+\.md' \
    | sort -u
)

if [[ ${#STALE_DOCS[@]} -eq 0 ]]; then
  echo "(no stale docs detected in make output)"
  echo "exit_code=${make_exit}"
  exit "${make_exit}"
fi

if [[ ! -f "${REGISTRY}" ]]; then
  echo "WARN: registry not found at ${REGISTRY}; printing stale paths only" >&2
  for d in "${STALE_DOCS[@]}"; do
    echo "[STALE] ${d} last-refreshed=? source=?"
  done
  echo "exit_code=${make_exit}"
  exit "${make_exit}"
fi

# Prefer PyYAML if present; fall back to grep-based mini-parser otherwise.
if python3 -c "import yaml" >/dev/null 2>&1; then
  python3 - "${REGISTRY}" "${STALE_DOCS[@]}" <<'PYEOF'
import sys, yaml, os

registry_path = sys.argv[1]
stale = sys.argv[2:]
try:
    with open(registry_path, "r", encoding="utf-8") as f:
        data = yaml.safe_load(f) or {}
except Exception as exc:
    print(f"WARN: failed to parse {registry_path}: {exc}", file=sys.stderr)
    for d in stale:
        print(f"[STALE] {d} last-refreshed=? source=?")
    sys.exit(0)

# Registry may be {documents: [{path, last_refreshed, source}, ...]} or a flat dict.
entries = []
if isinstance(data, dict):
    if "documents" in data and isinstance(data["documents"], list):
        entries = data["documents"]
    else:
        for k, v in data.items():
            if isinstance(v, dict):
                v = {**v, "path": v.get("path", k)}
                entries.append(v)

def find(path):
    for e in entries:
        ep = e.get("path") or e.get("doc") or ""
        if not ep:
            continue
        if ep.endswith(path) or path.endswith(ep) or os.path.basename(ep) == os.path.basename(path):
            return e
    return None

for d in stale:
    e = find(d)
    if e:
        lr = e.get("last_refreshed") or e.get("last-refreshed") or "?"
        src = e.get("source") or e.get("generator") or e.get("regen") or "?"
        print(f"[STALE] {d} last-refreshed={lr} source={src}")
    else:
        print(f"[STALE] {d} last-refreshed=? source=(not in registry)")
PYEOF
else
  # Grep fallback: hunt for the doc path in the yaml and grab nearby last_refreshed/source.
  for d in "${STALE_DOCS[@]}"; do
    basename_doc="$(basename "${d}")"
    # Pull a 6-line window around the path match.
    block="$(grep -A5 -F "${basename_doc}" "${REGISTRY}" 2>/dev/null | head -n6 || true)"
    lr="$(echo "${block}" | grep -oE 'last_refreshed:[[:space:]]*[^[:space:]]+' | head -n1 | awk -F: '{print $2}' | tr -d ' ')"
    src="$(echo "${block}" | grep -oE 'source:[[:space:]]*[^[:space:]]+' | head -n1 | awk -F: '{print $2}' | tr -d ' ')"
    echo "[STALE] ${d} last-refreshed=${lr:-?} source=${src:-?}"
  done
fi

echo "exit_code=${make_exit}"
exit "${make_exit}"
