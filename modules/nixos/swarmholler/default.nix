{ self, ... }:
{
  flake.nixosModules.swarmholler =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.swarmholler;
      # Upstream resolves every database, cache and download path relative to
      # the directory the program lives in, so the read-only store copy is
      # staged into the state directory before start.
      stage = pkgs.writeShellScript "swarmholler-stage" ''
        set -eu
        dir=${lib.escapeShellArg cfg.dataDir}
        install -m755 -t "$dir" ${cfg.package}/share/swarmholler/swarmholler
        install -m644 -t "$dir" ${cfg.package}/share/swarmholler/*.py \
          ${cfg.package}/share/swarmholler/*.html \
          ${cfg.package}/share/swarmholler/*.json
      '';
    in
    {
      options.services.swarmholler = {
        enable = lib.mkEnableOption "Swarmholler book and paper search server";
        package = lib.mkOption {
          type = lib.types.package;
          default = self.packages.${pkgs.stdenv.hostPlatform.system}.swarmholler;
          description = "Swarmholler package to serve.";
        };
        port = lib.mkOption {
          type = lib.types.port;
          default = 8743;
          description = "Loopback port for the search UI and API.";
        };
        dataDir = lib.mkOption {
          type = lib.types.str;
          default = "/var/lib/swarmholler";
          description = ''
            Directory holding the SQLite indexes built by the Swarmholler
            scripts, plus downloads. Point this at a disk with room for the
            catalogs you import.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        users.users.swarmholler = {
          isSystemUser = true;
          group = "swarmholler";
        };
        users.groups.swarmholler = { };

        systemd.tmpfiles.rules = [
          "d ${cfg.dataDir} 0750 swarmholler swarmholler -"
          "d ${cfg.dataDir}/downloads 0750 swarmholler swarmholler -"
        ];

        systemd.services.swarmholler = {
          description = "Swarmholler book and paper search";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          path = cfg.package.passthru.runtimePath;
          serviceConfig = {
            User = "swarmholler";
            Group = "swarmholler";
            WorkingDirectory = cfg.dataDir;
            ExecStartPre = stage;
            ExecStart = "${cfg.dataDir}/swarmholler --serve --port ${toString cfg.port}";
            Restart = "on-failure";
            RestartSec = 5;
            ReadWritePaths = [ cfg.dataDir ];
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateTmp = true;
            NoNewPrivileges = true;
          };
        };

        # The store copy has no writable index next to it; the staged copy does.
        environment.systemPackages = [
          (pkgs.writeShellApplication {
            name = "swarmholler";
            runtimeInputs = cfg.package.passthru.runtimePath;
            text = ''exec ${cfg.dataDir}/swarmholler "$@"'';
          })
        ];
      };
    };
}
