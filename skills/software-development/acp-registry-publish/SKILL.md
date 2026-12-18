---
name: acp-registry-publish
description: Publish an Agent Zero (or any Python agent) to the Agent Client Protocol registry, and validate A0 plugin manifests against official A0 docs. Use when exposing an agent via ACP stdio, preparing an agent.json for the ACP registry (agentclientprotocol.com), fixing registry CI authMethods/distribution rejections, or auditing plugin.yaml fields like always_enabled.
---

# ACP Registry Publish (A0 edition)

Battle-tested path for exposing Agent Zero as an ACP stdio agent and listing it
in the official registry — including the two failure modes we hit and fixed.

## Registry contract (what CI enforces)

- Manifest = `<id>/agent.json` in the registry repo. Required: `id`, `name`,
  `version`, `description`, `license_url`, `distribution`
  (`REQUIRED_FIELDS` in `build_registry.py`), plus an `<id>/icon.svg` beside it.
- `distribution` types the CI accepts: **`binary` / `npx` / `uvx` ONLY**.
  - `binary` must ship darwin + linux + windows archives or CI rejects it.
  - For a Python agent, use **`uvx`**, and **publish to PyPI first**. The
    registry build looks up every `uvx` package at
    `https://pypi.org/pypi/<package>/json` (`build_registry.py`), so a
    `git+https://...` value is not a PyPI project and the submission fails.
    A git URL is fine for local testing with `uvx --from git+https://...`, never
    in the registry manifest.
  - **`stdio` is NOT a distribution type** — a manifest using it fails the
    registry schema. (We found a bundled adapter manifest using `stdio`; the fix
    was a uvx manifest pointing at the packaged console script.)
- CI verifies agents "return valid `authMethods` in the ACP handshake", and
  accepts only the **`agent`** and **`terminal`** types (`AUTHENTICATION.md`;
  `client.py` drops anything else, and an entry with no `type` counts as `agent`):
  - The `verify-auth` job starts the agent with **no secrets**: its child env is
    `AGENT_ENV_PASSTHROUGH`, which does not include `AGENT_ZERO_API_KEY`. An
    agent that returns `authMethods=[]` without the key fails with
    "No authMethods in response".
  - So advertise an `agent` (or `terminal`) method on **every** handshake, key
    set or not, e.g. `{"id": "agent-zero-api-key", "name": "Agent Zero API key"}`
    with no `type`, or `"type": "agent"`. Never `"type": "env_var"`: it is
    filtered out.
  - Keep the bearer check on `authenticate` when `AGENT_ZERO_API_KEY` is set.

## A0 plugin manifest rules (official docs)

From the A0 plugin implementation contract (`a0-create-plugin` reference):

- `always_enabled: true` is **reserved for framework use** — bundled system
  plugins (`_browser`, `_code_execution`, `_kokoro_tts`, ... living in the
  framework's own plugins dir) may set it. A third-party/standalone plugin
  setting it locks itself permanently ON and violates the contract. **Drop it**
  and rely on the default (activation defaults to ON when no toggle rule
  exists) or use `per_project_config` / `per_agent_config` for scope control.
- Lifecycle belongs in plugin-root `hooks.py` (`install`/`pre_update`/
  `uninstall`); never in `execute.py`; `execute.py` is omitted unless there is
  an explicitly requested manual action unrelated to lifecycle.
- Plugin-local imports use `usr.plugins.<name>...`; no `sys.path` hacks.

## PMOVES proven steps

1. Package the adapter: `pyproject.toml` + console script entrypoint
   (`acp_adapter.py`), smoke-tested with
   `uvx --from git+https://github.com/OWNER/REPO.git@branch <script> --version`.
2. Publish the package to PyPI (required for a `uvx` registry entry; it also
   lets the registry's hourly auto-update track new versions).
3. Author the registry manifest (`uvx` distribution with the PyPI package name,
   repository + MIT license, optional authors). Draft:
   `plans/ACP_REGISTRY_MANIFEST_DRAFT_2026-10-07.md` in PMOVES.AI.
4. Dry run on the fork: add `pmoves-agent-zero/agent.json` in a branch of
   POWERFULMOVES/PMOVES-registry and let its CI (build + `verify-auth`) pass.
   The fork is `agentclientprotocol/registry`'s fork; a PR there publishes
   nothing to the official registry.
5. Submit upstream: open the PR against `agentclientprotocol/registry` per its
   CONTRIBUTING.md. That PR, once merged, is what lists the agent at
   agentclientprotocol.com.

## Gotchas we hit

- Bundled adapter manifest (`acp_registry/agent.json`) and the registry
  submission are DIFFERENT artifacts: the bundled one serves the local plugin;
  only the uvx-shaped one goes to the registry.
- Fork SDKs (protocol repo + TS/Python SDKs) are validation harnesses — use the
  Python SDK's `echo_agent.py` pattern to handshake-test before opening the
  registry PR.
