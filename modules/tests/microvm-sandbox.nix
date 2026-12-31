{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      host = inputs.nixpkgs.lib.nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
          inputs.self.nixosModules.microvm-sandbox-host
          { services.microvmSandbox.enable = true; }
        ];
      };
      guest = inputs.nixpkgs.lib.nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        modules = [ inputs.self.nixosModules.microvm-sandbox ];
      };
      proxy = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.microvm-sandbox-proxy;
    in
    {
      checks.microvm-sandbox-eval =
        assert guest.config.microvm.declaredRunner != null;
        assert guest.config.microvm.writableStoreOverlay == "/nix/.rw-store";
        assert guest.config.microvm.cpu == "qemu64";
        assert guest.config.microvm.qemu.machine == "q35";
        assert guest.config.microvm.extraArgsScript != null;
        assert builtins.match ".*restrict=on.*" guest.config.microvm.extraArgsScript != null;
        assert
          builtins.match ".*guestfwd=tcp:10\\.0\\.2\\.2:3128-tcp:127\\.0\\.0\\.1:3128.*" guest.config.microvm.extraArgsScript
          != null;
        assert guest.config.fileSystems."/workspace".device == "workspace";
        assert host.config.services.squid.enable;
        assert proxy.name == "microvm-sandbox-proxy";
        assert host.config.services.squid.proxyAddress == "127.0.0.1";
        pkgs.runCommand "microvm-sandbox-eval" { } ''
          touch "$out"
        '';
    };
}
