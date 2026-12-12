#!/usr/bin/env bash
# Native-agent lane: run a model in its own CLI (codex | cursor | agy) with write access to
# an empty folder, so it can create, run and fix the page itself.
#
#   ./native.sh codex  gpt-6-astra
#   ./native.sh cursor claude-opus-5-thinking-high
#   ./native.sh agy    gemini-4-neon-high
#   ./native.sh cursor grok-4.7-high -i   # interactive shell in the sandbox: drive the CLI yourself
#   ./native.sh codex  gpt-6-astra "list ~/_PROJECTS"   # other prompt: isolation probe, not a result
#
# The CLI runs in a bubblewrap sandbox: the filesystem is read-only, and projects, /tmp,
# personal folders, transcripts, every CLI's chat history and memory, browser profiles and
# credentials are hidden behind empty tmpfs mounts. The CLI's own state dir is replaced by a
# per-run copy holding only its login, config and bundled skills. The only workspace is
# /tmp/work (backed by native/<cli>/<model>/work). Logs land next to it.
#
# bwrap rather than `unshare -rm`: Ubuntu's AppArmor denies capabilities in unprivileged
# user namespaces to everything but a few profiled binaries. Its bwrap profile denies them
# to bwrap's children too, so a CLI's own sandbox cannot nest: each CLI runs with its own
# sandbox off and this one as the boundary (writes only in /tmp, network open).
set -euo pipefail

CLI=$1 MODEL=$2 ARG=${3:-}
HERE=$(cd "$(dirname "$0")" && pwd)
PROMPT=$(python3 -c "import sys; sys.path.insert(0, '$HERE'); import run; print(run.PROMPT)")
OUT=$HERE/native/$CLI/$MODEL
INTERACTIVE=
if [ "$ARG" = -i ]; then INTERACTIVE=1
elif [ -n "$ARG" ]; then PROMPT=$ARG OUT=$HERE/runs/probe/$CLI/$MODEL   # runs/ is gitignored
fi
STAGE=$HOME/.cat-native/$CLI-$MODEL          # outside every hidden path until masked
CLI_HOME=$STAGE.home                         # per-run copy of the CLI's state dir

rm -rf "$STAGE" "$CLI_HOME" && mkdir -p "$STAGE" "$OUT"

HIDE_DIRS=(
  "$HOME/.cat-native" "$HOME/_PROJECTS" "$HOME/roman" "$HOME/cli-proxy" "$HOME/.claude"
  "$HOME/Desktop" "$HOME/Documents" "$HOME/Downloads" "$HOME/Pictures" "$HOME/Videos" "$HOME/Music"
  "$HOME/.ssh" "$HOME/.aws" "$HOME/.azure" "$HOME/.gnupg" "$HOME/.docker" "$HOME/.config/gh"
  "$HOME/.vscode-server" "$HOME/.cursor-server" /mnt/c/Users   # Program Files stays: agents use Windows Chrome
  "$HOME/.codex" "$HOME/.cursor" "$HOME/.gemini" "$HOME/.copilot"
  # A visible browser profile would hand `google-chrome page.html` to the running browser.
  "$HOME/.config/google-chrome" "$HOME/.config/chromium" "$HOME/.mozilla" "$HOME/snap"
  "$HOME/.cache" "$HOME/.npm"                 # writable scratch instead of the real caches
)
HIDE_FILES=("$HOME"/.claude.json* "$HOME/.git-credentials" "$HOME/.bash_history" "$HOME/.lesshst")
# Bound back after the masks, in order: "src dst" read-write, "ro src dst" read-only.
BINDS=("ro $HOME/.cache/ms-playwright $HOME/.cache/ms-playwright")

case $CLI in
  codex)
    # Login, config, rules and bundled skills only: no sessions, history, memories or state DBs.
    mkdir -p "$CLI_HOME"
    for f in auth.json config.toml installation_id models_cache.json version.json rules skills plugins; do
      [ -e "$HOME/.codex/$f" ] && cp -a "$HOME/.codex/$f" "$CLI_HOME/"
    done
    BINDS+=("$CLI_HOME $HOME/.codex" "ro $HOME/.codex/packages $HOME/.codex/packages")
    RUN=(codex exec -m "$MODEL" -c model_reasoning_effort=high --sandbox danger-full-access
         -c approval_policy=never --skip-git-repo-check -C /tmp/work --json -o /tmp/work/.last-message.txt "$PROMPT") ;;
  cursor)
    # Without chats/projects/plans, and forced to HTTP/1: Cursor's HTTP/2 agent connection
    # fails ALPN inside a user namespace.
    rsync -a --exclude chats --exclude projects --exclude plans --exclude ai-tracking "$HOME/.cursor/" "$CLI_HOME/"
    python3 -c "
import json; f = '$CLI_HOME/cli-config.json'; d = json.load(open(f))
d.setdefault('network', {})['useHttp1ForAgent'] = True
json.dump(d, open(f, 'w'))"
    BINDS+=("$CLI_HOME $HOME/.cursor")
    RUN=(agent -p "$PROMPT" --model "$MODEL" --trust --force --sandbox disabled
         --output-format json) ;;
  agy)
    # Config, bundled skills and binaries only: no conversations, brain, summaries, implicit
    # memory or history. Effort is part of the model id and passed as a flag as well.
    A=antigravity-cli
    mkdir -p "$CLI_HOME/$A/cache"
    cp -a "$HOME/.gemini/config" "$CLI_HOME/"
    for f in bin builtin updater installation_id jetski_state.pbtxt last_check.timestamp settings.json; do
      [ -e "$HOME/.gemini/$A/$f" ] && cp -a "$HOME/.gemini/$A/$f" "$CLI_HOME/$A/"
    done
    for f in marketplaces default_project_id.txt nux_state.json onboarding.json; do
      [ -e "$HOME/.gemini/$A/cache/$f" ] && cp -a "$HOME/.gemini/$A/cache/$f" "$CLI_HOME/$A/cache/"
    done
    python3 -c "
import json; f = '$CLI_HOME/$A/settings.json'; d = json.load(open(f))
d['trustedWorkspaces'] = ['/tmp/work']; d.pop('permissions', None)
json.dump(d, open(f, 'w'))"
    BINDS+=("$CLI_HOME $HOME/.gemini" "$HOME/.config/antigravity $HOME/.config/antigravity")
    RUN=(agy -p "$PROMPT" --model "$MODEL" --effort high --dangerously-skip-permissions
         --output-format stream-json) ;;
  probe)  RUN=(sh -c 'id -u; pwd; ls -A /tmp /tmp/work ~/_PROJECTS ~/.claude ~/.codex ~/.cursor ~/.gemini ~/.ssh ~/.cat-native ~/Downloads ~/.cache; wc -c ~/.git-credentials ~/.claude.json; touch ~/x /tmp/work/x /tmp/x; ls /tmp/work /tmp') ;;
  *) echo "unknown cli: $CLI" >&2; exit 2 ;;
esac
[ -n "$INTERACTIVE" ] && RUN=(bash -i)

BWRAP=(bwrap --die-with-parent --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --bind "$STAGE" /tmp/work)
for d in "${HIDE_DIRS[@]}"; do [ -d "$d" ] && BWRAP+=(--tmpfs "$d"); done
for f in "${HIDE_FILES[@]}"; do [ -f "$f" ] && BWRAP+=(--ro-bind /dev/null "$f"); done
for b in "${BINDS[@]}"; do
  read -r -a p <<<"$b"
  if [ "${p[0]}" = ro ]; then [ -e "${p[1]}" ] && BWRAP+=(--ro-bind "${p[1]}" "${p[2]}")
  else BWRAP+=(--bind "${p[0]}" "${p[1]}"); fi
done
for v in "${!CLAUDE@}"; do BWRAP+=(--unsetenv "$v"); done   # when launched from a Claude Code session
BWRAP+=(--chdir /tmp/work)

start=$(date +%s.%N)
set +e
if [ -n "$INTERACTIVE" ]; then
  printf '\nSandbox: only /tmp/work (empty) and CLI logins are visible. Start the CLI, paste the\nprompt below, and `exit` when it is done; files left in /tmp/work become the result.\n\n%s\n\n' "$PROMPT"
  "${BWRAP[@]}" "${RUN[@]}"
else
  "${BWRAP[@]}" "${RUN[@]}" </dev/null >"$OUT/stdout.jsonl" 2>"$OUT/stderr.log"
fi
code=$?
set -e
secs=$(python3 -c "print(round($(date +%s.%N) - $start, 1))")

# A login the CLI refreshed during the run goes back to the real state dir.
if [ "$CLI" = codex ] && ! cmp -s "$CLI_HOME/auth.json" "$HOME/.codex/auth.json"; then
  cp -a "$CLI_HOME/auth.json" "$HOME/.codex/auth.json"
fi
rm -rf "$OUT/work" && cp -r "$STAGE" "$OUT/work" && rm -rf "$STAGE" "$CLI_HOME"
echo "$CLI $MODEL: exit $code, ${secs}s, files: $(cd "$OUT/work" && find . -type f ! -name '.last-message.txt' | tr '\n' ' ')"
echo "{\"exit\": $code, \"seconds\": $secs}" > "$OUT/run.json"
