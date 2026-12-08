# fx agent action

[![check](https://github.com/khalido/fx-agent-action/actions/workflows/check.yml/badge.svg)](https://github.com/khalido/fx-agent-action/actions/workflows/check.yml)

An agent on your GitHub issues and pull requests, powered by [fx](https://fx.sh) (Vercel Labs' terminal coding agent). Runs on your own GitHub runner — no app to install, no hosted service in the middle.

Open an issue and fx reads the code, git history, and open PRs, then leaves a short note: where the issue lives, what already exists, or the answer if it's a question. If the issue is already clear and there's nothing non-obvious to add, it stays quiet and leaves a 👍 instead.

Comment `/fx` with a question and it answers. Ask it to fix or add something and it makes the change, runs your checks, and opens a draft pull request. If the job is too big for one run, it says what to change instead. Edit your issue or comment and its reply updates in place.

## Quickstart

Drop this workflow into `.github/workflows/fx.yml`:

```yaml
name: fx
on:
  issues:
    types: [opened, edited]
  issue_comment:
    types: [created, edited]
jobs:
  fx:
    if: >-
      (github.event_name == 'issues' && github.event.issue.state == 'open' && github.event.issue.user.type != 'Bot') ||
      (github.event_name == 'issue_comment' && contains(github.event.comment.body, '/fx') && github.event.comment.user.type != 'Bot')
    runs-on: ubuntu-latest
    timeout-minutes: 20
    concurrency:
      group: fx-${{ github.event_name }}-${{ github.event.issue.number }}
      cancel-in-progress: ${{ github.event_name == 'issues' }}
    permissions:
      contents: write
      pull-requests: write
      issues: write
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
          fetch-depth: 0
      - uses: khalido/fx-agent-action@v1
        env:
          AI_GATEWAY_API_KEY: ${{ secrets.AI_GATEWAY_API_KEY }}
        with:
          max_steps: '60'
```

Create a budgeted [AI Gateway](https://vercel.com/ai-gateway) key, save it as a secret, and allow Actions to open pull requests:

```bash
vercel ai-gateway api-keys create --name fx-REPO --limit 3 --refresh-period weekly --include-byok
gh secret set AI_GATEWAY_API_KEY
gh api -X PUT repos/OWNER/REPO/actions/permissions/workflow \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```

AI Gateway works with Vercel credits **or your own API keys (BYOK)** for Anthropic, OpenAI, Google, and DeepSeek — `--include-byok` makes the $3/week cap cover your own keys too. `gh secret set` prompts for the key so it stays out of shell history.

On a public repo, copy [`examples/fx.yml`](examples/fx.yml) instead — its `if:` also checks `author_association` so a stranger's issue skips before booting a runner.

### Or paste this into your coding agent

```text
Set up khalido/fx-agent-action@v1 in this repo. Start from
https://raw.githubusercontent.com/khalido/fx-agent-action/main/llms.txt,
pick the right mode for this repo (if main auto-deploys without branch
protection, use `mode: answer`, `contents: read`, and `memory: false`;
otherwise use the default `agent` mode), add `.github/workflows/fx.yml`, and
give me the exact commands to create the AI Gateway key and set the secret.
```

## What happens

```mermaid
flowchart TD
    I[Open issue opened or edited<br/>by someone with write access] --> N[Built-in issue note]
    N --> Q{Something useful to add?}
    Q -- no --> TU[👍 reaction, no comment]
    Q -- yes --> NC[One note comment<br/>refreshed on edits]
    C["Comment containing /fx"] --> G{Write access<br/>and not a bot?}
    G -- no --> X[Run fails, nothing posted]
    G -- yes --> A[fx reads, searches,<br/>runs commands, edits checkout]
    A --> D{Asked for a change,<br/>and it fits one run?}
    D -- no --> AC[Reply under that comment<br/>refreshed on edits]
    D -- yes --> PR[Draft PR from what changed] --> AC
```

Nothing merges without a person.

## Talking to it

- **`/fx why is the sync running twice?`** Reads the repo, thread, and git history, runs checks in the checkout, and answers. The checkout is thrown away.
- **`/fx add a retry to the API client`** Makes the change, runs your repo's checks, and opens a draft PR linked from the comment. If it's too big for one run or needs a human decision, it posts a note saying what to change instead.
- **Never want a pull request?** Set `mode: answer` — fx keeps its shell to verify fixes, but nothing is committed or pushed. To make a push impossible, also set `contents: read` and `memory: false`. Use all three on any repo where `main` deploys on push without branch protection. `mode: read` removes the shell too.

`/fx` matches as a whole word anywhere outside a quoted line, any case. Set `trigger: '/fx, /agent'` for multiple phrases (and widen the job `if:` to match). It's a slash command, not `@fx`, because `@fx` is a real person on GitHub.

## Customizing behavior

The built-in issue note lives in [`prompts/issue.md`](prompts/issue.md). Tune it for your repo in four ways:

- **Repo facts go in [`AGENTS.md`](https://agents.md).** fx reads it on every run, the same file your laptop agents read. Put CI-only instructions under `## In CI`.
- **Skills.** The action ships `open-pr` and `compare-models` under [`skills/`](skills/) and copies them (plus any `.github/fx/skills/` in your repo) into fx's isolated `FX_HOME`. fx also discovers your repo's existing skill folders. Set `skills: false` to skip the copy. See [`docs/skills.md`](docs/skills.md).
- **Memory.** On by default. fx reads and edits `MEMORY.md` on an orphan `agent-memory` branch — never your default branch. Only runs by people with write access push updates; when it exceeds `memory_lines`, one tool-free call compacts it. Delete the branch to reset, or set `memory: false`.
- **Replace the note.** Add `.github/fx/issue.md` to override the built-in note on issue events. Use `prompt` or `prompt_file` to override every event on a job.

## Security and access

The action runs two checks first (matching [claude-code-action](https://github.com/anthropics/claude-code-action)): write access on issue/PR events, and a human actor on every event. If either fails, the run exits before installing fx. `allowed_non_write_users` and `allowed_bots` only combine with `mode: read` (no shell, no edits, no PR).

- `fx` never holds `GH_TOKEN`; the checkout runs with `persist-credentials: false`, and `open-pr.sh` refuses to push to the default branch.
- Hidden markup (HTML comments, zero-width chars, image alt text, hidden attributes) is stripped from GitHub threads before reaching the model; secrets and bare `@mentions` are scrubbed before posting.
- Your workflow's `permissions:` block and branch protection are the real boundaries. Read the full threat model — including free-plan private repos without branch protection — in [docs/guide.md](docs/guide.md#before-you-turn-it-on).

## Inputs

All optional.

| Input | Default | Description |
|---|---|---|
| `prompt` | comment text, or built-in note on `issues` | What to ask. The thread is appended below it. |
| `prompt_file` | | File in your repo with instructions. Beats `prompt` and the built-in note when present. |
| `model` | `deepseek/deepseek-v4.1-flash-1017` | Any [AI Gateway model id](https://vercel.com/ai-gateway/models). |
| `mode` | `agent` | `agent` (shell + draft PR), `answer` (shell, never pushes), or `read` (no shell, no PR). |
| `memory` | `true` | Keep `MEMORY.md` on an orphan branch across runs. |
| `memory_branch`, `memory_repo`, `memory_lines` | `agent-memory`, this repo, `80` | Where memory lives and its compaction cap. |
| `skills` | `true` | Copy shipped skills and `.github/fx/skills/` into fx on the runner. |
| `trigger` | `/fx` | Whole word outside quotes; comma-separate several. |
| `allowed_non_write_users` | | Logins exempt from the write check, or `*` (`mode: read` only). |
| `allowed_bots` | | Bots allowed to trigger, with or without `[bot]`, or `*` (`mode: read` on issue/PR events). |
| `max_steps` | `30` | Hard cap on the tool loop (cannot be raised by `.fx.json`). |
| `effort` | fx's `auto` | Reasoning effort (`low` to `max`) for models that support it. |
| `provider_order` | `wafer, baseten` | Up to 8 gateway provider slugs to try first; empty uses gateway default. |
| `fx_version` | | Pin an exact fx release tag (e.g. `v0.0.18`) to roll back if needed. |
| `minimum_release_age` | `24h` | Minimum age of a stable fx release before installing (`24h`, `7d`, `0s`). Ignored if `fx_version` is set. |
| `timeout_minutes` | `10` | Kill fx after this long so an outage still posts a comment. Keep under the job timeout. |
| `max_cost` | `2` | Fail the step if the estimated cost exceeds this many US dollars. |
| `post` | `comment` | `none` skips posting and leaves the answer on the `response` output. |
| `comment_key` | | Keeps two fx jobs on the same thread in separate comments. |
| `session_artifact` | `true` | Upload the full run (including subagents) as one HTML file, kept 7 days. |
| `github_token` | workflow token | Pass a GitHub App token for a custom bot name and CI on agent PRs; see [guide](docs/guide.md#a-bot-with-its-own-name). |
| `include_thread`, `include_diff` | `true` | Include comments and PR diffs in context. |
| ~~`shell`~~, ~~`pr_model`~~ | | Removed in 1.1.0; passing either fails with a migration message. |
| `issue_number`, `branch_prefix`, `working_directory` | | See [`action.yml`](action.yml). |

**Outputs:** `response`, `cost`, `steps`, `session_id`, `comment_url`, `pr_url`.

## Examples

- **[fx](examples/fx.yml)**: the full commented workflow this repo runs on itself.
- **[pr-review](examples/pr-review.yml)**: PR review on open and push, under 200 words, no praise.
- **[triage](examples/triage.yml)**: picks labels from the repo's existing set; the workflow applies them.
- **[build-it](examples/build-it.yml)**: `/fx` comments only, on a stronger model.
- **[weekly-deps](examples/weekly-deps.yml)**: weekly dependency bumps, checks, and one draft PR.
- **[minimal-no-action](examples/minimal-no-action.yml)**: fx in two `run:` lines, no action at all.

## Debugging a bad answer

Open the `fx-session-<run_id>` HTML artifact on the workflow run page before guessing: it shows every tool call, argument, result, web search, and subagent turn. The comment footer shows the model, serving provider, tokens, estimated cost, duration, commit SHA, and run link.

## Why fx

I tried the bigger agents in this seat first. `claude-code-action` and `opencode`'s old action are good, and heavy: slow to start, an app or service in the middle, more than an issue note needs. `shaftoe`'s pi action was closer — this action borrowed its comment marker and 👀 spinner — but pi wanted extensions for the basics, and every extension did ten things when I wanted one. Then fx landed: skills, MCP, web search and fetch, readable sessions, one 6 MB binary, nothing in the way. This action is just the GitHub plumbing around it.

## More

- [llms.txt](llms.txt) — index of raw docs and examples for coding agents ([raw](https://raw.githubusercontent.com/khalido/fx-agent-action/main/llms.txt)).
- [docs/guide.md](docs/guide.md) — full reference ([raw](https://raw.githubusercontent.com/khalido/fx-agent-action/main/docs/guide.md)).
- [docs/prior-art.md](docs/prior-art.md) — how other coding-agent actions work and where this one differs.
- [AGENTS.md](AGENTS.md) — contributor guide (and [fx.sh/llms.txt](https://fx.sh/llms.txt) for fx itself).

Apache-2.0, the same license as fx.
