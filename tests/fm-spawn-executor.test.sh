#!/usr/bin/env bash
# Behavior tests for fm-spawn.sh --executor: the one-shot headless task kind.
#
# These drive the real fm-spawn through meta writing, branch creation, poll
# publication, and launch construction over a fake tmux pane and a real
# isolated git worktree, exactly like tests/fm-spawn-dispatch-profile.test.sh.
# The fake tmux captures the literal launch command, so the assertions pin the
# command firstmate would run without starting any real harness.
#   (a) meta fields, fm/<id> pre-created at the recorded base, the byte-static
#       poll published as the task's check, the pull-request body excluded from
#       git, no busy-state or hook wiring, and launch-brief.md as the brief verbatim
#   (b) the verified headless templates per adapter, with the shell-written exit
#       marker appended after every launch
#   (c) refusals: --mode, a second kind flag, a missing or malformed --issue, a
#       missing --yolo, --issue on a ship spawn, an adapter without a headless
#       form, a batch pair, and --relaunch --issue
#   (d) brief/spawn kind and issue agreement in both directions
#   (e) a raw launch command receives the encoded brief as its final argument
#   (f) the posture guard: a project whose standing posture is stricter than
#       direct-PR (no-mistakes, no-mistakes-prod-only, or unregistered) refuses
#       without --accept-direct-pr and records posture_consent=direct-PR with
#       it; a direct-PR project spawns silently; a registry entry the parser
#       refuses (a malformed forge binding) refuses the executor, consent or
#       not, and surfaces the parser's refusal. Every other case registers the
#       fixture project as direct-PR so the guard stays out of its way.
#   (g) a fresh spawn resets a stale fm/<id> left by an earlier partial
#       failure onto the freshened base, and refuses with git's own words
#       when another worktree holds that branch
#   (h) a foreman-onboarded project: intake refuses an issue without
#       ready-for-agent and a repository the captain does not own, exec:pro
#       requires launching on --pro, and a launch claims the issue in-progress;
#       a project without .foreman.local makes no gh call at all
set -u

# shellcheck source=tests/fixtures.sh
. "$(dirname "${BASH_SOURCE[0]}")/fixtures.sh"
# shellcheck source=/dev/null
. "$ROOT/bin/fm-backend.sh"
# shellcheck source=/dev/null
. "$ROOT/bin/fm-pr-lib.sh"
# shellcheck source=/dev/null
. "$ROOT/bin/fm-executor-lib.sh"

BRIEF_BIN="$ROOT/bin/fm-brief.sh"
POLL="$ROOT/bin/fm-executor-poll.sh"
TMP_ROOT=$(fm_test_tmproot fm-spawn-executor)
OPINPUT="'$ROOT/bin/fm-operational-input.sh' encode launch-brief"

make_case() {  # <name> -> echoes "<case>|<home>|<proj>|<wt>|<fakebin>|<launchlog>"
  local name=$1 case_dir home proj wt fakebin launchlog
  case_dir="$TMP_ROOT/$name"
  home="$case_dir/home"
  proj="$case_dir/project"
  wt="$case_dir/wt"
  launchlog="$case_dir/launch.log"
  fakebin=$(fm_test_make_spawn_fakebin "$case_dir/fake")
  cat > "$fakebin/timeout" <<'SH'
#!/usr/bin/env bash
shift
exec "$@"
SH
  chmod +x "$fakebin/timeout"
  # fm-spawn probes the resolved opencode for its major version, so a fixture
  # stub keeps the probe off any opencode installed on the host. It reports the
  # verified OpenCode 1 line unless a case sets FM_FAKE_OPENCODE_VERSION.
  cat > "$fakebin/opencode" <<'SH'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then
  printf '%s\n' "${FM_FAKE_OPENCODE_VERSION:-1.18.35}"
fi
exit 0
SH
  chmod +x "$fakebin/opencode"
  fm_test_spawn_home "$home"
  printf '%s\n' '- project [direct-PR] - fixture (added 2026-07-01)' > "$home/data/projects.md"
  fm_git_worktree "$proj" "$wt" "wt-$name"
  printf '%s\n' "$case_dir|$home|$proj|$wt|$fakebin|$launchlog"
}

read_case() {
  IFS='|' read -r _ HOME_DIR PROJ_DIR WT_DIR FAKEBIN_DIR LAUNCH_LOG <<EOF
$1
EOF
}

executor_brief() {  # <home> <id> <issue>
  FM_ROOT_OVERRIDE='' FM_HOME="$1" FM_DATA_OVERRIDE="$1/data" FM_STATE_OVERRIDE="$1/state" \
    "$BRIEF_BIN" "$2" project --executor --issue "$3" --verify 'make ci' >/dev/null
}

ship_brief() {  # <home> <id>
  fm_test_spawn_brief "$1" "$2"
}

run_spawn() {  # <home> <wt> <fakebin> <launchlog> <args...>
  local home=$1 wt=$2 fakebin=$3 launchlog=$4
  shift 4
  : > "$launchlog"
  CLAUDE_CONFIG_DIR='' FM_FAKE_LAUNCH_LOG="$launchlog" fm_test_run_spawn "$home" "$wt" "$fakebin" "$@"
}

launch_line() {  # <launchlog>
  fm_test_launch_unframe "$(cat "$1")"
}

# Execute both rendered Claude forms in a dirty pane, rather than inspecting
# template bytes. The account-store pin must survive the targeted scrub.
test_claude_launch_scrubs_child_markers() {
  local kind rec id out rc launch seen all_seen='' expected=''
  for kind in ship executor; do
    id="claude-env-$kind"
    rec=$(make_case "$id"); read_case "$rec"
    if [ "$kind" = executor ]; then
      executor_brief "$HOME_DIR" "$id" 9
      out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo off --harness claude); rc=$?
    else
      ship_brief "$HOME_DIR" "$id"
      out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --mode no-mistakes --yolo off --harness claude); rc=$?
    fi
    expect_code 0 "$rc" "$kind Claude spawn should succeed: $out"
    cat > "$FAKEBIN_DIR/claude" <<'SH'
#!/usr/bin/env bash
printf '%s|%s|%s\n' "${CLAUDE_CODE_CHILD_SESSION-unset}" "${CLAUDE_CODE_ENTRYPOINT-unset}" "${CLAUDE_CONFIG_DIR-unset}" > "$FM_CLAUDE_ENV_LOG"
printf '%s\n' "$@" > "$FM_CLAUDE_ARG_LOG"
SH
    chmod +x "$FAKEBIN_DIR/claude"
    launch=$(cat "$LAUNCH_LOG")
    fm_eval_launch "$launch" "$WT_DIR" "$FAKEBIN_DIR" \
      CLAUDE_CODE_CHILD_SESSION=child CLAUDE_CODE_ENTRYPOINT=cli CLAUDE_CONFIG_DIR="$HOME_DIR/account" \
      FM_CLAUDE_ENV_LOG="$HOME_DIR/env" FM_CLAUDE_ARG_LOG="$HOME_DIR/args" >/dev/null \
      || fail "$kind rendered launch did not execute"
    seen=$(cat "$HOME_DIR/env")
    printf '# %s Claude environment: %s\n' "$kind" "$seen"
    all_seen="$all_seen$kind:$seen;"
    expected="$expected$kind:unset|unset|$HOME_DIR/account;"
    if [ "$kind" = executor ]; then
      grep -qx -- '-p' "$HOME_DIR/args" || fail "executor must retain the print flag"
    else
      ! grep -qx -- '-p' "$HOME_DIR/args" || fail "interactive Claude must stay interactive"
    fi
  done
  assert_equals "$expected" "$all_seen" "both rendered Claude launch forms must scrub child markers and retain the account store"
  pass "both Claude forms scrub inherited child markers while preserving account selection"
}

test_executor_exit_marker_keeps_agent_status() {
  local setting rec id out rc actual
  for setting in absent enabled; do
    id=exec-status-$setting
    rec=$(make_case "status-$setting"); read_case "$rec"
    [ "$setting" = absent ] || : > "$HOME_DIR/config/launch-env-allowlist"
    cat > "$FAKEBIN_DIR/exit-probe" <<'SH'
#!/bin/sh
exit 37
SH
    chmod +x "$FAKEBIN_DIR/exit-probe"
    executor_brief "$HOME_DIR" "$id" 12
    out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" \
      --executor --issue 12 --yolo off --harness "$FAKEBIN_DIR/exit-probe run"); rc=$?
    expect_code 0 "$rc" "exit-status probe spawn should succeed ($setting): $out"
    fm_eval_launch "$(cat "$LAUNCH_LOG")" "$WT_DIR" "$FAKEBIN_DIR" >/dev/null 2>&1
    actual=$(cat "$HOME_DIR/state/$id.executor-exit")
    [ "$actual" = 37 ] || fail "executor marker must preserve agent exit 37 across OSC cleanup ($setting), got $actual"
  done
  pass "executor exit markers preserve the agent's failure across OSC cleanup and the cleared launch environment"
}

test_executor_spawn_records_meta_branch_and_poll() {
  local rec id out rc meta launch expected base exclude
  id=exec-spawn-a1
  rec=$(make_case meta); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode); rc=$?
  expect_code 0 "$rc" "executor spawn should succeed: $out"
  assert_contains "$out" "spawned $id harness=opencode kind=executor mode=direct-PR yolo=off issue=7" "success line names the kind, implied mode, yolo, and issue"
  meta="$HOME_DIR/state/$id.meta"
  assert_grep 'kind=executor' "$meta" "meta kind"
  assert_grep 'mode=direct-PR' "$meta" "meta records the implied direct-PR mode"
  assert_grep 'yolo=off' "$meta" "meta yolo"
  assert_grep 'issue=7' "$meta" "meta issue"
  assert_no_grep 'busy_gen=' "$meta" "an executor arms no busy-state contract"
  grep -q '^executor_launched=[0-9][0-9]*$' "$meta" || fail "meta must record the launch epoch"
  [ "$(git -C "$WT_DIR" branch --show-current)" = "fm/$id" ] || fail "fm/$id must be checked out before launch"
  base=$(git -C "$WT_DIR" rev-parse HEAD)
  assert_grep "executor_base=$base" "$meta" "meta records the branch base commit"
  cmp -s "$POLL" "$HOME_DIR/state/$id.check.sh" || fail "state/$id.check.sh must be a byte copy of the executor poll"
  [ "$(fm_pr_file_mode "$HOME_DIR/state/$id.check.sh")" = 600 ] || fail "the published poll must be private"
  fm_executor_poll_snapshot_capture "$HOME_DIR/state" "$id" "$POLL" || fail "the published poll must validate against the meta"
  exclude=$(git -C "$WT_DIR" rev-parse --git-path info/exclude)
  assert_grep '.fm-pr-body.md' "$exclude" "the pull-request body file is excluded from git"
  [ ! -e "$WT_DIR/.opencode/plugins/fm-busy-state.js" ] || fail "an executor must get no opencode busy plugin"
  cmp -s "$HOME_DIR/data/$id/brief.md" "$HOME_DIR/data/$id/launch-brief.md" \
    || fail "launch-brief.md must be the executor brief verbatim (no worker role or intent overlay)"
  launch=$(launch_line "$LAUNCH_LOG")
  expected="export COMPACT_ADVISER_DISABLE=1; export FM_TASK_INBOX='$HOME_DIR/state/$id.inbox'; $(fm_test_launch_git_prefix "$launch")export FM_HOME='$HOME_DIR'; env -u CURSOR_AGENT -u CURSOR_INVOKED_AS -u GEMINI_CLI OPENCODE_CONFIG_CONTENT='{\"permission\":{\"*\":\"allow\"}}' '$FAKEBIN_DIR/opencode' run \"\$($OPINPUT < '$HOME_DIR/data/$id/launch-brief.md')\"; (exit \"\$FM_EXECUTOR_COMMAND_EXIT\"); printf '%s\\n' \"\$?\" > '$HOME_DIR/state/$id.executor-exit'"
  [ "$launch" = "$expected" ] || fail "opencode executor launch mismatch"$'\n'"expected: $expected"$'\n'"actual:   $launch"
  pass "executor spawn: meta, pre-created branch at its base, published poll, excluded PR body, verbatim launch brief"
}

test_headless_templates_per_adapter() {
  local rec id out rc launch
  id=exec-tpl-b1
  rec=$(make_case claude); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 9
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo on --harness claude --model sonnet --effort high); rc=$?
  expect_code 0 "$rc" "claude executor spawn should succeed: $out"
  launch=$(launch_line "$LAUNCH_LOG")
  assert_contains "$launch" "claude -p --dangerously-skip-permissions --settings '{\"feedbackDrafts\":\"off\",\"attribution\":{\"commit\":\"\",\"pr\":\"\",\"sessionUrl\":false}}' --model 'sonnet' --effort 'high' --output-format text \"\$($OPINPUT < '$HOME_DIR/data/$id/launch-brief.md')\"" \
    "claude headless form: -p, the permission flag, attribution settings, model, effort, text output, brief last"
  assert_not_contains "$launch" '--append-system-prompt' "the one-shot form carries no interactive task channel"
  assert_contains "$launch" "; (exit \"\$FM_EXECUTOR_COMMAND_EXIT\"); printf '%s\\n' \"\$?\" > '$HOME_DIR/state/$id.executor-exit'" "the pane shell writes the exit marker"
  [ ! -e "$WT_DIR/.claude/settings.local.json" ] || fail "an executor must get no claude hook settings"
  assert_grep 'yolo=on' "$HOME_DIR/state/$id.meta" "yolo on is recorded"

  id=exec-tpl-b2
  rec=$(make_case codex); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 9
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo off --harness codex --model gpt-5 --effort high); rc=$?
  expect_code 0 "$rc" "codex executor spawn should succeed: $out"
  launch=$(launch_line "$LAUNCH_LOG")
  assert_contains "$launch" "codex exec --model 'gpt-5' -c 'model_reasoning_effort=\"high\"' --dangerously-bypass-approvals-and-sandbox --disable hooks \"\$($OPINPUT < '$HOME_DIR/data/$id/launch-brief.md')\"" \
    "codex headless form: exec, model, reasoning effort, bypass, hooks off, brief last"
  assert_not_contains "$launch" 'notify=' "the one-shot form carries no turn-end notify program"
  [ ! -e "$HOME_DIR/state/$id.turn-ended" ] || fail "no turn-end marker is armed"

  id=exec-tpl-b3
  rec=$(make_case opencode-model); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 9
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo off --harness opencode --model 'vendor/model' --effort high); rc=$?
  expect_code 0 "$rc" "opencode executor spawn with a model should succeed: $out"
  launch=$(launch_line "$LAUNCH_LOG")
  assert_contains "$launch" "'$FAKEBIN_DIR/opencode' run --model 'vendor/model' \"\$(" "opencode threads the model on the probed binary"
  assert_not_contains "$launch" 'high' "opencode omits the unmapped effort axis from the launch"
  assert_grep 'effort=high' "$HOME_DIR/state/$id.meta" "the omitted effort is still recorded"
  pass "headless templates: claude -p, codex exec, opencode run, each with the exit marker appended"
}

# config/crew-exclude-tools covers ship and scout workers only: an executor's
# verified headless forms carry no exclusion flag, so a list neither refuses a
# runtime that cannot hide tools nor changes a Claude executor's launch.
test_executor_ignores_worker_tool_exclusions() {
  local rec id out rc launch
  id=exec-excl-j1
  rec=$(make_case excl-codex); read_case "$rec"
  mkdir -p "$HOME_DIR/config"
  printf 'Workflow\nmcp__example\n' > "$HOME_DIR/config/crew-exclude-tools"
  executor_brief "$HOME_DIR" "$id" 9
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo off --harness codex); rc=$?
  expect_code 0 "$rc" "a codex executor must not be refused for a worker tool exclusion list: $out"
  assert_not_contains "$out" "crew-exclude-tools" "the exclusion list is not consulted for an executor"

  id=exec-excl-j2
  rec=$(make_case excl-claude); read_case "$rec"
  mkdir -p "$HOME_DIR/config"
  printf 'Workflow\n' > "$HOME_DIR/config/crew-exclude-tools"
  executor_brief "$HOME_DIR" "$id" 9
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 9 --yolo off --harness claude); rc=$?
  expect_code 0 "$rc" "a claude executor with an exclusion list should launch: $out"
  launch=$(launch_line "$LAUNCH_LOG")
  assert_contains "$launch" "claude -p " "the claude executor keeps its headless form"
  assert_not_contains "$launch" "--disallowedTools" "the headless form carries no exclusion flag"
  pass "worker tool exclusions leave executor launches unrefused and unchanged"
}

test_executor_refusals() {
  local rec id out rc
  id=exec-ref-c1
  rec=$(make_case refusals); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 3
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 3 --yolo off --closes 4 --harness opencode); rc=$?
  expect_code 1 "$rc" "an executor must not silently accept the ship-only linked issue"
  assert_contains "$out" '--closes applies only to ship spawns' "the linked issue refusal names its scope"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 3 --yolo off --mode direct-PR --harness opencode); rc=$?
  expect_code 1 "$rc" "--mode with --executor must refuse"
  assert_contains "$out" 'inherently direct-PR' "the mode refusal explains itself"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --scout --issue 3 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "--scout with --executor must refuse"
  assert_contains "$out" 'exactly one' "conflicting kind flags are named"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "a missing --issue must refuse"
  assert_contains "$out" 'require --issue' "the missing issue names the flag"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 0x1 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "a malformed --issue must refuse"
  assert_contains "$out" 'positive integer' "the malformed issue names the shape"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 3 --harness opencode); rc=$?
  expect_code 1 "$rc" "a missing --yolo must refuse"
  assert_contains "$out" 'require --yolo' "merge authority stays required"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 3 --yolo off --harness pi); rc=$?
  expect_code 1 "$rc" "an adapter without a headless form must refuse"
  assert_contains "$out" "harness 'pi' has no verified headless one-shot form" "the refusal names the adapter"
  assert_contains "$out" 'claude codex opencode' "the refusal names the verified set"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 3 --yolo off --harness cursor); rc=$?
  expect_code 1 "$rc" "cursor must refuse for --executor"
  assert_contains "$out" "harness 'cursor' has no verified headless" "the cursor refusal names the adapter"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id=$PROJ_DIR" --executor --issue 3 --yolo off --harness opencode); rc=$?
  [ "$rc" -ne 0 ] || fail "a batch pair with --executor must refuse"
  assert_contains "$out" 'batch dispatch does not support --executor' "batch refusal names the flag"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" --relaunch --issue 4 --harness opencode); rc=$?
  expect_code 1 "$rc" "--relaunch --issue must refuse"
  assert_contains "$out" "reuses the task's recorded issue" "relaunch keeps the recorded issue"
  [ ! -e "$HOME_DIR/state/$id.meta" ] || fail "a refused spawn must publish no record"
  [ "$(git -C "$WT_DIR" branch --show-current)" != "fm/$id" ] || fail "a refused spawn must create no branch"
  ship_brief "$HOME_DIR" ship-ref-c2
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" ship-ref-c2 "$PROJ_DIR" --mode direct-PR --yolo off --issue 3 --harness opencode); rc=$?
  expect_code 1 "$rc" "--issue on a ship spawn must refuse"
  assert_contains "$out" 'applies only to --executor' "the ship refusal names the executor flag"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" ship-ref-c2 "$PROJ_DIR" --mode direct-PR --yolo off --accept-direct-pr --harness opencode); rc=$?
  expect_code 1 "$rc" "--accept-direct-pr on a ship spawn must refuse"
  assert_contains "$out" '--accept-direct-pr applies only to --executor' "the ship refusal names the consent flag"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" --relaunch --accept-direct-pr --harness opencode); rc=$?
  expect_code 1 "$rc" "--relaunch --accept-direct-pr must refuse"
  assert_contains "$out" 'cannot be granted on a relaunch' "consent is never granted on a relaunch"
  pass "executor refusals: mode, kind conflicts, issue, yolo, non-headless adapters, batch, relaunch --issue"
}

# Postures and surfaces the executor's headless forms were never verified on
# refuse before any record or branch exists: a Codex posture other than bypass,
# a detected OpenCode 2, a backend whose pane shell is unverified, a registered
# forge other than none, and the ship-only --upstream-consent route.
test_executor_refuses_unverified_postures() {
  local rec id out rc mode
  id=exec-unv-g1
  rec=$(make_case unverified); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 5
  for mode in codex-approval-mode:approve-for-me codex-permission-mode:restricted; do
    printf '%s\n' "${mode#*:}" > "$HOME_DIR/config/${mode%%:*}"
    out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --harness codex); rc=$?
    expect_code 1 "$rc" "codex under ${mode%%:*}=${mode#*:} must refuse for --executor"
    assert_contains "$out" "verified bypass form of codex exec" "the codex refusal names the verified form"
    rm -f "$HOME_DIR/config/${mode%%:*}"
  done
  out=$(FM_FAKE_OPENCODE_VERSION=2.0.21 run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "opencode 2 must refuse for --executor"
  assert_contains "$out" "verified only on OpenCode 1" "the opencode refusal names the verified line"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --upstream-consent github.com/owner/repo --harness opencode); rc=$?
  expect_code 1 "$rc" "--upstream-consent must refuse for --executor"
  assert_contains "$out" "--upstream-consent applies only to ship spawns" "the consent refusal names the ship-only route"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --backend paseo --harness opencode); rc=$?
  expect_code 1 "$rc" "backend=paseo must refuse for --executor"
  assert_contains "$out" "backend=paseo does not support --executor" "the backend refusal names the backend"
  printf '%s\n' '- project [direct-PR forge=external] - fixture (added 2026-07-01)' > "$HOME_DIR/data/projects.md"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "a forge=external project must refuse for --executor"
  assert_contains "$out" "registered forge=external" "the forge refusal names the registered forge"
  [ ! -e "$HOME_DIR/state/$id.meta" ] || fail "a refused executor spawn must publish no record"
  [ "$(git -C "$WT_DIR" branch --show-current)" != "fm/$id" ] || fail "a refused executor spawn must create no branch"
  [ ! -s "$LAUNCH_LOG" ] || fail "a refused executor spawn must launch nothing: $(cat "$LAUNCH_LOG")"
  pass "executor refusals: unverified Codex posture, OpenCode 2, unverified backend, non-default forge, upstream consent"
}

test_brief_and_spawn_kind_agreement() {
  local rec out rc
  rec=$(make_case agreement); read_case "$rec"
  ship_brief "$HOME_DIR" exec-agree-d1
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" exec-agree-d1 "$PROJ_DIR" --executor --issue 5 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "a ship brief must refuse an executor spawn"
  assert_contains "$out" 'is not an executor brief' "the refusal names the missing contract"
  executor_brief "$HOME_DIR" ship-agree-d2 5
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" ship-agree-d2 "$PROJ_DIR" --mode direct-PR --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "an executor brief must refuse a ship spawn"
  assert_contains "$out" 'is an executor brief' "the refusal names the kind"
  assert_contains "$out" '--executor --issue 5' "the refusal names the correct spawn"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" ship-agree-d2 "$PROJ_DIR" --scout --harness opencode); rc=$?
  expect_code 1 "$rc" "an executor brief must refuse a scout spawn"
  executor_brief "$HOME_DIR" exec-agree-d3 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" exec-agree-d3 "$PROJ_DIR" --executor --issue 8 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "an issue mismatch must refuse"
  assert_contains "$out" 'issue mismatch' "the refusal names the mismatch"
  assert_contains "$out" 'closes issue #7' "the refusal names the brief's issue"
  [ ! -e "$HOME_DIR/state/exec-agree-d3.meta" ] || fail "a refused spawn must publish no record"
  pass "brief and spawn agree on kind and issue in both directions"
}

test_raw_command_receives_brief_as_final_argument() {
  local rec id out rc launch
  id=exec-raw-e1
  rec=$(make_case raw); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 11
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 11 --yolo off --harness 'mytool run --fast'); rc=$?
  expect_code 0 "$rc" "a raw executor command should launch: $out"
  assert_contains "$out" "spawned $id harness=mytool kind=executor" "the raw command's basename is recorded"
  launch=$(launch_line "$LAUNCH_LOG")
  [ "$launch" = "export COMPACT_ADVISER_DISABLE=1; export FM_TASK_INBOX='$HOME_DIR/state/$id.inbox'; $(fm_test_launch_git_prefix "$launch")export FM_HOME='$HOME_DIR'; mytool run --fast \"\$($OPINPUT < '$HOME_DIR/data/$id/launch-brief.md')\"; (exit \"\$FM_EXECUTOR_COMMAND_EXIT\"); printf '%s\\n' \"\$?\" > '$HOME_DIR/state/$id.executor-exit'" ] \
    || fail "the raw command must receive the encoded brief as its final argument, got: $launch"
  id=exec-raw-e2
  rec=$(make_case raw-placed); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 11
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 11 --yolo off --harness 'mytool --brief __BRIEF__ run'); rc=$?
  expect_code 0 "$rc" "a raw command naming __BRIEF__ should launch: $out"
  launch=$(launch_line "$LAUNCH_LOG")
  [ "$launch" = "export COMPACT_ADVISER_DISABLE=1; export FM_TASK_INBOX='$HOME_DIR/state/$id.inbox'; $(fm_test_launch_git_prefix "$launch")export FM_HOME='$HOME_DIR'; mytool --brief '$HOME_DIR/data/$id/launch-brief.md' run; (exit \"\$FM_EXECUTOR_COMMAND_EXIT\"); printf '%s\\n' \"\$?\" > '$HOME_DIR/state/$id.executor-exit'" ] \
    || fail "a raw command that places __BRIEF__ itself must keep that placement, got: $launch"
  pass "a raw executor command receives the encoded brief last unless it places __BRIEF__ itself"
}

test_posture_guard() {
  local rec id out rc meta posture consent
  for posture in no-mistakes no-mistakes-prod-only unregistered; do
    id=exec-pos-$posture
    rec=$(make_case "posture-$posture"); read_case "$rec"
    if [ "$posture" = unregistered ]; then
      : > "$HOME_DIR/data/projects.md"
    else
      printf '%s\n' "- project [$posture] - fixture (added 2026-07-01)" > "$HOME_DIR/data/projects.md"
    fi
    executor_brief "$HOME_DIR" "$id" 2
    meta="$HOME_DIR/state/$id.meta"
    out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 2 --yolo off --harness opencode); rc=$?
    expect_code 1 "$rc" "an executor below a $posture posture must refuse without consent: $out"
    assert_contains "$out" "error: $id cannot launch: an executor delivers direct-PR, below the standing posture" "the refusal names the posture ($posture)"
    assert_contains "$out" "--accept-direct-pr" "the refusal names the consent flag ($posture)"
    [ ! -e "$meta" ] || fail "a refused spawn must publish no record ($posture)"
    [ -z "$(cat "$LAUNCH_LOG")" ] || fail "a refused spawn must launch nothing ($posture)"
    out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 2 --yolo off --accept-direct-pr --harness opencode); rc=$?
    expect_code 0 "$rc" "captain consent lets the executor launch ($posture): $out"
    assert_contains "$out" "notice: $id is an executor (mode=direct-PR) while the standing posture for project is" "the consented deviation is still announced ($posture)"
    assert_grep 'posture_consent=direct-PR' "$meta" "the consent is recorded ($posture)"
  done
  id=exec-pos-direct
  rec=$(make_case posture-direct); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 2
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 2 --yolo off --harness opencode); rc=$?
  expect_code 0 "$rc" "a direct-PR project spawns cleanly: $out"
  assert_not_contains "$out" 'notice:' "no notice when the standing posture is already direct-PR"
  assert_no_grep 'posture_consent=' "$HOME_DIR/state/$id.meta" "no consent is recorded where none was needed"
  id=exec-pos-malformed
  rec=$(make_case posture-malformed); read_case "$rec"
  printf '%s\n' '- project [no-mistakes forge=gerit] - fixture (added 2026-07-01)' > "$HOME_DIR/data/projects.md"
  executor_brief "$HOME_DIR" "$id" 2
  meta="$HOME_DIR/state/$id.meta"
  for consent in "" --accept-direct-pr; do
    out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 2 --yolo off $consent --harness opencode); rc=$?
    expect_code 1 "$rc" "an unresolvable posture must refuse the executor (${consent:-no consent}): $out"
    assert_contains "$out" 'refused: unknown forge "gerit"' "the parser's own refusal is surfaced (${consent:-no consent})"
    assert_contains "$out" "error: $id cannot launch: the registry entry for project does not resolve to a delivery posture" "the spawn names the unresolved posture (${consent:-no consent})"
    [ ! -e "$meta" ] || fail "an unresolved posture must publish no record (${consent:-no consent})"
    [ -z "$(cat "$LAUNCH_LOG")" ] || fail "an unresolved posture must launch nothing (${consent:-no consent})"
  done
  pass "an executor below a stricter standing posture refuses without --accept-direct-pr and records the consent with it"
}

test_stale_branch_retry_and_held_branch_refusal() {
  local rec id out rc stale base meta holder
  id=exec-stale-g1
  rec=$(make_case stale); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 5
  stale=$(git -C "$PROJ_DIR" -c user.name='Firstmate Tests' -c user.email='tests@example.invalid' \
    commit-tree -p HEAD -m 'stale earlier spawn' "$(git -C "$PROJ_DIR" rev-parse 'HEAD^{tree}')") \
    || fail "could not mint the stale commit"
  git -C "$PROJ_DIR" branch "fm/$id" "$stale" || fail "could not pre-create the stale fm/$id"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 5 --yolo off --harness opencode); rc=$?
  expect_code 0 "$rc" "a fresh spawn must reset a stale fm/<id> instead of failing: $out"
  [ "$(git -C "$WT_DIR" branch --show-current)" = "fm/$id" ] || fail "fm/$id must be checked out after the retry"
  base=$(git -C "$PROJ_DIR" rev-parse origin/HEAD 2>/dev/null || git -C "$PROJ_DIR" rev-parse HEAD)
  [ "$(git -C "$WT_DIR" rev-parse HEAD)" = "$base" ] || fail "the reset branch must sit on the freshened base, not the stale commit"
  [ "$(git -C "$WT_DIR" rev-parse HEAD)" != "$stale" ] || fail "the stale commit must not survive the retry"
  meta="$HOME_DIR/state/$id.meta"
  assert_grep "executor_base=$base" "$meta" "meta records the freshened base as the branch base"

  id=exec-held-g2
  rec=$(make_case held); read_case "$rec"
  executor_brief "$HOME_DIR" "$id" 6
  holder="$TMP_ROOT/held/holder"
  git -C "$PROJ_DIR" worktree add --quiet -b "fm/$id" "$holder"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 6 --yolo off --harness opencode 2>&1); rc=$?
  expect_code 1 "$rc" "a branch another worktree holds must refuse the spawn: $out"
  assert_contains "$out" "could not create the executor branch fm/$id" "the refusal names the branch"
  assert_contains "$out" "$holder" "the refusal carries git's own reason naming the holding worktree"
  [ ! -e "$HOME_DIR/state/$id.meta" ] || fail "a refused spawn must publish no meta"
  pass "a stale fm/<id> is reset onto the freshened base on retry; a held branch refuses with git's reason"
}


# A foreman-onboarded project: .foreman.local at the project root and a fake gh
# that names the account and repository, serves the issue's labels, and logs
# every call. Labels come from <case>/labels, one per line.
onboard_case() {  # <case-record> <labels> [owner]
  local owner=${3:-captain}
  read_case "$1"
  local case_dir=${HOME_DIR%/home}
  printf 'FOREMAN_VERIFY_CMD="make ci"\n' > "$PROJ_DIR/.foreman.local"
  printf '%s\n' "$2" > "$case_dir/labels"
  cat > "$FAKEBIN_DIR/gh" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> '$case_dir/gh.log'
case " \$* " in
  *" api user "*) echo captain ;;
  *" repo view "*) echo '$owner/project' ;;
  *" issue view "*"--json labels"*) cat '$case_dir/labels' ;;
  *" issue edit "*) exit 0 ;;
  *) echo "fake gh: unexpected \$*" >&2; exit 1 ;;
esac
SH
  chmod +x "$FAKEBIN_DIR/gh"
}

test_foreman_intake_claims_a_ready_issue() {
  local rec id out rc case_dir
  id=exec-fm-h1
  rec=$(make_case fm-ready); read_case "$rec"; case_dir=${HOME_DIR%/home}
  onboard_case "$rec" $'bug\nready-for-agent'
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode); rc=$?
  expect_code 0 "$rc" "a ready issue on an owned onboarded repo spawns: $out"
  grep -qx 'issue edit 7 --add-label in-progress --remove-label ready-for-agent,needs-replan' "$case_dir/gh.log" \
    || fail "the launch must claim the issue in-progress: $(cat "$case_dir/gh.log")"
  pass "foreman intake: a ready-for-agent issue launches and is claimed in-progress"
}

test_foreman_intake_refuses_unpromoted_and_foreign() {
  local rec id out rc case_dir
  id=exec-fm-h2
  rec=$(make_case fm-unready); read_case "$rec"; case_dir=${HOME_DIR%/home}
  onboard_case "$rec" $'bug\nscoped'
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "an issue without ready-for-agent must be refused"
  assert_contains "$out" "does not carry 'ready-for-agent'" "the refusal names the missing label"
  [ ! -s "$LAUNCH_LOG" ] || fail "a refused intake must launch nothing"
  [ ! -e "$HOME_DIR/state/$id.meta" ] || fail "a refused intake must write no task record"
  ! grep -q 'issue edit' "$case_dir/gh.log" || fail "a refused intake must write no label"

  id=exec-fm-h3
  rec=$(make_case fm-foreign); read_case "$rec"; case_dir=${HOME_DIR%/home}
  onboard_case "$rec" 'ready-for-agent' someorg
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode); rc=$?
  expect_code 1 "$rc" "a repository the captain does not own must be refused"
  assert_contains "$out" 'someorg/project is not owned by captain' "the refusal names the owner"
  ! grep -q 'issue edit' "$case_dir/gh.log" || fail "no label write may reach a foreign repository"
  pass "foreman intake refuses an unpromoted issue and a repository the captain does not own"
}

test_foreman_exec_pro_requires_the_pro_profile() {
  local rec id out rc meta
  id=exec-fm-h4
  rec=$(make_case fm-pro); read_case "$rec"
  onboard_case "$rec" $'ready-for-agent\nexec:pro'
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode --model deepseek/deepseek-flash); rc=$?
  expect_code 1 "$rc" "exec:pro without --pro must be refused"
  assert_contains "$out" "carries 'exec:pro'; pass --pro" "the refusal asks for the pro profile"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode --model deepseek/deepseek-flash --pro opencode:deepseek/deepseek-v4-pro); rc=$?
  expect_code 1 "$rc" "exec:pro launched off its pro profile must be refused"
  assert_contains "$out" 'pass --harness opencode --model deepseek/deepseek-v4-pro' "the refusal names the exact pro flags"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode --model deepseek/deepseek-v4-pro --pro opencode:deepseek/deepseek-v4-pro); rc=$?
  expect_code 0 "$rc" "exec:pro on its pro profile spawns: $out"
  meta="$HOME_DIR/state/$id.meta"
  assert_grep 'executor_pro=opencode:deepseek/deepseek-v4-pro' "$meta" "the pro profile is recorded for relaunch"
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" exec-fm-h5 "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode --pro opencode); rc=$?
  expect_code 1 "$rc" "a malformed --pro must be refused"
  pass "an exec:pro issue launches only on the --pro profile, which the task records"
}

test_plain_project_makes_no_gh_call() {
  local rec id out rc case_dir
  id=exec-fm-h6
  rec=$(make_case fm-plain); read_case "$rec"; case_dir=${HOME_DIR%/home}
  cat > "$FAKEBIN_DIR/gh" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> '$case_dir/gh.log'
exit 1
SH
  chmod +x "$FAKEBIN_DIR/gh"
  executor_brief "$HOME_DIR" "$id" 7
  out=$(run_spawn "$HOME_DIR" "$WT_DIR" "$FAKEBIN_DIR" "$LAUNCH_LOG" "$id" "$PROJ_DIR" --executor --issue 7 --yolo off --harness opencode); rc=$?
  expect_code 0 "$rc" "a project without .foreman.local keeps the plain lane: $out"
  [ ! -e "$case_dir/gh.log" ] || fail "a plain project must make no gh call: $(cat "$case_dir/gh.log")"
  pass "a project with no .foreman.local runs the plain executor lane with no label traffic"
}

test_claude_launch_scrubs_child_markers
test_executor_exit_marker_keeps_agent_status
test_executor_spawn_records_meta_branch_and_poll
test_headless_templates_per_adapter
test_executor_ignores_worker_tool_exclusions
test_executor_refusals
test_executor_refuses_unverified_postures
test_brief_and_spawn_kind_agreement
test_raw_command_receives_brief_as_final_argument
test_posture_guard
test_stale_branch_retry_and_held_branch_refusal
test_foreman_intake_claims_a_ready_issue
test_foreman_intake_refuses_unpromoted_and_foreign
test_foreman_exec_pro_requires_the_pro_profile
test_plain_project_makes_no_gh_call
