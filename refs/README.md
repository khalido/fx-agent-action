# refs

Actions we learn from. Everything here except this file is gitignored — clone
what you need, read it, delete it when it goes stale.

```bash
cd refs
gh repo clone shaftoe/pi-coding-agent-action -- --depth 1
gh repo clone dceoy/opencode-action -- --depth 1
gh repo clone anomalyco/opencode -- --depth 1 --filter=blob:none
gh repo clone anthropics/claude-code-action -- --depth 1
```

Refresh with `git -C refs/<name> pull` before trusting anything you read here;
these move weekly. `docs/prior-art.md` is the distilled survey of these and
a dozen more; start there, and come here for the source.

| Repo | Why it's here |
|---|---|
| [shaftoe/pi-coding-agent-action](https://github.com/shaftoe/pi-coding-agent-action) | Marketplace: `pi-github-action`. The closest JS-action relative: puts every piece of GitHub logic in the action itself (`packages/pi-platform-github/` — reactions, two-marker comment upsert, sanitizer, seven GitHub tools). No actor gating inside the action; relies on the workflow `if:`. |
| [dceoy/opencode-action](https://github.com/dceoy/opencode-action) | Marketplace: `opencode-github-action`. Fellow composite shell-script action (`action.yml` + `scripts/run-opencode.sh`), filling the gap after `anomalyco/opencode` removed its built-in GitHub action in v2.2.0. Worth stealing from: `minimum-release-age` (default `24h` cooldown before installing a new CLI release) and isolated `review-only` mode (temp `HOME`, strips repo config). Same author ships [dceoy/pi-action](https://github.com/dceoy/pi-action) and [dceoy/pr-loop](https://github.com/dceoy/pr-loop). |
| [anomalyco/opencode](https://github.com/anomalyco/opencode) | Historical reference for an agent-embedded GitHub handler (`packages/opencode/src/cli/cmd/github.handler.ts`) and GitHub App + OIDC token exchange. Native `anomalyco/opencode/github` action removed in v2.2.0 (late Oct 2026). |
| [anthropics/claude-code-action](https://github.com/anthropics/claude-code-action) | The most developed of the bunch. `docs/security.md` is the one to read — actor write-access checks (`src/github/validation/{permissions,actor,trigger}.ts`), hidden-markup list, default-skipping fork PRs, revoking app tokens on cancel. `docs/solutions.md` is a catalogue of workflow recipes. |
| [github/gh-aw](https://github.com/github/gh-aw) | GitHub Agentic Workflows (GA Oct 2026). Reference for the opposite end of the simplicity spectrum (Markdown compiled into 1,000-line lockfiles) and for the **Safe Outputs** spec (read-only agent job → artifact → privileged publisher job, `@mention` defanging). |
| [actions/toolkit](https://github.com/actions/toolkit) | What you'd reach for if this ever becomes a JavaScript action. `AGENTS.md` says when that would be. |
| [actions/checkout](https://github.com/actions/checkout) | The canonical well-behaved action: input handling, `persist-credentials`, and how a widely-used action documents itself. |

Two upstreams that are not actions but decide how this one behaves:

| | |
|---|---|
| [vercel-labs/fx](https://github.com/vercel-labs/fx) | The agent. Apache-2.0, Zig, weekly releases. `fx --help` on a current binary beats the docs when they disagree. |
| [GitHub Actions docs](https://docs.github.com/en/actions) | Metadata syntax, workflow commands, security hardening — the three pages linked from `AGENTS.md`. |
