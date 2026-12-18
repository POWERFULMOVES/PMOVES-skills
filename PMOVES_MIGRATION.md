# Skill migration into PMOVES-skills

Skills that lived only in other PMOVES repos, copied here so PMOVES-skills is the one catalog every harness installs from (`npx skills add POWERFULMOVES/PMOVES-skills`, or `make -C pmoves skills-project` in PMOVES.AI).

Copied unchanged from POWERFULMOVES/PMOVES.AI at `6b9e16e3811c7a02f3811f6bdac75bbcf111a88d`. The originals stay in PMOVES.AI until its launchers project from this repo; then they can be deleted there in one change.

| Skill | Category here | Origin in PMOVES.AI |
|---|---|---|
| `agentgym-run` | `autonomous-ai-agents` | `.claude/skills/agentgym-run` |
| `demo-room` | `autonomous-ai-agents` | `.claude/skills/demo-room` |
| `hermes-agent-integration` | `autonomous-ai-agents` | `.claude/skills/hermes-agent-integration` |
| `p7-stage` | `autonomous-ai-agents` | `.claude/skills/p7-stage` |
| `persona-bind` | `autonomous-ai-agents` | `.claude/skills/persona-bind` |
| `pmoves-kimi-bootstrap` | `autonomous-ai-agents` | `.kimi/skills/pmoves-kimi-bootstrap` |
| `comfy-operate-image` | `media` | `.claude/skills/comfy-operate-image` |
| `a0-archon-bridge` | `devops` | `.claude/skills/a0-archon-bridge` |
| `known-roads` | `devops` | `.claude/skills/known-roads` |
| `mesh-egress-ab` | `devops` | `.claude/skills/mesh-egress-ab` |
| `model-pull` | `devops` | `.claude/skills/model-pull` |
| `node-4090-probe` | `devops` | `.claude/skills/node-4090-probe` |
| `node-4090-sitrep` | `devops` | `.claude/skills/node-4090-sitrep` |
| `node-4090-verify` | `devops` | `.claude/skills/node-4090-verify` |
| `node-5090-sitrep` | `devops` | `.claude/skills/node-5090-sitrep` |
| `pmoves-chit-sign` | `devops` | `.claude/skills/pmoves-chit-sign` |
| `pmoves-cipher-memory` | `devops` | `.claude/skills/pmoves-cipher-memory` |
| `pmoves-living-docs-refresh` | `devops` | `.claude/skills/pmoves-living-docs-refresh` |
| `pmoves-mesh-preflight` | `devops` | `.claude/skills/pmoves-mesh-preflight` |
| `pmoves-nats-subject-audit` | `devops` | `.claude/skills/pmoves-nats-subject-audit` |
| `uv-cassettes` | `devops` | `.claude/skills/uv-cassettes` |
| `ci-expedition` | `github` | `.claude/skills/ci-expedition` |
| `fleet-fork-sync` | `github` | `.claude/skills/fleet-fork-sync` |
| `hermes-pr-workflow` | `github` | `.claude/skills/hermes-pr-workflow` |
| `pmoves-pair-review` | `github` | `.claude/skills/pmoves-pair-review` |
| `pmoves-pr-merge` | `github` | `.claude/skills/pmoves-pr-merge` |
| `pmoves-regression-provenance` | `github` | `.claude/skills/pmoves-regression-provenance` |
| `pmoves-submodule-fleet` | `github` | `.claude/skills/pmoves-submodule-fleet` |
| `pr-monitor` | `github` | `pmoves/skills/pr-monitor-skill` |
| `kilocode-agent-trails` | `harness-lanes` | `.kilocode/skills/kilocode-agent-trails` |
| `kilocode-blueprint-impl` | `harness-lanes` | `.kilocode/skills/kilocode-blueprint-impl` |
| `kilocode-bringup-audit` | `harness-lanes` | `.kilocode/skills/kilocode-bringup-audit` |
| `kilocode-cgp-generate` | `harness-lanes` | `.kilocode/skills/kilocode-cgp-generate` |
| `kilocode-chit-sign` | `harness-lanes` | `.kilocode/skills/kilocode-chit-sign` |
| `kilocode-fleet-status` | `harness-lanes` | `.kilocode/skills/kilocode-fleet-status` |
| `kilocode-hyperdims` | `harness-lanes` | `.kilocode/skills/kilocode-hyperdims` |
| `kilocode-mcp-dev` | `harness-lanes` | `.kilocode/skills/kilocode-mcp-dev` |
| `kilocode-model-populate` | `harness-lanes` | `.kilocode/skills/kilocode-model-populate` |
| `kilocode-multimodal` | `harness-lanes` | `.kilocode/skills/kilocode-multimodal` |
| `kilocode-overlay-parity` | `harness-lanes` | `.kilocode/skills/kilocode-overlay-parity` |
| `kilocode-persona-grounding` | `harness-lanes` | `.kilocode/skills/kilocode-persona-grounding` |
| `kilocode-secrets-chit` | `harness-lanes` | `.kilocode/skills/kilocode-secrets-chit` |
| `kilocode-submodule-parity` | `harness-lanes` | `.kilocode/skills/kilocode-submodule-parity` |
| `kilocode-wave-collapse` | `harness-lanes` | `.kilocode/skills/kilocode-wave-collapse` |
| `minimax-agent-trails` | `harness-lanes` | `.kilocode/skills/minimax-agent-trails` |
| `minimax-bringup-audit` | `harness-lanes` | `.kilocode/skills/minimax-bringup-audit` |
| `minimax-cgp-generate` | `harness-lanes` | `.kilocode/skills/minimax-cgp-generate` |
| `minimax-hyperdims` | `harness-lanes` | `.kilocode/skills/minimax-hyperdims` |
| `minimax-multimodal` | `harness-lanes` | `.kilocode/skills/minimax-multimodal` |
| `minimax-persona-grounding` | `harness-lanes` | `.kilocode/skills/minimax-persona-grounding` |
| `minimax-secrets-chit` | `harness-lanes` | `.kilocode/skills/minimax-secrets-chit` |
| `minimax-submodule-parity` | `harness-lanes` | `.kilocode/skills/minimax-submodule-parity` |
| `minimax-wave-collapse` | `harness-lanes` | `.kilocode/skills/minimax-wave-collapse` |
| `pmoves-yt` | `media` | `.claude/skills/pmoves-yt` |
| `shift-from-bpm` | `media` | `.claude/skills/shift-from-bpm` |
| `shift-listen` | `media` | `.claude/skills/shift-listen` |
| `google-workspace` | `productivity` | `.claude/skills/google-workspace` |
| `obsidian-brain` | `productivity` | `.claude/skills/obsidian-brain` |
| `field-brief` | `software-development` | `.claude/skills/field-brief` |

## Not migrated, and why

- `agent-sandbox`, `claude-d3js`, `fork-repository` (PMOVES.AI `.claude/skills`): already shipped here through `sources/` (PMOVES-agent-sandbox-skill, Pmoves-claude-d3js-skill, pmoves-fork-repository-skill).
- `pterm` and the nine `pmoves/skills/*` folders other than `pr-monitor-skill`: already here (productivity/pterm, devops, productivity and software-development copies from #6, which reach this branch with #9).
- PMOVES-Archon `.claude/skills` (`archon-cli`, `triage`, `release`, `test-release`, `rulecheck`, `docker-extend`, `playwright-cli`): these operate on the Archon codebase itself. Archon is a capability provider and owns them; harnesses reach Archon through its own CLI and workflows.
- PMOVES-hermes-agent `skills/`: upstream Hermes skills; the PMOVES profile set was mirrored here in #2.
- PMOVES-a0-plugins `plugins/github`: an Agent Zero plugin, not a SKILL.md skill. Agent Zero gets skills from this repo through `ensure-agint-skills.ps1` (PMOVES.AI #3338).

## Pairs to consolidate

`harness-lanes/` keeps the KiloCode and MiniMax variants as they were, because each routes to its own model lane. These nine exist in both and differ by a few lines each; folding each pair into one skill with a per-lane section would remove the duplication:

- `kilocode-agent-trails` / `minimax-agent-trails`
- `kilocode-bringup-audit` / `minimax-bringup-audit`
- `kilocode-cgp-generate` / `minimax-cgp-generate`
- `kilocode-hyperdims` / `minimax-hyperdims`
- `kilocode-multimodal` / `minimax-multimodal`
- `kilocode-persona-grounding` / `minimax-persona-grounding`
- `kilocode-secrets-chit` / `minimax-secrets-chit`
- `kilocode-overlay-parity` / `minimax-submodule-parity` (upstream overlay alignment)

`kilocode-submodule-parity` is not part of a pair: it audits KiloCode's configuration parity with Claude Code and Codex, a different job.
- `kilocode-wave-collapse` / `minimax-wave-collapse`
