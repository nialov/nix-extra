{ inputs, ... }:

let
  homeManagerModule = import ./_jailed/home-manager.nix { inherit inputs; };
in
{
  imports = [ inputs.flake-parts.flakeModules.modules ];

  flake.modules.homeManager.module-jailed = homeManagerModule;
  flake.homeManagerModules.jailed = homeManagerModule;

  flake.overlays.jailed =
    final: prev:
    let
      llmAgents = inputs.llm-agents-nix.packages.${final.stdenv.hostPlatform.system};
      packages = import ./_jailed/packages.nix {
        inherit inputs llmAgents;
        lib = final.lib;
        pkgs = final;
      };
      pi = packages.mkPi [ ] [ ];
      piNetworkIsolation = packages.mkPiNetworkIsolation [ ] [ ];
    in
    {
      workmux = packages.workmux;
      backlog-md = packages.backlogMd;
      jailed = (prev.jailed or { }) // {
        inherit pi;
        pi-tmp = packages.mkPiTmp "pi-tmp" pi;
        pi-network-isolation = piNetworkIsolation;
        pi-network-isolation-tmp = packages.mkPiTmp "pi-network-isolation-tmp" piNetworkIsolation;
        pi-team = packages.mkTeam {
          worktreeDir = ".worktrees";
          extraConfig = { };
          piArgs = [ ];
        } [ ] [ ];
        pi-team-client = packages.mkClient;
      };
    };

  perSystem = { pkgs, ... }: {
    checks = {
      jailed-pi = pkgs.jailed.pi;
      jailed-pi-tmp = pkgs.jailed.pi-tmp;
      jailed-pi-network-isolation = pkgs.jailed.pi-network-isolation;
      jailed-pi-network-isolation-tmp = pkgs.jailed.pi-network-isolation-tmp;
      jailed-pi-team = pkgs.jailed.pi-team;
      jailed-pi-team-client = pkgs.jailed.pi-team-client;
    };
  };
}
