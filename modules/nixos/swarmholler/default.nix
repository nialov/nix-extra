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
        verbose = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Log every request to the journal.";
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
        ];

        # The server, the CLI and the index builders all resolve indexes and
        # downloads through SWARMHOLLER_HOME.
        environment.sessionVariables.SWARMHOLLER_HOME = cfg.dataDir;
        environment.systemPackages = [ cfg.package ];

        systemd.services.swarmholler = {
          description = "Swarmholler book and paper search";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          serviceConfig = {
            User = "swarmholler";
            Group = "swarmholler";
            Environment = [ "SWARMHOLLER_HOME=${cfg.dataDir}" ];
            ExecStart = "${cfg.package}/bin/swarmholler --serve --port ${toString cfg.port}${lib.optionalString cfg.verbose " --verbose"}";
            Restart = "on-failure";
            RestartSec = 5;
            ReadWritePaths = [ cfg.dataDir ];
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateTmp = true;
            NoNewPrivileges = true;
          };
        };
      };
    };
}
