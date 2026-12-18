---
name: pmoves-nats-subject-audit
description: Diff declared NATS subjects in .claude/context/{nats-subjects.md,geometry-nats-subjects.md} against live JetStream consumers; flag orphans. Use when adding NATS publishers/subscribers.
disable-model-invocation: false
user-invocable: false
---

# pmoves-nats-subject-audit

Compares NATS subjects **declared** in the canonical context docs against subjects **configured** in JetStream (stream subjects and consumer filters, read from the monitoring endpoint). Emit three buckets so a contributor adding a new publisher/subscriber knows whether the subject is:

- `declared-not-live` — orphan: docs claim it, but no stream or consumer is configured for it (stale doc OR missing config)
- `live-not-declared` — unknown: a stream or consumer is configured for it, but no doc entry (drift, must add to context)
- `declared-and-live` — ok: documented and configured

These buckets describe configuration coverage only. They do not show whether anything publishes on a subject or what message history JetStream holds. If the monitoring endpoint cannot be reached, the audit exits 3 and skips the comparison.

## When to invoke

- Before merging a PR that adds, renames, or removes a NATS subject
- During a CHIT review sweep (see `/chit:review-sweep`)
- When triaging "events are firing but nothing consumes" symptoms

## How to run

`SKILLS_HOME` is the folder that holds the installed skills: `.claude/skills` for a
Claude Code project install, `.agents/skills` for a skills CLI project install, or
`~/.agents/skills` for a global install. Run the commands from the PMOVES.AI checkout.

```bash
python3 "$SKILLS_HOME/pmoves-nats-subject-audit/scripts/audit.py"
```

The script:

1. Parses backtick-quoted dotted identifiers from `.claude/context/nats-subjects.md` and `geometry-nats-subjects.md`.
2. Calls `http://127.0.0.1:${NATS_MONITORING_PORT:-9223}/jsz?streams=true&consumers=true&config=true`,
   falling back to `:8222`. **8222 is the port inside the container** — compose publishes it as
   `${NATS_MONITORING_PORT:-9223}:8222`, so a host-side probe of 8222 is refused and the caller
   records a skip. `config=true` is required: without it `/jsz` omits `config.subjects`, so every
   declared subject reports as an orphan and real drift is invisible. `NATS_MONITOR_URL` overrides.
3. Builds the live set from stream subjects and consumer filter subjects.
4. Prints three sections. Exit status: 0 after a comparison (informational; CI may wrap with `--strict` later), 2 when no subjects were declared and none are configured, 3 when the monitoring endpoint could not be reached.

## Output

```
== declared-not-live (orphans) ==
- archon.mint.creator.v1
- supaserch.cache.expired.v1

== live-not-declared (drift) ==
- chit.review.sweep.adhoc.v1

== declared-and-live (ok) ==
- archon.mint.agent.v1
- chit.signed.v1
...
```

## Citations

- `.claude/context/nats-subjects.md`
- `.claude/context/geometry-nats-subjects.md`
- `.claude/CATALOG.md` § NATS
