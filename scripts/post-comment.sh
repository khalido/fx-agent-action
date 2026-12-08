#!/usr/bin/env bash
# Put the answer on the issue as ONE comment, updating the last one this action
# wrote rather than stacking a new one under every run.
#
# The comment is found by a hidden HTML marker on its first line: invisible in
# rendered markdown, and unmistakable, so a re-run never edits a person's
# comment. GitHub keeps the edit history, so nothing is lost by overwriting.
#
# Runs under !cancelled(). A failed run is exactly when someone wants to be told
# why, and a red X with no comment is the worst outcome for a person who typed
# a command and walked away.
set -euo pipefail

# COMMENT_KEY keeps two fx jobs on one thread apart: an issue note and a /fx
# answer are different comments, each updated in place, not one overwriting
# the other. The marker is matched whole, so `fx-agent-action -->` never
# matches `fx-agent-action:note -->`.
# With no key, an issue event's comment is the note, and a comment event's
# answer is keyed to the comment that asked — so a thread reads as pairs:
# your question, fx's reply under it, your next question, its own reply. Edit
# a question (the workflow needs `types: [created, edited]`) and only that
# pair's reply is rewritten. One shared answer comment would have the second
# question silently overwrite the first answer, which is the wrong shape for
# a thread people actually converse in.
if [ -z "${COMMENT_KEY:-}" ]; then
  case "${GITHUB_EVENT_NAME:-}" in
    issues) COMMENT_KEY=note ;;
    *)
      # `.comment.id` for an issue or PR comment, `.review.id` for a review.
      # No payload (a manual dispatch, a test) falls back to one answer
      # comment, which is what this did before there were pairs.
      if [ -n "${GITHUB_EVENT_PATH:-}" ] && [ -f "${GITHUB_EVENT_PATH:-}" ]; then
        src_id=$(jq -r '.comment.id // .review.id // empty' "$GITHUB_EVENT_PATH" 2>/dev/null || true)
        [ -n "$src_id" ] && COMMENT_KEY="c$src_id"
      fi
      ;;
  esac
fi
# The key goes into a jq filter below; keep it to what action.yml promises.
if [ -n "${COMMENT_KEY:-}" ] && ! [[ "$COMMENT_KEY" =~ ^[A-Za-z0-9-]+$ ]]; then
  echo "::error::comment_key may contain letters, digits and dashes only (got '$COMMENT_KEY')" >&2
  exit 1
fi
MARKER="<!-- fx-agent-action${COMMENT_KEY:+:$COMMENT_KEY} -->"
LIMIT=60000   # GitHub rejects a comment body over 65,536 characters with a 422
body="$RUNNER_TEMP/fx-comment.md"
repo="${GITHUB_REPOSITORY}"
run_url="${GITHUB_SERVER_URL:-https://github.com}/$repo/actions/runs/${GITHUB_RUN_ID:-}"

# Ours is a comment whose body starts with the marker. Paginated because a long
# thread would otherwise hide it past the first page. The body comes back too:
# it carries the run ledger below.
existing=$(gh api "repos/$repo/issues/$ISSUE_NUMBER/comments" --paginate \
  --jq "[.[] | select((.body // \"\") | startswith(\"$MARKER\"))] | last // empty" 2>/dev/null || true)
existing_id=$(printf '%s' "$existing" | jq -r '.id // empty' 2>/dev/null || true)

# Quiet opt-out for automatic issue notes: when the agent had nothing
# non-obvious to add from the code, it replies `NO_COMMENT`. Skip posting
# noise on a fresh issue and leave a 👍 reaction so people see it was checked.
# If an earlier note comment already exists (e.g. after `issues: edited`),
# refresh it to one quiet line so a stale note is never left up. Never applies
# to explicit `/fx` comments: a person who asked gets a reply.
if [ "${GITHUB_EVENT_NAME:-}" = "issues" ] \
   && [ "${RUN_FAILED:-success}" != "failure" ] \
   && [ "${PR_OUTCOME:-}" != "failure" ] \
   && [ "${PR_UNPUSHED:-}" != "true" ] \
   && [ -z "${PR_URL:-}" ] \
   && [ -n "${RESPONSE_PATH:-}" ] && [ -s "${RESPONSE_PATH:-}" ]; then
  trimmed=$(tr -d '`\r\n' < "$RESPONSE_PATH" | sed -E 's/^[[:space:]*_]+//; s/[[:space:]*_.]+$//')
  if [ "$trimmed" = "NO_COMMENT" ]; then
    gh api -X POST "repos/$repo/issues/$ISSUE_NUMBER/reactions" -f content='+1' >/dev/null 2>&1 || true
    if [ -z "$existing_id" ]; then
      echo "Agent returned NO_COMMENT; skipped posting and reacted 👍 on #$ISSUE_NUMBER" >&2
      echo "url=" >> "$GITHUB_OUTPUT"
      exit 0
    fi
    RESPONSE_PATH="$RUNNER_TEMP/fx-quiet-refresh.md"
    printf 'Nothing further to add after the latest edit.\n' > "$RESPONSE_PATH"
    echo "Agent returned NO_COMMENT on edited #$ISSUE_NUMBER; refreshing existing note and reacting 👍" >&2
  fi
fi

# --- the run ledger -----------------------------------------------------------
# A comment that is rewritten on every edit would otherwise show only the last
# run's cost. So each run is appended to a hidden JSON line under the marker,
# capped at the last six, and the footer renders them: the newest in full, the
# earlier ones as one short line each, and a total. The script does the adding;
# the model is never asked to.
previous=$(printf '%s' "$existing" | jq -r '.body // ""' 2>/dev/null \
  | sed -n 's/^<!-- fx-runs \(.*\) -->$/\1/p' | head -n1)
[ -n "$previous" ] && printf '%s' "$previous" | jq -e 'type == "array"' >/dev/null 2>&1 || previous='[]'
this_run=$(jq -nc --arg m "${MODEL:-}" --arg c "${COST:-}" --arg s "${DURATION:-}" \
  --arg i "${IN_TOKENS:-}" --arg o "${OUT_TOKENS:-}" --arg u "$run_url" --arg mem "${MEMORY:-}" --arg est "${COST_ESTIMATED:-}" --arg p "${PROVIDERS:-}" --arg h "$(printf %.7s "${SHA:-}")" \
  '{m:$m, c:($c|tonumber? // null), s:($s|tonumber? // null), i:($i|tonumber? // null), o:($o|tonumber? // null), u:$u}
   + (if $mem == "updated" or $mem == "compacted" then {mem:$mem} else {} end)
   + (if $est == "true" then {est:true} else {} end)
   + (if $p != "" then {p:$p} else {} end)
   + (if $h != "" then {h:$h} else {} end)')
runs=$(printf '%s' "$previous" | jq -c --argjson r "$this_run" '. + [$r] | .[-6:]')

# Cents with one decimal; dollars from $1. Tokens in k from a thousand.
footer=$(printf '%s' "$runs" | jq -r '
  def cents: if . == null then "?" elif . >= 1 then "$" + (. * 100 | round / 100 | tostring) else ((. * 1000 | round) / 10 | tostring) + "¢" end;
  # ~ when the figure is a list-price estimate, which every run is since fx 0.0.14.
  def costof: (if .est == true then "~" else "" end) + (.c | cents);
  # who served it, from resolved_provider in fx ask --json; the quality varies by provider.
  def via: if (.p // "") != "" then " via " + .p else "" end;
  def k: if . == null then "?" elif . >= 1000 then ((. / 100 | round) / 10 | tostring) + "k" else tostring end;
  def secs: if . == null then "" else " · " + (tostring) + "s" end;
  # the commit the answer read, so its line numbers can be dated.
  def at: if (.h // "") != "" then " · at `" + .h + "`" else "" end;
  def mem: if .mem == "updated" then " · memory updated" elif .mem == "compacted" then " · memory compacted" else "" end;
  (.[-1]) as $n
  | ["[fx](https://fx.sh) `\($n.m)`\($n | via) · \($n.i | k) in / \($n.o | k) out · \($n | costof)\($n.s | secs)\($n | at)\($n | mem) · [run](\($n.u))"]
  + [ .[:-1] | reverse | .[] | "earlier · \(costof)\(.s | secs) · [run](\(.u))" ]
  + (if length > 1 then ["\(length) runs · \(if any(.[]; .est == true) then "~" else "" end)\([.[].c | select(. != null)] | add | cents) total"] else [] end)
  | .[]')

{
  printf '%s\n' "$MARKER"
  printf '<!-- fx-runs %s -->\n' "$runs"
  # Above the answer, because the answer was written before the push and
  # already says the change shipped.
  if [ "${PR_OUTCOME:-}" = "failure" ]; then
    printf '**No pull request was opened.** The agent asked for one, but pushing the branch or opening it failed; the [log](%s) says why, and the change below exists nowhere.\n\n' "$run_url"
  elif [ "${PR_UNPUSHED:-}" = "true" ]; then
    printf '**No pull request was opened.** The agent asked for one, but this job cannot push a branch, so the change below was not kept. Give the job `contents: write` if it should be able to.\n\n'
  fi
  if [ -n "${RESPONSE_PATH:-}" ] && [ -s "${RESPONSE_PATH:-}" ]; then
    # Defang @mentions on a copy before publishing so an agent answer never
    # accidentally pages GitHub users or teams (e.g. `@fx` or `@org/team`).
    clean_resp="$RUNNER_TEMP/fx-response-clean.md"
    cp "$RESPONSE_PATH" "$clean_resp"
    python3 "$(dirname "$0")/sanitize.py" --defang-mentions "$clean_resp"
    if [ "$(wc -c < "$clean_resp")" -gt "$LIMIT" ]; then
      head -c "$LIMIT" "$clean_resp"
      printf '\n\n*Answer truncated — the rest is in the [step summary](%s).*\n' "$run_url"
    else
      cat "$clean_resp"
    fi
  else
    printf 'The run failed before there was an answer. The [log](%s) says why.\n' "$run_url"
  fi
  [ -n "${PR_URL:-}" ] && printf '\n\nOpened %s — nobody has reviewed it yet.\n' "$PR_URL"
  [ "${RUN_FAILED:-success}" = "failure" ] && printf '\n\n*The run itself failed; the answer above may be partial.*\n'
  printf '\n\n---\n%s\n' "$footer"
} > "$body"

if [ -n "$existing_id" ]; then
  url=$(gh api -X PATCH "repos/$repo/issues/comments/$existing_id" \
    -F "body=@$body" --jq '.html_url')
  echo "Updated comment $existing_id (run $(printf '%s' "$runs" | jq length))" >&2
else
  url=$(gh api -X POST "repos/$repo/issues/$ISSUE_NUMBER/comments" \
    -F "body=@$body" --jq '.html_url')
  echo "Posted a new comment" >&2
fi

echo "url=$url" >> "$GITHUB_OUTPUT"
echo "$url" >&2
