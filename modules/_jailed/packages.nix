{
  inputs,
  lib,
  llmAgents,
  pkgs,
}:

let
  jail = inputs.jail-nix.lib.extend {
    inherit pkgs;
    basePermissions =
      combinators: with combinators; [
        base
        fake-passwd
      ];
  };
  python3Env = pkgs.python3.withPackages (
    p: lib.attrValues { inherit (p) jupytext markitdown requests; }
  );
  workmux = pkgs.rustPlatform.buildRustPackage {
    pname = "workmux";
    version = "0.1.285";
    src = inputs.workmux-src;
    cargoHash = "sha256-9Cxi3sKk0zcA9AmjgyIHbZm/lBI2jzR+6SlKxttetsk=";
    doCheck = false;
    meta = {
      description = "Git worktrees and tmux windows for parallel development";
      homepage = "https://github.com/raine/workmux";
      license = lib.licenses.mit;
      mainProgram = "workmux";
      platforms = lib.platforms.all;
    };
  };
  pi = llmAgents.pi;
  backlogMd = llmAgents.backlog-md;
  workmuxStatusExtension = pkgs.writeText "workmux-status.ts" (
    builtins.readFile "${inputs.workmux-src}/resources/pi/extensions/workmux-status.ts"
  );
  teamWorkmuxSkill = pkgs.writeText "team-workmux-SKILL.md" ''
    ---
    name: workmux
    description: Coordinate trusted Pi workers in the shared jailed team runtime.
    ---

    # Team workmux workflow

    Run workmux only inside the team jail. Backlog.md is authoritative; assign tasks there before dispatch. Create a self-contained brief under `.pi-team/briefs/<handle>.md`, then use `workmux add <handle> --base <commit> -b -P <brief>`. Workers must not edit canonical Backlog tasks, merge, or remove their own worktrees. Read their reports under `.pi-team/reports/<handle>.md`, inspect commits and diffs, and integrate one reviewed branch at a time. Use `workmux status`, bounded `workmux wait`, `workmux capture`, and `workmux send`; never treat status alone as proof of tests or task completion. All workers share credentials, writable files, and control of the team tmux server; coordinate before touching another pane.
  '';

  gitWorktree =
    combinators:
    combinators.add-runtime ''
      common_dir="$(${pkgs.git}/bin/git rev-parse --git-common-dir 2>/dev/null)" || exit 0
      git_dir="$(${pkgs.git}/bin/git rev-parse --git-dir 2>/dev/null)" || exit 0
      common_abs="$(${pkgs.coreutils}/bin/realpath "$common_dir")"
      git_abs="$(${pkgs.coreutils}/bin/realpath "$git_dir")"
      if [ "$common_abs" != "$git_abs" ]; then
        main_worktree="$(${pkgs.coreutils}/bin/dirname "$common_abs")"
        RUNTIME_ARGS+=(--bind-try "$main_worktree" "$main_worktree")
      fi
    '';

  general =
    combinators: extraPkgs: extraCombinators:
    with combinators;
    [
      network
      (try-ro-bind "/mnt/wsl/resolv.conf" "/mnt/wsl/resolv.conf")
      open-urls-in-browser
      (set-env "LC_ALL" "C.UTF-8")
      (set-env "PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH" "${pkgs.chromium}/bin/chromium")
      (set-env "PLAYWRIGHT_CHROMIUM_NO_SANDBOX" "1")
      (add-pkg-deps (
        lib.attrValues {
          inherit (pkgs)
            bash
            chromium
            coreutils
            curl
            direnv
            eza
            file
            findutils
            fish
            fzf
            gawk
            git
            glibc
            gnugrep
            gnused
            nix
            nix-direnv
            nvim-nixvim
            parallel
            procps
            tmux
            wget
            which
            ;
          inherit (llmAgents) backlog-md pi;
          workmux = workmux;
          python3Env = python3Env;
        }
        ++ extraPkgs
      ))
      (gitWorktree combinators)
    ]
    ++ extraCombinators;

  piCombinators =
    extraPkgs: extraCombinators: combinators:
    general combinators extraPkgs extraCombinators
    ++ [
      combinators.mount-cwd
      (combinators.try-readwrite (combinators.noescape "~/.pi/agent/"))
      (combinators.try-readonly (combinators.noescape "~/.pi/agent/skills"))
      (combinators.try-readonly (combinators.noescape "~/.pi/agent/prompts"))
      (combinators.try-readonly (combinators.noescape "~/.pi/agent/extensions"))
    ];

  wrappedPi = pkgs.writeShellScriptBin "pi" ''
    export TMUX_TMPDIR="$PWD/.cache/tmux"
    mkdir -p "$TMUX_TMPDIR"
    exec ${pi}/bin/pi "$@"
  '';

  mkPi =
    extraPkgs: extraCombinators:
    (jail "pi" wrappedPi (piCombinators extraPkgs extraCombinators jail.combinators)).overrideAttrs
      (_: {
        preCheck = ''export SHELLCHECK_OPTS="-e SC2046"'';
      });

  mkPiNetworkIsolation =
    extraPkgs: extraCombinators:
    let
      bubblewrapPackage = pkgs.writeShellApplication {
        name = "bubblewrap-network-isolation";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.slirp4netns
        ];
        text = ''
          ${pkgs.rootlesskit}/bin/rootlesskit --copy-up /etc \
            --net=slirp4netns --disable-host-loopback \
            -- ${lib.getExe pkgs.bubblewrap} "$@"
        '';
      };
      isolatedJail = inputs.jail-nix.lib.extend {
        inherit pkgs bubblewrapPackage;
      };
    in
    (isolatedJail "pi-network-isolation" wrappedPi (
      piCombinators extraPkgs extraCombinators isolatedJail.combinators
    )).overrideAttrs
      (_: {
        preCheck = ''export SHELLCHECK_OPTS="-e SC2046"'';
      });

  mkPiTmp =
    name: pi:
    pkgs.writeShellApplication {
      inherit name;
      text = ''
        cd "$(mktemp -d)"
        exec ${lib.getExe pi} "$@"
      '';
    };

  teamPackages = [
    pi
    workmux
    backlogMd
    pkgs.tmux
    pkgs.git
    pkgs.coreutils
    pkgs.bash
  ];
  teamCombinators =
    combinators: extraPkgs: extraCombinators:
    (general combinators (teamPackages ++ extraPkgs) extraCombinators)
    ++ (with combinators; [
      mount-cwd
      (try-fwd-env "PI_TEAM_ROOT")
      (try-fwd-env "PI_TEAM_SOCKET")
      (try-fwd-env "PI_CODING_AGENT_DIR")
      (try-fwd-env "XDG_CONFIG_HOME")
      (try-fwd-env "XDG_STATE_HOME")
      (try-fwd-env "PI_TEAM_AGENT_SOURCE")
      (add-runtime ''
        if [ -n "''${PI_TEAM_AGENT_SOURCE:-}" ] && [ -d "$PI_TEAM_AGENT_SOURCE" ]; then
          RUNTIME_ARGS+=(--ro-bind "$PI_TEAM_AGENT_SOURCE" /team-personal-agent)
        fi
      '')
    ]);

  clientCombinators =
    combinators: with combinators; [
      (try-ro-bind "/nix/store" "/nix/store")
      (add-pkg-deps [ pkgs.tmux ])
      (try-fwd-env "PI_TEAM_SOCKET_DIR")
      (add-runtime ''
        if [ -n "''${PI_TEAM_SOCKET_DIR:-}" ]; then
          RUNTIME_ARGS+=(--bind "$PI_TEAM_SOCKET_DIR" /team-socket)
        fi
      '')
    ];

  mkTeam =
    {
      worktreeDir,
      extraConfig,
      piArgs,
    }:
    extraPkgs: extraCombinators:
    let
      workmuxConfig = (pkgs.formats.yaml { }).generate "workmux-team.yaml" (
        extraConfig
        // {
          mode = "session";
          worktree_dir = worktreeDir;
          agent = "pi";
          merge_keep = true;
          confirm_unmerged_removal = true;
          sandbox = {
            enabled = false;
          };
          panes = [
            {
              command = "<agent>";
              focus = true;
            }
          ];
        }
      );
      tmuxConfig = pkgs.writeText "pi-team-tmux.conf" ''
        set -g default-shell ${pkgs.bash}/bin/bash
        set -g update-environment ""
        set -s set-clipboard off
        set -g allow-passthrough off
        set -g remain-on-exit on
      '';
      teamProgram = pkgs.writeShellApplication {
        name = "pi-team-inner";
        runtimeInputs = [
          pkgs.bash
          pkgs.coreutils
          pkgs.git
          pkgs.tmux
          workmux
        ];
        text =
          builtins.replaceStrings
            [ "@WORKMUX_CONFIG@" "@TEAM_SKILL@" "@WORKMUX_EXTENSION@" "@TMUX_CONFIG@" "@PI@" "@PI_ARGS@" ]
            [
              (toString workmuxConfig)
              (toString teamWorkmuxSkill)
              (toString workmuxStatusExtension)
              (toString tmuxConfig)
              "${pi}/bin/pi"
              (lib.escapeShellArgs piArgs)
            ]
            (builtins.readFile ./pi-team-inner.bash);
      };
      jailedTeam = jail "pi-team-inner" teamProgram (
        teamCombinators jail.combinators extraPkgs extraCombinators
      );
    in
    pkgs.writeShellApplication {
      name = "pi-team";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.findutils
        pkgs.git
      ];
      text = builtins.replaceStrings [ "@JAILED_TEAM@" ] [ "${jailedTeam}/bin/pi-team-inner" ] (
        builtins.readFile ./pi-team.sh
      );
    };

  mkClient =
    let
      clientProgram = pkgs.writeShellApplication {
        name = "pi-team-client-inner";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.tmux
        ];
        text = ''
          test "$#" -ge 2 || { echo "usage: pi-team-client-inner <socket> <tmux-command> [arguments...]" >&2; exit 64; }
          socket="$1"
          shift
          unset TMUX TMUX_PANE
          cd "$HOME"
          exec ${pkgs.tmux}/bin/tmux -N -S "/team-socket/$socket" "$@"
        '';
      };
      jailedClient = jail "pi-team-client-inner" clientProgram (clientCombinators jail.combinators);
    in
    pkgs.writeShellApplication {
      name = "pi-team-client";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.findutils
      ];
      text = ''
        test "$#" -ge 2 || { echo "usage: pi-team-client <project-root> <tmux-command> [arguments...]" >&2; exit 64; }
        project="$(realpath -e -- "$1")"
        shift
        socket_dir="$project/.cache/tmux"
        socket="$socket_dir/team.sock"
        test ! -L "$project/.cache" && test -d "$socket_dir" && test ! -L "$socket_dir" || { echo "pi-team-client: invalid socket directory" >&2; exit 1; }
        test -S "$socket" && test ! -L "$socket" || { echo "pi-team-client: team socket missing or invalid" >&2; exit 1; }
        test "$(stat -c %u "$socket_dir")" = "$(id -u)" && test "$(stat -c %u "$socket")" = "$(id -u)" || { echo "pi-team-client: socket owner mismatch" >&2; exit 1; }
        socket_mode="$(stat -c %a "$socket")"
        (( (8#$socket_mode & 077) == 0 )) || { echo "pi-team-client: socket permissions must be private" >&2; exit 1; }
        mode="$(stat -c %a "$socket_dir")"
        (( (8#$mode & 077) == 0 )) || { echo "pi-team-client: socket directory permissions must be private" >&2; exit 1; }
        ((''${#socket} < 100)) || { echo "pi-team-client: socket path is too long" >&2; exit 1; }
        export PI_TEAM_SOCKET_DIR="$socket_dir"
        exec ${jailedClient}/bin/pi-team-client-inner "team.sock" "$@"
      '';
    };
in
{
  inherit
    backlogMd
    mkClient
    mkPi
    mkPiNetworkIsolation
    mkPiTmp
    mkTeam
    workmux
    workmuxStatusExtension
    ;
}
