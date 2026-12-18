---
name: floo-pr-review
description: "Use when reviewing open PRs for merge readiness, addressing bot review threads, or running the strict merge gate — GraphQL/REST sweep, thread reply+resolve, merge after local verification."
---

# floo-pr-review — REST-native PR review chain

Sanctioned chain: **validate → resolve → run-dry → chit-packet → strict** (AGNOTE4482.FlOO$ / pr-monitor skill). Runs REST-native via `gh api` when the full `make pr-monitor` toolchain isn't available locally.

## Setup

- `gh` CLI from GitHub releases (apt package is stale/missing): extract `bin/gh` from the tarball to `/usr/local/bin`
- `gh auth login --with-token` with a PAT (fine-grained: Contents + Pull Requests read/write, plus Actions read so `gh run list` works on private repositories)

## Chain

1. **Validate**: `gh pr view <n> --json state,headRefOid,mergeStateStatus,mergeable,statusCheckRollup,reviews,comments` per PR, and record `headRefOid` as the verified head; `gh run list --branch <branch>` for CI. Compare failing checks against the base branch's own runs — failures identical on docs-only PRs are pre-existing base debt, not introduced.
2. **Resolve**: fetch review threads through GraphQL `reviewThreads` so each thread carries its `PullRequestReviewThread` id (the REST `/pulls/{n}/comments` endpoint returns individual comments whose `node_id` cannot address a thread), classify per pr-monitor taxonomy (missed-signal / fix-pattern / wrong-suggestion / already-addressed), verify each against actual code/data before acting.
3. **Run-dry**: fix verified issues locally in worktrees (`git worktree add .wt/<name> <branch>`; symlink `node_modules` from the main checkout), run the full suite, THEN push.
4. **Chit-packet**: encode learnings as a CGP packet (`chit.cgp.v0.2`, one constellation node per chain stage).
5. **Strict**: re-run the validate gate on the post-fix head and compare it with the commit you tested in step 3. If they differ (someone pushed after your run), check out the new head and run the suite again before going on. Then, then merge in dependency order (stacked PRs first: #66 → #67) with a normal or auto merge (`gh pr merge <n> --squash --match-head-commit <verified-sha>` / `--auto`) once every required check is green and every review thread is resolved. `--match-head-commit` refuses the merge if someone pushed after validation; if the head moved, validate again. Do not pass `--admin` unconditionally: it bypasses required checks and reviews, so a push in step 3 that leaves CI pending or failing could merge. Use `--admin` only where the repository's documented policy pairs it with a fail-closed closeout preflight that pins the exact head and audits every check. Strict RED on remaining lanes' actionables is correct doctrine — the gate reports them; it is not yours to force green.

## Thread reply + resolve via GraphQL

Fetch the thread ids first — REST review comments carry comment `node_id`s, not `PullRequestReviewThread` ids:

```bash
gh api graphql --paginate -f query='query($owner: String!, $name: String!, $n: Int!, $endCursor: String) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $n) {
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id isResolved path
          comments(first: 100) { totalCount nodes { author { login } body createdAt } }
        }
      }
    }
  }
}' -F owner=<owner> -F name=<repo> -F n=<pr-number>
```

`--paginate` follows `pageInfo` until every thread is fetched. Read every comment in a thread, not just the first, before classifying it (a later reply can carry a clarification or an objection); if `totalCount` is over 100, page that thread's comments too. Use each unresolved node's `id` as `tid`. Then use `--input` with a JSON payload file (NOT `-f` args — multiline bodies break arg splitting):

```python
payload = {'query': 'mutation($t: ID!, $b: String!) { addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $t, body: $b}) { comment { id } } }', 'variables': {'t': tid, 'b': body}}
subprocess.run(['gh', 'api', 'graphql', '--input', path], ...)
# then resolveReviewThread(input: {threadId: $t}) { thread { id isResolved } }
```

Reply bodies cite the exact fix commit and local-verification evidence per thread.

## Known traps

- Stacked PRs conflict after the base merges: `git fetch origin <base-branch>` and `git merge origin/<base-branch>` (the PR's actual `baseRefName`, e.g. `origin/main`), resolve, re-verify, push, then merge
- Session gaps kill background runs — always relaunch detached (`nohup setsid ... & disown`) and never run two jest parents at once (60+ workers starve CPU and corrupt results)
- Reviewers are usually right: verify their claim against code/data before dismissing — this flow's 13-thread sweep had zero wrong-suggestions
