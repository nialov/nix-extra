: "${PI_TEAM_ROOT:?pi-team: missing project root}"
: "${PI_TEAM_SOCKET:?pi-team: missing socket path}"
: "${PI_CODING_AGENT_DIR:?pi-team: missing Pi agent directory}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:?pi-team: missing config directory}"
export XDG_STATE_HOME="${XDG_STATE_HOME:?pi-team: missing state directory}"
export TMUX_TMPDIR="$PI_TEAM_ROOT/.cache/tmux"
if [ ! -e "$PI_CODING_AGENT_DIR/settings.json" ] && [ -d /team-personal-agent ]; then
  cp -a /team-personal-agent/. "$PI_CODING_AGENT_DIR/"
fi
if [ -L "$PI_CODING_AGENT_DIR/skills/workmux" ]; then
  rm "$PI_CODING_AGENT_DIR/skills/workmux"
fi
for path in "$PI_CODING_AGENT_DIR/extensions" "$PI_CODING_AGENT_DIR/skills" "$PI_CODING_AGENT_DIR/skills/workmux" "$XDG_CONFIG_HOME/workmux"; do
  test ! -L "$path" || {
    echo "pi-team: refusing symlinked agent/config path: $path" >&2
    exit 1
  }
done
mkdir -p "$PI_CODING_AGENT_DIR/extensions" "$PI_CODING_AGENT_DIR/skills/workmux" "$XDG_CONFIG_HOME/workmux" "$XDG_STATE_HOME"
install -m 600 @WORKMUX_CONFIG@ "$XDG_CONFIG_HOME/workmux/config.yaml"
rm -f "$PI_CODING_AGENT_DIR/skills/workmux/SKILL.md"
cp @TEAM_SKILL@ "$PI_CODING_AGENT_DIR/skills/workmux/SKILL.md"
rm -f "$PI_CODING_AGENT_DIR/extensions/workmux-status.ts"
ln -s @WORKMUX_EXTENSION@ "$PI_CODING_AGENT_DIR/extensions/workmux-status.ts"
cleanup() { tmux -N -S "$PI_TEAM_SOCKET" kill-server 2>/dev/null || true; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
unset TMUX TMUX_PANE
umask 077
if [ -e "$PI_TEAM_SOCKET" ] || [ -L "$PI_TEAM_SOCKET" ]; then
  echo "pi-team: refusing to adopt an existing team socket" >&2
  exit 1
fi
tmux -S "$PI_TEAM_SOCKET" -f @TMUX_CONFIG@ new-session -d -e PATH="$PATH" -s coordinator -c "$PI_TEAM_ROOT" @PI@ @PI_ARGS@ "$@"
tmux -S "$PI_TEAM_SOCKET" set-environment -g PATH "$PATH"
tmux -S "$PI_TEAM_SOCKET" attach-session -t coordinator
