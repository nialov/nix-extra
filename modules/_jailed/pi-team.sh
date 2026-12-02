#!/usr/bin/env bash

root="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "pi-team: run inside a Git repository" >&2
  exit 1
}
root="$(realpath -e -- "$root")"
git_dir="$(realpath -e -- "$(git -C "$root" rev-parse --absolute-git-dir)")"
common_dir="$(realpath -e -- "$(git -C "$root" rev-parse --path-format=absolute --git-common-dir)")"
case "$git_dir" in "$root"/*) ;; *)
  echo "pi-team: Git metadata must be inside the project" >&2
  exit 1
  ;;
esac
test "$git_dir" = "$common_dir" || {
  echo "pi-team: repository must be a main worktree" >&2
  exit 1
}
test ! -L "$root/.cache" || {
  echo "pi-team: .cache must not be a symlink" >&2
  exit 1
}
mkdir -p "$root/.cache"
cache="$root/.cache/tmux"
test ! -L "$cache" || {
  echo "pi-team: tmux cache must not be a symlink" >&2
  exit 1
}
mkdir -p "$cache"
chmod 700 "$cache"
lock="$cache/team.lock"
(
  umask 077
  mkdir "$lock"
) 2>/dev/null || {
  echo "pi-team: team lock exists; inspect the running team before removing it" >&2
  exit 1
}
cleanup() { rmdir "$lock"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
socket="$cache/team.sock"
test ! -e "$socket" && test ! -L "$socket" || {
  echo "pi-team: socket already exists; refusing to adopt it" >&2
  exit 1
}
export PI_TEAM_ROOT="$root" PI_TEAM_SOCKET="$socket"
export PI_CODING_AGENT_DIR="$root/.cache/pi-team/agent"
export PI_TEAM_AGENT_SOURCE="$HOME/.pi/agent"
export XDG_CONFIG_HOME="$root/.cache/pi-team/config"
export XDG_STATE_HOME="$root/.cache/pi-team/state"
team_data="$root/.cache/pi-team"
test ! -L "$team_data" || {
  echo "pi-team: team data directory must not be a symlink" >&2
  exit 1
}
mkdir -p "$team_data"
for path in "$PI_CODING_AGENT_DIR" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME"; do
  test ! -L "$path" || {
    echo "pi-team: team state paths must not be symlinks" >&2
    exit 1
  }
done
mkdir -p "$PI_CODING_AGENT_DIR" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME"
chmod 700 "$team_data" "$PI_CODING_AGENT_DIR" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME"
cd "$root" || exit
@JAILED_TEAM@ "$@"
