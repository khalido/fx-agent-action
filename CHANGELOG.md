# Changelog

What changed, newest first, in the format of
[Keep a Changelog](https://keepachangelog.com/en/2.0.0/). Versions are
[SemVer](https://semver.org): `uses: khalido/fx-agent-action@v1` is a
compatibility promise. `.claude/skills/release/SKILL.md` says what counts as a
break and how a release is cut.

## [Unreleased]

## [1.6.0] - 2026-12-08

Checked against fx 0.0.18.

### Added

- `fx_version` and `minimum_release_age` (default `24h`) inputs so CI tracks
  current `fx` releases after a 1-day cooldown while keeping an explicit
  rollback pin (`v0.0.18`) or `0s` opt-out.
- Automatic issue notes can now stay quiet when there is nothing non-obvious
  to add: replying `NO_COMMENT` skips posting on a fresh issue (or refreshes
  an existing note to one line on `issues: edited`) and leaves a 👍 reaction
  instead.
- `build-prompt.sh` pre-fetches open pull requests into `prs.json` on
  `issues` events (alongside `issues.json`) and failing PR check summaries +
  failed GitHub Actions logs into `ci-failures.log` on PR events when the
  token has permission, keeping `GH_TOKEN` out of `fx`. Pre-fetched helper
  files are excluded from `open-pr.sh` diffs so deleting or editing them never
  breaks PR creation or leaks into a PR.

### Changed

- Switched `README.md`, `docs/guide.md`, and all `examples/*.yml` from
  `@main` to `@v1`, shortened the README quickstart workflow, noted BYOK
  support through AI Gateway, and added `llms.txt` plus a copy-paste prompt
  for setting up the action with a coding agent.
- Bare `@mentions` in agent comments and PR bodies are wrapped in backticks
  outside code blocks and URLs before publishing so replies never accidentally
  page GitHub users or teams.
- Tightened `open-pr` (and the base prompt) against scope creep and
  hand-edited dependency versions; unrelated bugs or code smells spotted
  nearby are left out of the diff and mentioned in a short note instead.

### Fixed

- Guard the `issues` trigger in `examples/fx.yml` and `README.md` with
  `github.event.issue.state == 'open'` so editing a closed issue does not
  refresh its note.

## [1.5.0] - 2026-12-01

Checked against fx 0.0.18.

### Added

- Subagent token usage from `fx ask --json` (fx 0.0.18+) is included in the
  footer's cost estimate and `max_cost` check, and subagent transcripts
  (`fx session <id>/<name> --json`) are rendered in the session HTML artifact.
- `Configure fx` verifies `provider_order`, `provider_strict`, and unknown
  top-level settings via `fx config --json` (fx 0.0.17+).

### Changed

- Reworked the base prompt's writing rules into one structured block for
  clearer GitHub comments: inline backticks for paths, symbols, routes, and
  short commands; fenced blocks for multi-flag commands and snippets;
  scannable bold lead-ins and plain `###` headings; parallel list structure;
  no invented counts or behaviour; and decision defaults ("what happens if
  nobody acts").
- In `answer` mode, when asked for a change or PR, the agent now states
  plainly that the job cannot open one and any scratch edits were discarded,
  instead of writing in past tense as though changes landed.
- The `agent`-mode `open-pr` shipping block is omitted when running the
  built-in issue note (`prompts/issue.md`), removing the conflict with
  "no pull request from a note".
- Isolated fx's profile per run under `FX_HOME="$RUNNER_TEMP/fx-home"` (fx
  0.0.17+) so self-hosted runners never touch `~/.fx`, and disabled
  `session_titles` and `cache_warming` for throwaway CI runs.
- Memory compaction runs in a scratch `FX_HOME` with `context: false`,
  `first_call_tool_choice: "none"`, `max_agent_steps: 1`, and tools denied, so
  it no longer ships `AGENTS.md` or holds a shell.
- Shorter README opening, one answers-only recipe, and trust notes in one
  section (#30).

### Fixed

- Shortened the `open-pr` skill description from 245 to 180 characters so fx
  0.0.17+'s `toolbox` menu no longer truncates it at 200 characters, and
  added a 200-character check to CI.

## [1.4.0] - 2026-11-02

Checked against fx 0.0.16.

### Fixed

- The footer shows a cost again, and `max_cost` works again. fx 0.0.14
  dropped the per-generation ledger the old figure came from, so on 1.3.0 the
  footer showed no cost and 0 tokens and `max_cost` never tripped. The action
  now prices `fx ask`'s tokens at the list price of the provider that served
  them, peak hours included, with cache reads at the cache rate (fx 0.0.16
  reports them). It is an estimate, marked `~`: the auto reviewer, subagents
  and web search are not in it, so it runs a little low.

### Changed

- `provider_order` defaults to `wafer, baseten` instead of the gateway's
  choice. On the default model wafer answered as well as baseten, the
  gateway's usual pick, in two-thirds of the time for under half the price,
  and both keep no data. A model neither serves ignores it. Set
  `provider_order: ''` for the old routing.
- `max_cost` defaults to 2 instead of 1. A 1M-token run on
  `anthropic/claude-sonnet-5`, 80% of it cache reads, comes to well under $1,
  so 2 trips only a run that has gone wrong; a run on the default model costs
  about a cent.
- The default model is `deepseek/deepseek-v4.1-flash-1017`, DeepSeek's 17
  October snapshot of v4.1-flash: half the list price, and on a test question
  here it was right, faster and caught a case the old one missed.
- The base prompt tells the agent to match the work to the ask: start with
  the file or command the ask points at and widen only when that does not
  answer it. On two questions about this repo, three runs each, steps fell
  from 6.3 to 4 on average and cost by about a fifth, with answers just as
  long and just as right.
- Tighter writing rules in the base prompt: one term per thing, steps with
  one action each and the condition first, no announcing labels ("Summary:"),
  no retelling the issue to the people who wrote it, and a recommendation
  first when someone has to decide. On two issues here, answers came out
  10–18% shorter.
- The thread shows each author's relation to the repo (OWNER, MEMBER,
  CONTRIBUTOR, NONE…), and the agent is told not to fetch links posted by
  anyone outside the repo unless the instruction asks. Web search and fetch
  stay on in every mode.
- The `open-pr` skill tells the agent to grep the docs for what a change
  alters and fix what now reads wrong, in the same pull request.
- The `compare-models` skill prices a test run by the provider that served
  it, cache reads included, the same way the footer does.
- The Configure step also reads back `effort`, which `fx status` reports
  since 0.0.14.
- fx is downloaded on every run instead of cached. The cache never filled on
  issue or comment runs, each of which logged a "Failed to save" warning, and
  the download takes half a second (#26).
- The setup line makes a key per repo with a $3 budget that resets weekly and
  counts BYOK spend. A key made before this does not cap BYOK spend, and the
  CLI cannot change that on an existing key: make a new one and reset the
  `AI_GATEWAY_API_KEY` secret.

## [1.3.0] - 2026-10-05

Checked against fx 0.0.13.

### Changed

- The base prompt asks for the active voice, one point to a sentence, and a
  numbered list for steps someone will follow.
- When an answer is a sequence, a flow between parts or a set of states, the
  agent may draw a small mermaid diagram, which GitHub renders, instead of
  describing it. Only then, never as decoration.

### Fixed

- A correction to 1.2.0's notes: writing the shell rule under `bash` stopped
  the auto review for plain commands, not for every command. fx still
  reviews a pipe or an `&&` chain under an allow rule, one cheap call each.
  The action cannot change that; AGENTS.md has the details.

## [1.2.0] - 2026-10-01

Checked against fx 0.0.11 and 0.0.12.

### Added

- `timeout_minutes`, default 10. Since 0.0.11 fx waits indefinitely for a
  model endpoint it cannot reach, so a gateway outage ran until the job's own
  limit, which cancels the job and posts nothing. Now the run fails and the
  comment says why. The memory compaction gets five minutes. `triage.yml`'s
  job limit goes from 10 to 15 minutes to stay above it.
- `provider_order`, the gateway providers to try first. The action always
  writes it, empty or not, because a checkout's `.fx.json` can set it too and
  `fx status` does not report it.

### Changed

- Answers cite code as permalinks at the commit the agent read, and the
  footer names that commit, so a line number in an old comment still points
  at the right line.
- Answers to a question have a ceiling, 250 words, and come in short
  paragraphs with the answer on the first line.
- The example workflow's `if:` (`examples/fx.yml`, the README) catches
  `/fx` at the start of any line, not only the first, and on a private repo
  leaves the author check to the action: `author_association` skipped an org
  admin whose membership is private. Re-copy it, or make the same two edits.
- `/fx` on a closed issue or pull request gets a line or two, unless the
  comment asks for more. A closed thread usually wants "shipped in abc123",
  not a fresh investigation.
- The memory prompt keeps issue status and line numbers out of `MEMORY.md`:
  the first goes stale when the issue closes, the second with every commit.

### Fixed

- A run that fails before fx does anything, a bad key or a spent gateway
  budget, is red. It used to post fx's error line as the answer on a green
  run. The log now shows fx's own error instead of "Error field: none".
- The shell's allow rule never bound. fx keys it `bash`; the action wrote
  `shell`, so in `agent` and `answer` mode every command went to fx's auto
  reviewer, a billed call each that could also block it. Both keys are
  written now: `bash` for the allow, `shell` so read mode still hides the
  tool rather than refusing it after a wasted step.
- Two runs saving memory at once no longer lose one run's lines (#10). The
  save catches up with the branch and merges before it compacts, the merge
  keeps both sides, and compaction keeps the file's order instead of
  reversing it.
- The footer's cost covers the whole run when it mixes billing: a
  gateway-billed helper next to a BYOK model reported only the helper,
  about a tenth of the real figure. Each generation is priced on its own
  now. Part of #11; the cache split is still to come. When the gateway
  cannot say, the `≈` estimate prices cache reads at their own rate, which
  brought it from about 5× the real figure to under 2×.

- The pull request push no longer runs the repository's own git hooks. A
  pre-push hook wired through `core.hooksPath` ran the repo's full check under
  the runner's Node and refused the push. The agent runs the checks before it
  asks for a pull request, and CI runs them again on it.
- When the agent asked for a pull request and none opened, the comment says
  so above the answer. It used to post the agent's "shipped as a draft PR"
  with nothing shipped.

### Security

- `MEMORY.md` is scrubbed for secrets before every push and after every
  fetch, like the answer and the session (#15). It was the one published
  path that skipped `redact.py`. Nothing was found on this repo's own
  memory branch, all 23 commits scanned.

## [1.1.0] - 2026-09-16

The agent decides. `/fx pr` is gone as a phrase: a run in `agent` mode, the
default, or in `answer` mode is the same agent with a shell, and in `agent`
mode it opens a draft pull request when it judges a request is one it can do
well in a single run, or leaves a note saying what it would change and what a
stronger agent should pick up. `read` mode has no shell, as before.

**The default changed under every job, on every event.** In 1.0.0 an unset
`mode` was `auto`, which resolved to read unless the comment said `pr`, and
`shell` defaulted to off, so a workflow written from `action.yml` ran notes
and plain `/fx` questions with no shell; the shipped example set
`shell: true`, so a workflow copied from it already had one on every run. Now
an unset `mode` is `agent`: a shell, edits, and a draft pull request when the
agent decides one is warranted. New for everyone is that a plain request can
end in a pull request. New for a workflow that never set `shell` is the shell
itself, which can read the runner's environment, gateway key included. The
write-access check on the actor is unchanged, so who can reach a shell is who
could already run `/fx pr`. Set `mode: read` for a run with no shell, or
`mode: answer` for the shell with no pull request.

**This release removes inputs, and moves `@v1` across that.** By the rules in
`.claude/skills/release/SKILL.md` it is a MAJOR and would be 2.0.0. It ships
as 1.1.0 on purpose: the action is a week old, its first release two days
old, and still moving daily; the README, every example and the guide pin
`@main`, seven pins in all; `@v1` is offered, in this file's header and in
the guide, and nobody has taken it up, since every repository this action
runs in rides `@main`. Nobody is holding the promise this breaks. If you did
pin `@v1`, read Removed first: passing `shell` or `pr_model`, or `mode: auto`
or `mode: write`, now fails the run on its first step and names the
replacement, before anything is billed.

### Changed

- **An unset `mode` is `agent`, on every event.** It was `auto`, which was
  read unless `pr` was typed. The paragraph above has the consequences.
- **One agent, and the pull request is its call.** Every `agent` or `answer`
  run has a shell and edits; `read` denies both. A question gets an answer;
  "fix this" or "add that" gets the change, tested, as a draft pull request
  when the agent judges it fits one run, and a note saying what it would
  change and what a stronger agent should pick up when it does not. The
  mechanics are the new `open-pr` skill: the agent writes `.agent-pr.md`,
  title then body, and the action does the branch, push and draft PR. No
  file, or an unchanged tree, and nothing opens. With `skills: false` the
  prompt states that contract itself instead of naming a skill that is not
  there. fx still never holds a GitHub token, and the `fx pr` drafting call
  is gone.
- **Each `/fx` comment gets its own reply**, keyed to the comment, rewritten
  when the comment is edited; the workflow needs
  `issue_comment: types: [created, edited]` for the edit half. An issue note
  still refreshes in place.
- **`examples/fx.yml` runs on `workflow_dispatch` too**, with an issue number
  and a prompt: a run by hand on any issue, without commenting. In this
  repository the workflow is `uses: ./`, so dispatching it from a branch is
  how a change to the action is tried before it lands; a copy that pins
  `@main` runs main's action whichever branch it is dispatched from.
- **`compare-models` works without a shell**, fetching the catalog with the
  web tool, and the dogfood run no longer copies the repo's own `skills/`
  onto itself.
- **Three modes, each one a step down**: `agent` ships, `answer` verifies and
  never opens anything, `read` only reads. Two capabilities come apart, a
  shell and a pull request, and three of the four combinations are worth
  having.
- **Two off switches for pull requests, at different levels.** `mode: answer`
  means the agent is never told to ship: it still makes the change, to find
  out whether it works, and reports what it found, but nothing is committed or
  opened. `contents: read` on the job means it cannot
  push whatever it decides: the work is discarded and the comment says so,
  instead of a red step under an answer that says "shipped". A repo that never
  wants a PR should set both.

### Removed

- Inputs `shell` and `pr_model`, and `mode` values `auto` and `write`. `mode`
  is now `agent` (default), `answer` or `read`. **If you ran `mode: read` with
  `shell: true`, use `mode: answer`**: that pair was the old scratch mode, and
  `mode: read` alone now denies the shell, so a note would keep its shape and
  quietly stop verifying anything. `read` stays the only mode that combines
  with `allowed_non_write_users` or `allowed_bots` on issue and PR events.
- **Passing any of them fails the run on its first step, with the migration in
  the error.** GitHub only warns on an input an action does not declare, and a
  warning on a green run is a line in a log nobody reads, so `shell` and
  `pr_model` are still declared purely to refuse them — including
  `shell: false`, whose migration is `mode: read` and not "drop the line".
  The declared stubs go for good in 2.0.0.
- `/fx pr` as the phrase that turned writing on. Nothing strips the word now:
  `/fx pr add X` still runs, and the agent reads the request as `pr add X`.

### Fixed

- **A comment that was never addressed to the agent is a skip, not a red X.**
  The workflow's `if:` is a substring test and the action's trigger match is a
  whole word outside quoted lines, so the two can disagree and a correct
  workflow lands in the gap — a comment merely mentioning a path like
  `.github/fx/issue.md` was enough. Every failed run this action ever had on
  its own repo, three of three, was that. It now warns, says how to tighten
  the gate, and posts nothing. The shipped examples use the tighter gate:
  `startsWith(body, '/fx') || contains(body, ' /fx')`.
- **The push refuses to target the default branch.** It never did — the branch
  name is built here — but that was an emergent property rather than an
  asserted one, and a private repo on the free plan cannot have branch
  protection to fall back on: GitHub answers 403 to both the
  branch-protection and the ruleset APIs. Several of this action's consumers
  are in that position and one deploys its default branch on push.
- **A bot listed in `allowed_bots` no longer counts as write access on a
  `schedule` or `workflow_dispatch` run**, so it cannot write the memory
  branch that every later run reads. The memory half of that check hung off an
  event switch that waves through everything which is not an issue or PR
  event. A bot is still limited to `mode: read` only where its own text is the
  instruction, since a scheduled prompt comes from the workflow.
- Every write-mode prompt build had failed since 2026-09-11 on a broken
  heredoc line, so `/fx pr` went red at "Build the prompt" with no comment
  (#14). CI now builds the comment path in all three modes.
- A `read` run is now told that the instructions below it may name commands it
  cannot run, so a note says a claim is unverified rather than keeping the
  shape of one that checked (#16).
- The secret scrub on pull request text no longer depends on the drafting
  call succeeding, and a scrub that fails stops the push (#15, first two
  gaps).
- In 1.0.0 the `fx usage` ledger reads after a memory compaction and after
  opening a pull request ran inside steps that hold the job's token, so an fx
  process had `GH_TOKEN` in its environment. A ledger read runs no tools, but the
  rule is that no fx process holds one, and now none does.

## [1.0.0] - 2026-09-14

First release. An agent on your issues: open one and [fx](https://fx.sh)
reads the code and leaves a note; comment `/fx` with a question and it
answers; `/fx pr …` gets a draft pull request. It runs in your own runner,
with no app to install and no service in the middle.

Copy [`examples/fx.yml`](examples/fx.yml), add the `AI_GATEWAY_API_KEY`
secret, and for `/fx pr` switch on Settings → Actions → General → "Allow
GitHub Actions to create and approve pull requests".

**Pinning.** The examples say `@main` on purpose while this is young — a fix
reaches you the day it lands. Pin `@v1` if you would rather have the
compatibility promise: it moves to each `v1.x` as it ships, and this file says
what changed.

### Added

- **One job, three jobs' worth of behaviour.** The action tells a new issue
  from a `/fx` comment by the event, and a question from `/fx pr` by the word
  after the trigger, so the workflow does not have to. The note and the answer
  are keyed as separate comments on the same issue.
- **One comment per job**, found by a hidden marker and edited in place, with
  a footer: fx, model, tokens, cost in cents, seconds, run link, and earlier
  runs stacked with a total when a comment is rewritten. Under a BYOK key the
  gateway bills nothing and fx's ledger records zero, so the action looks up
  each generation on the gateway, sums the provider's real charge, and names
  the provider that served the run; a list-price estimate, marked `≈`, is the
  fallback.
- **`/fx` as the trigger**, a whole word anywhere in a comment, quoted lines
  skipped; `trigger` takes several phrases. `/fx pr …` is the only phrase that
  turns writing on, and it ends in a draft pull request carrying what fx
  changed, measured as a tree diff — minus its memory file and anything under
  `.github/workflows/`, which the workflow's token cannot push.
- **Two checks before anything runs**, and a no fails the run rather than
  skipping it: write access on issue and PR events, a human actor on every
  event. `allowed_non_write_users` and `allowed_bots` are the exceptions; on
  issue and PR events both are read mode only.
- **A built-in note prompt**, [`prompts/issue.md`](prompts/issue.md), used on
  issue events when the workflow gives no prompt of its own. It leaves a head
  start rather than a filled-in form: where this lives and what the code does
  there today, what is already here that you were about to rebuild, the
  question to settle before anyone starts — or the answer itself, when the
  issue turns out to be a question. `.github/fx/issue.md` in a repo replaces
  it whole. Facts about your repo go in `AGENTS.md`, which fx already holds in
  context and which the base block says may add to or adjust the task.
- **Three modes.** Read: the edit and shell tools are hidden by rule, so the
  model never spends a step discovering it cannot write. Scratch
  (`shell: true`): read plus a shell and edits that are thrown away, so the
  agent can run the tests or try a fix before it answers. Write (`pr`): the
  full tool set in the runner, and the workflow makes the branch, the commit
  and the draft PR.
- **Memory, on by default.** One `MEMORY.md` on an `agent-memory` branch,
  fetched before the run, edited by the agent with its ordinary file tools,
  pushed back after, three-way merged on a concurrent write, and compacted by
  one extra model call when it grows past `memory_lines`. Saved only from runs
  whose actor has write access: a run allowed through `allowed_non_write_users`,
  or a bot on an issue or PR event, reads it and cannot change it. A scheduled
  or manually dispatched run counts as the repo's own automation and can save.
  `memory_repo` gives an org one shared memory; delete the branch to forget.
- **Skills.** The action ships `skills/compare-models` and copies it, with a
  repo's `.github/fx/skills/`, into fx's skill directory on the runner — so a
  skill exists for this agent in this run and for nothing else.
- **The session as one HTML file** on the run, kept a week, including web
  searches with the exact date window and domain filter that were sent.
- **Inputs**: `prompt`, `prompt_file`, `model`, `pr_model`, `mode`, `shell`,
  `memory`, `memory_branch`, `memory_repo`, `memory_lines`, `skills`,
  `trigger`, `allowed_non_write_users`, `allowed_bots`, `branch_prefix`,
  `max_steps`, `effort`, `post`, `comment_key`, `issue_number`,
  `include_thread`, `include_diff`, `max_cost`, `github_token`,
  `session_artifact`, `working_directory`. Default model is
  `deepseek/deepseek-v4.1-flash`; `pr_model` puts write runs on a stronger one.
- **Outputs**: `response`, `cost`, `steps`, `comment_url`, `pr_url`,
  `session_id`.
- **No fx process holds a GitHub token.** The run that reads your issue has
  none; the two later fx calls — drafting the pull request text, and
  compacting the memory file — sit in steps that do hold one, and the token
  is stripped from their environment. Before any run that can write to disk,
  the action also fingerprints its own `action.yml` and `scripts/` per file,
  and a mismatch afterwards stops the pull request, memory and comment steps
  and names the file.
- **Untrusted text is fenced and stripped.** Hidden markup — HTML comments,
  zero-width characters, image alt text, hidden attributes — comes out of the
  thread, the diff and `issues.json` titles before the model sees them, and
  the action's instructions always sit above that block. Secrets are scrubbed
  from the answer, from fx's drafted pull request text before its title becomes
  a commit message, and from the session artifact. What the agent writes into a
  file is not scanned; the gateway key is budgeted for that reason.
- **A run that is misconfigured fails before it spends anything.** Settings fx
  cannot parse are dropped whole and silently by fx, so the mode, model, step
  limit and permission rules are read back and asserted before the model is
  called.
- **👀** on the trigger comment or issue while the run is going, taken off at
  the end.
- **Docs**: [`examples/fx.yml`](examples/fx.yml), the one file to copy, run by
  this repo on itself; five more examples;
  [`docs/guide.md`](docs/guide.md) for the rest; and
  [`docs/prior-art.md`](docs/prior-art.md) and
  [`docs/agent-memory.md`](docs/agent-memory.md) as the surveys behind the
  choices.

[Unreleased]: https://github.com/khalido/fx-agent-action/compare/v1.6.0...HEAD
[1.6.0]: https://github.com/khalido/fx-agent-action/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/khalido/fx-agent-action/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/khalido/fx-agent-action/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/khalido/fx-agent-action/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/khalido/fx-agent-action/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/khalido/fx-agent-action/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/khalido/fx-agent-action/releases/tag/v1.0.0
