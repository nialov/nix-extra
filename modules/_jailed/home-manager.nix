{ inputs, ... }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.agents.jailed;
  packages = import ./packages.nix {
    inherit inputs lib pkgs;
    llmAgents = inputs.llm-agents-nix.packages.${pkgs.stdenv.hostPlatform.system};
  };
  pi = packages.mkPi cfg.extraPkgs cfg.extraCombinators;
  piNetworkIsolation = packages.mkPiNetworkIsolation cfg.extraPkgs cfg.extraCombinators;
  piTmp = packages.mkPiTmp "pi-tmp" pi;
  piNetworkIsolationTmp = packages.mkPiTmp "pi-network-isolation-tmp" piNetworkIsolation;
  piTeam = packages.mkTeam {
    worktreeDir = cfg.team.workmux.worktreeDir;
    extraConfig = cfg.team.workmux.extraConfig;
    piArgs = cfg.team.pi.extraArgs;
  } cfg.extraPkgs cfg.extraCombinators;
  piTeamClient = packages.mkClient;
in
{
  options.agents.jailed = {
    enable = lib.mkEnableOption "jailed coding agent wrappers";
    extraPkgs = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra packages available inside the jailed agents.";
    };
    extraCombinators = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
      description = "Extra jail.nix permissions applied to jailed agents.";
    };
    pi = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Jailed Pi.";
    };
    pi-tmp = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Jailed Pi launched from a temporary directory.";
    };
    pi-network-isolation = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Jailed Pi using rootlesskit network isolation.";
    };
    pi-network-isolation-tmp = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Network-isolated Pi launched from a temporary directory.";
    };
    team = {
      enable = lib.mkEnableOption "opt-in jailed Pi workmux team entrypoint";
      workmux = {
        mode = lib.mkOption {
          type = lib.types.enum [ "session" ];
          default = "session";
          description = "Workmux runs each worker in a dedicated tmux session.";
        };
        worktreeDir = lib.mkOption {
          type = lib.types.str;
          default = ".worktrees";
          description = "Worktree path relative to the team repository.";
        };
        extraConfig = lib.mkOption {
          type = lib.types.attrs;
          default = { };
          description = "Extra workmux config keys; security-sensitive sandbox settings are fixed.";
        };
      };
      pi = {
        extraArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Extra arguments passed to underlying Pi in the team.";
        };
      };
      launcher = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = "Team entrypoint.";
      };
      client = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = "Minimal jailed client for attaching to the team tmux server.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pi
      piTmp
      piNetworkIsolation
      piNetworkIsolationTmp
    ]
    ++ lib.optionals cfg.team.enable [
      piTeam
      piTeamClient
    ];
    agents.jailed = {
      inherit pi;
      pi-tmp = piTmp;
      pi-network-isolation = piNetworkIsolation;
      pi-network-isolation-tmp = piNetworkIsolationTmp;
      team.launcher = piTeam;
      team.client = piTeamClient;
    };
  };
}
