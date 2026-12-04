#!/bin/bash
# Stop hook: when Claude finishes a turn that changed app code, test the change.
#   1. Type check:  npx tsc --noEmit -p .
#   2. Lint:        npx eslint app lib components proxy.ts
#   3. Browser smoke check on the dev server:
#      - If no server answers on port 3000, the hook starts `npm run dev`.
#        That server stays running after the session ends. Stop it by hand.
#      - GET /, /auth/login and /workspace must not fail (no 5xx, no timeout).
#        Signed out, /workspace only redirects to /auth/login, so this does
#        not render /workspace itself.
#      - headless Chrome renders /auth/login with its password field and no
#        Next.js error screen
#      Only signed-out pages are covered: signed-in pages still need a manual
#      check in the browser (CLAUDE.md, Workflow).
# Runs only when app files changed since the last passing run. On failure it
# blocks Claude from finishing (exit 2) and shows it the errors to fix; on the
# retry it reports to the user instead of blocking again, so it can't loop.
set -u
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0

input=$(cat)
# jq reads the hook input and writes the messages. Without it the loop guard
# can't work, so skip the checks instead of blocking.
command -v jq >/dev/null 2>&1 || exit 0
retry=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)

PATHS=(app lib components proxy.ts next.config.ts package.json package-lock.json tsconfig.json)
GIT_DIR=$(git rev-parse --git-dir 2>/dev/null) || exit 0
STATE="$GIT_DIR/claude-last-check"

# Fingerprint of the uncommitted app changes (tracked diffs + new files).
fingerprint=$( {
  git diff HEAD -- "${PATHS[@]}"
  git ls-files -o --exclude-standard -z -- "${PATHS[@]}" | xargs -0 cat 2>/dev/null
} | shasum | cut -d' ' -f1)
empty=$(printf '' | shasum | cut -d' ' -f1)
[ "$fingerprint" = "$empty" ] && exit 0                                  # no app changes
[ -f "$STATE" ] && [ "$(cat "$STATE")" = "$fingerprint" ] && exit 0      # already passed

fail=""
add_failure() { fail+=$'\n\n'"## $1"$'\n'"$2"; }

# 1-2. Type check and lint
if ! out=$(npx tsc --noEmit -p . 2>&1); then
  add_failure "Type check failed (npx tsc --noEmit -p .)" "$(printf '%s' "$out" | head -40)"
fi
if ! out=$(npx eslint app lib components proxy.ts 2>&1); then
  add_failure "Lint failed (npx eslint app lib components proxy.ts)" "$(printf '%s' "$out" | head -40)"
fi

# 3. Browser smoke check
BASE="http://localhost:3000"
if ! curl -s -o /dev/null --max-time 5 "$BASE/auth/login"; then
  nohup npm run dev > "$GIT_DIR/claude-dev-server.log" 2>&1 &
  for _ in $(seq 1 60); do
    curl -s -o /dev/null --max-time 2 "$BASE/auth/login" && break
    sleep 1
  done
fi
for page in / /auth/login /workspace; do
  # 20 s for each page, so the whole hook stays inside its 300 s timeout.
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "$BASE$page")
  case "$code" in
    2??|3??) ;;
    000) add_failure "Browser check: GET $page got no response" "Is the dev server running? Log: $GIT_DIR/claude-dev-server.log" ;;
    *)   add_failure "Browser check: GET $page returned HTTP $code" "Open $BASE$page to see the error." ;;
  esac
done

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
note=""
if [ -x "$CHROME" ]; then
  profile=$(mktemp -d)
  dom=$("$CHROME" --headless --disable-gpu --user-data-dir="$profile" \
        --virtual-time-budget=5000 --dump-dom "$BASE/auth/login" 2>/dev/null)
  rm -rf "$profile"
  if grep -qE 'Unhandled Runtime Error|Build Error|Failed to compile|Application error' <<<"$dom"; then
    add_failure "Browser check: /auth/login shows a Next.js error screen" "Open $BASE/auth/login to see it."
  elif ! grep -q 'type="password"' <<<"$dom"; then
    add_failure "Browser check: /auth/login did not render its password field" "Open $BASE/auth/login to see what rendered."
  fi
else
  note=" (Chrome not found: page render skipped)"
fi

if [ -n "$fail" ]; then
  if [ "$retry" = "true" ]; then
    jq -n --arg m "Auto-test still failing after a fix attempt:$fail" '{systemMessage: $m}'
    exit 0
  fi
  printf 'Auto-test of this change failed. Fix these, then finish:%s\n' "$fail" >&2
  exit 2
fi

printf '%s' "$fingerprint" > "$STATE"
jq -n --arg m "Auto-test passed: type check, lint, browser smoke check (/, /auth/login, /workspace; signed-out pages only)$note." \
  '{systemMessage: $m}'
exit 0
