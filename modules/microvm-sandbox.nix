{ inputs, ... }:
let
  proxyConfig = pidFile: ''
    acl localhost src 127.0.0.1/32 ::1
    acl SSL_ports port 443
    acl Safe_ports port 80 443
    acl CONNECT method CONNECT
    acl blocked_dst dst 0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24 192.0.2.0/24 192.31.196.0/24 192.52.193.0/24 192.88.99.0/24 192.168.0.0/16 192.175.48.0/24 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24 224.0.0.0/4 240.0.0.0/4 255.255.255.255/32 ::/128 ::1/128 ::ffff:0:0/96 64:ff9b::/96 64:ff9b:1::/48 2001::/23 2001:db8::/32 2002::/16 fc00::/7 fe80::/10 ff00::/8
    http_port 127.0.0.1:3128
    pid_filename ${pidFile}
    cache deny all
    cache_log stdio:/dev/stderr
    access_log stdio:/dev/stdout
    http_access deny !Safe_ports
    http_access deny CONNECT !SSL_ports
    http_access deny to_localhost
    http_access deny blocked_dst
    http_access allow localhost
    http_access deny all
  '';
  guestModule =
    {
      config,
      lib,
      ...
    }:
    {
      imports = [ inputs.microvm.nixosModules.microvm ];

      networking.hostName = lib.mkDefault "microvm-sandbox";
      networking.useDHCP = false;
      networking.useNetworkd = true;
      systemd.network.networks."10-qemu-user" = {
        matchConfig.Type = "ether";
        address = [ "10.0.2.15/24" ];
        networkConfig = {
          Gateway = "10.0.2.2";
          IPv6AcceptRA = false;
        };
      };

      microvm = {
        hypervisor = "qemu";
        qemu.machine = "q35";
        vcpu = 4;
        mem = 4096;
        # A fixed CPU model lets QEMU fall back to TCG when /dev/kvm is absent.
        cpu = "qemu64";
        storeOnDisk = true;
        writableStoreOverlay = "/nix/.rw-store";
        # The runtime workspace path is supplied by the launcher, not captured
        # in the Nix store. QEMU's restricted user network allows only guestfwd.
        extraArgsScript = ''
          set -eu
          : "''${MICROVM_SANDBOX_WORKSPACE:?launch with the microvm-sandbox command}"
          printf '%s\n' \
            '-fsdev' "local,id=fsws,path=$MICROVM_SANDBOX_WORKSPACE,security_model=none,readonly=off" \
            '-device' 'virtio-9p-pci,fsdev=fsws,mount_tag=workspace' \
            '-netdev' 'user,id=qemu,restrict=on,guestfwd=tcp:10.0.2.2:3128-tcp:127.0.0.1:3128' \
            '-device' 'virtio-net-pci,netdev=qemu,mac=02:00:00:01:01:01'
        '';
        volumes = [
          {
            image = "nix-store-overlay.img";
            mountPoint = config.microvm.writableStoreOverlay;
            size = 16384;
          }
          {
            image = "home.img";
            mountPoint = "/root";
            size = 8192;
          }
        ];
      };

      fileSystems."/workspace" = {
        device = "workspace";
        fsType = "9p";
        options = [
          "trans=virtio"
          "version=9p2000.L"
          "msize=65536"
          "access=client"
          "x-systemd.after=systemd-modules-load.service"
          "nofail"
        ];
      };

      services.getty.autologinUser = lib.mkDefault "root";
      environment.sessionVariables = {
        HTTP_PROXY = "http://10.0.2.2:3128";
        HTTPS_PROXY = "http://10.0.2.2:3128";
        http_proxy = "http://10.0.2.2:3128";
        https_proxy = "http://10.0.2.2:3128";
        NO_PROXY = "localhost,127.0.0.1,::1";
      };
      systemd.globalEnvironment = {
        HTTP_PROXY = "http://10.0.2.2:3128";
        HTTPS_PROXY = "http://10.0.2.2:3128";
        http_proxy = "http://10.0.2.2:3128";
        https_proxy = "http://10.0.2.2:3128";
        NO_PROXY = "localhost,127.0.0.1,::1";
      };

      nix.optimise.automatic = false;
      nix.settings = {
        auto-optimise-store = false;
        experimental-features = [
          "nix-command"
          "flakes"
        ];
      };
      system.stateVersion = lib.mkDefault "26.11";
    };
in
{
  flake.nixosModules.microvm-sandbox = guestModule;

  flake.nixosModules.microvm-sandbox-host =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.microvmSandbox;
    in
    {
      options.services.microvmSandbox.enable = lib.mkEnableOption "the microvm-sandbox launcher and egress proxy";

      config = lib.mkIf cfg.enable {
        environment.systemPackages = [
          inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.microvm-sandbox
        ];

        services.squid = {
          enable = true;
          proxyAddress = "127.0.0.1";
          proxyPort = 3128;
          configText = proxyConfig "/run/squid.pid";
        };
      };
    };

  perSystem =
    { pkgs, system, ... }:
    let
      guest = inputs.nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [ inputs.self.nixosModules.microvm-sandbox ];
      };
    in
    {
      packages.microvm-sandbox-proxy = pkgs.writeShellApplication {
        name = "microvm-sandbox-proxy";
        runtimeInputs = [ pkgs.squid ];
        text = ''
          config="$(mktemp)"
          trap 'rm -f "$config"' EXIT
          cat > "$config" <<'SQUID_CONFIG'
          ${proxyConfig "none"}
          SQUID_CONFIG
          exec squid --foreground -N -f "$config"
        '';
      };

      packages.microvm-sandbox = pkgs.writeShellApplication {
        name = "microvm-sandbox";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.util-linux
        ];
        text = ''
          state_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/microvm-sandbox"
          mkdir -p "$state_dir"
          chmod 700 "$state_dir"
          exec 9>"$state_dir/lock"
          if ! flock -n 9; then
            echo "microvm-sandbox: another VM is using the persistent disks" >&2
            exit 1
          fi

          run_dir="$(mktemp -d /tmp/microvm-sandbox.XXXXXX)"
          cleanup() {
            rm -rf "$run_dir"
          }
          trap cleanup EXIT
          ln -s "$(pwd -P)" "$run_dir/workspace"
          export MICROVM_SANDBOX_WORKSPACE="$run_dir/workspace"

          cd "$state_dir"
          exec ${guest.config.microvm.declaredRunner}/bin/microvm-run
        '';
      };
    };
}
