#!/usr/bin/env python3
"""pmoves-nats-subject-audit — diff declared vs live NATS subjects.

No third-party deps. Uses stdlib urllib + re + json.

Exit codes:
  0 — informational run completed (regardless of drift)
  2 — fatal error (cannot reach monitoring endpoint AND no docs)
"""
from __future__ import annotations

import http.client
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path



def _repo_root(marker: str = ".claude/context") -> Path:
    """Resolve the PMOVES.AI checkout independent of the skill's install path.

    $PMOVES_ROOT, then $CLAUDE_PROJECT_DIR, then the nearest parent of the
    working directory holding the marker, then the old install-relative path.
    """
    for env in ("PMOVES_ROOT", "CLAUDE_PROJECT_DIR"):
        val = os.environ.get(env)
        if val and (Path(val) / marker).exists():
            return Path(val).resolve()
    cwd = Path.cwd().resolve()
    for parent in (cwd, *cwd.parents):
        if (parent / marker).exists():
            return parent
    here = Path(__file__).resolve()
    if len(here.parents) > 4 and (here.parents[4] / marker).exists():
        return here.parents[4]
    return cwd


REPO_ROOT = _repo_root()
CONTEXT_DIR = REPO_ROOT / ".claude" / "context"
DOC_FILES = [
    CONTEXT_DIR / "nats-subjects.md",
    CONTEXT_DIR / "geometry-nats-subjects.md",
]
# 8222 is the port INSIDE the container. Compose publishes it as
# `${NATS_MONITORING_PORT:-9223}:8222`, so a probe running on the HOST must use
# the published port -- on this fleet `pmoves-nats-1` maps
# `127.0.0.1:9223->8222/tcp` and host :8222 does not answer at all. Defaulting to
# 8222 here meant every host-side run failed to connect, and because the caller
# treats "cannot reach" as a skip, the audit reported nothing rather than
# reporting that it had audited nothing.
#
# Not a blanket 8222->9223 swap: docker-compose.z890.yml publishes `8222:8222`,
# and scripts/start-cipher-stack.sh runs its own NATS with `-p 8222:8222`. So
# try the configured/published port first, then fall back to the container port
# for those layouts. NATS_MONITOR_URL still overrides everything.
_MONITOR_PORTS = [os.environ.get("NATS_MONITORING_PORT", "9223"), "8222"]


def _monitor_urls() -> list[str]:
    explicit = os.environ.get("NATS_MONITOR_URL")
    if explicit:
        return [explicit]
    seen, urls = set(), []
    for port in _MONITOR_PORTS:
        if port in seen:
            continue
        seen.add(port)
        # config=true is REQUIRED. Without it /jsz returns stream_detail with
        # `config` present but `config.subjects` absent, so fetch_live() finds
        # zero subjects and EVERY declared subject reports as an orphan while
        # real drift stays invisible. Verified against the live server: the one
        # stream returned subjects=None without the flag and
        # ['voice.agent.response.v1'] with it. This was masked by the port bug --
        # the audit never connected, so nobody saw the 100%-orphan output.
        urls.append(
            f"http://127.0.0.1:{port}/jsz?streams=true&consumers=true&config=true"
        )
    return urls


NATS_MONITOR_URL = _monitor_urls()[0]

# Subject pattern: lowercase, at least two dot-separated segments; tokens may hold
# letters, digits, underscores and inner hyphens (`skills.pipeline.model-benchmark-viz.v1`).
SUBJECT_RE = re.compile(r"`([a-z][a-z0-9_-]*(?:\.[a-z0-9_*>-]+)+)`")


def parse_declared() -> set[str]:
    declared: set[str] = set()
    for doc in DOC_FILES:
        if not doc.exists():
            print(f"WARN: missing doc {doc}", file=sys.stderr)
            continue
        text = doc.read_text(encoding="utf-8", errors="replace")
        for match in SUBJECT_RE.findall(text):
            # Filter out obviously non-subject tokens (URLs, file paths).
            if "/" in match or match.endswith(".md") or match.endswith(".py"):
                continue
            declared.add(match)
    return declared


def fetch_live() -> set[str] | None:
    """Configured subjects, or None when no monitoring endpoint answered."""
    candidates = _monitor_urls()
    data = None
    errors: list[str] = []
    for url in candidates:
        try:
            with urllib.request.urlopen(url, timeout=5) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            break
        # OSError covers connection-level failures that urlopen does not wrap in
        # URLError (http.client.RemoteDisconnected, ConnectionResetError on read),
        # so the loop still tries the next endpoint and the exit 3 path is reached.
        except (urllib.error.URLError, http.client.HTTPException, OSError, json.JSONDecodeError) as exc:
            errors.append(f"{url}: {exc}")
    if data is None:
        # Name every endpoint tried. The previous message named one URL, which
        # read as "NATS is down" when the real cause was probing the container
        # port from the host.
        for err in errors:
            print(f"WARN: cannot reach NATS monitor at {err}", file=sys.stderr)
        return None

    live: set[str] = set()
    # /jsz schema: account_details[].stream_detail[].config.subjects + consumer_detail[].config.filter_subject
    for account in data.get("account_details", []) or []:
        for stream in account.get("stream_detail", []) or []:
            cfg = stream.get("config", {}) or {}
            for subj in cfg.get("subjects", []) or []:
                live.add(subj)
            for consumer in stream.get("consumer_detail", []) or []:
                ccfg = consumer.get("config", {}) or {}
                fs = ccfg.get("filter_subject")
                if fs:
                    live.add(fs)
                for fs2 in ccfg.get("filter_subjects", []) or []:
                    live.add(fs2)
    return live


def _subject_regex(subject: str) -> str:
    """NATS subject -> regex: `*` is one token, `>` is one or more tokens."""
    parts = []
    for tok in subject.split("."):
        if tok == "*":
            parts.append(r"[^.]+")
        elif tok == ">":
            parts.append(r".+")
        else:
            parts.append(re.escape(tok))
    return r"\.".join(parts)


def _overlap(a: list[str], b: list[str]) -> bool:
    """True when some concrete subject matches both token lists.
    `*` is exactly one token; a terminal `>` is one or more tokens."""
    if not a and not b:
        return True
    if a and a[0] == ">":
        return len(b) >= 1
    if b and b[0] == ">":
        return len(a) >= 1
    if not a or not b:
        return False
    if a[0] == "*" or b[0] == "*" or a[0] == b[0]:
        return _overlap(a[1:], b[1:])
    return False


def is_match(declared: str, live: str) -> bool:
    """Account for wildcards on either side: `archon.mint.*.v1` matches `archon.mint.agent.v1`,
    `foo.>` matches `foo.bar.baz`, and `foo.*.bar` overlaps `foo.baz.*`."""
    if declared == live:
        return True
    return _overlap(declared.split("."), live.split("."))


def main() -> int:
    declared = parse_declared()
    live = fetch_live()
    if live is None:
        # No endpoint answered: an empty inventory here would mark every
        # declaration as an orphan, which the data does not support.
        print("ERROR: NATS monitoring unavailable; skipping the comparison", file=sys.stderr)
        return 3

    if not declared and not live:
        print("ERROR: no declared subjects parsed AND no live subjects observed", file=sys.stderr)
        return 2

    # Bucket subjects accounting for wildcards.
    declared_live: list[str] = []
    declared_orphan: list[str] = []
    matched_live: set[str] = set()

    for d in sorted(declared):
        hits = [l for l in live if is_match(d, l)]
        if hits:
            declared_live.append(d)
            matched_live.update(hits)
        else:
            declared_orphan.append(d)

    live_unknown = sorted(live - matched_live)

    print("== declared-not-live (orphans) ==")
    if declared_orphan:
        for s in declared_orphan:
            print(f"- {s}")
    else:
        print("(none)")

    print("\n== live-not-declared (drift) ==")
    if live_unknown:
        for s in live_unknown:
            print(f"- {s}")
    else:
        print("(none)")

    print("\n== declared-and-live (ok) ==")
    if declared_live:
        for s in declared_live:
            print(f"- {s}")
    else:
        print("(none)")

    print(
        f"\nsummary: declared={len(declared)} live={len(live)} "
        f"orphans={len(declared_orphan)} drift={len(live_unknown)} ok={len(declared_live)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
