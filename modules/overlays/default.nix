{ inputs, ... }:
{
  flake.overlays.localOverlay =
    final: prev:

    let

      mkNixpkgsBase =
        { nixpkgs, system }:
        import nixpkgs {
          inherit system;
          overlays = [ inputs.self.overlays.default ];
          config = {
            allowUnfree = true;
          };
        };

      inherit (prev) lib;

      # TODO: Make releasePackageSet function

    in
    {
      unstablePackages = mkNixpkgsBase {
        inherit (prev.stdenv.hostPlatform) system;
        nixpkgs = inputs.nixpkgs-unstable;
      };
      # TODO: Generate more succinctly
      python311-with-c-tooling = prev.callPackage ././_custom-packages/python-with-c-tooling {
        python3ToWrap = prev.python311;
      };
      python312-with-c-tooling = prev.callPackage ././_custom-packages/python-with-c-tooling {
        python3ToWrap = prev.python312;
      };
      python313-with-c-tooling = prev.callPackage ././_custom-packages/python-with-c-tooling {
        python3ToWrap = prev.python313;
      };

      fhs-no-ld = final.fhs.override { ldLibraryEnv = false; };
      bootstrapSecretsScript = prev.writers.writeFishBin "bootstrap-secrets" ./_custom-packages/bootstrap-secrets.fish;
      git-branch-clean = prev.writers.writeFishBin "git-branch-clean" (
        let
          b = lib.getExe;
          gitExe = b prev.git;
          ripgrepExe = b prev.ripgrep;
          parallelExe = lib.getExe' prev.parallel "parallel";
        in
        lib.concatStringsSep " | "

          [
            "${gitExe} branch --merged"
            "string trim"
            "${ripgrepExe} --invert-match 'master'"
            "${parallelExe} '${gitExe} branch -d {}'"
          ]

      );

      # TODO: This needs to be upstreamed. After v1.2 release in main repo, pr in nixpkgs
      pre-commit-hook-ensure-sops = prev.pre-commit-hook-ensure-sops.overridePythonAttrs (prevAttrs: {

        src = prev.fetchFromGitHub {
          owner = "yuvipanda";
          repo = prevAttrs.pname;
          rev = "fb9c7108c6c62aaf05441daa97ace3f40e840ac3";
          hash = "sha256-CPCCNZBWzaeDfNMNI99ALzE02oM9Mfr4pyW2ag8dk7U=";
        };
        patches = [ ];
        nativeCheckInputs = with prev.python3Packages; [ pytest ];
        checkPhase = ''
          runHook preCheck
          pytest
          runHook postCheck
        '';

      });
      # Modify rstcheck to include sphinx as a buildInput
      rstcheck = prev.rstcheck.overrideAttrs (
        _: prevAttrs: {
          propagatedBuildInputs = prevAttrs.propagatedBuildInputs ++ [ prev.python3Packages.sphinx ];
        }
      );

      template-check = prev.writeShellApplication {
        name = "template-check";
        text = ''
          temp_dir="$(mktemp -d)"
          pushd "$temp_dir"
          nix flake new -t ${../..} . --refresh
          nix build .#devShells.x86_64-linux.default
        '';

      };

      gdal-mdb = prev.gdal.overrideAttrs (
        _: prevAttrs: {
          buildInputs = prevAttrs.buildInputs ++ [
            prev.mdbtools-unixodbc
            prev.unixODBC
          ];
        }
      );

      # Example from:
      # https://github.com/danth/stylix/blob/fbd7a2cc8c5f0d84a4493c71932af05ab2a35528/flake.nix#L158
      nix-fast-build-ci = prev.writeShellApplication {
        name = "nix-fast-build-ci";
        runtimeInputs = lib.attrValues { inherit (prev) nix nix-fast-build; };
        text =
          let
            buildCmd = lib.concatStringsSep " " [
              "nix-fast-build"
              "--eval-max-memory-size"
              "1024"
              "--eval-workers"
              ''"$cores"''
              "--no-link"
              "--no-nom"
              "--skip-cached"
              ''"$@"''
            ];
          in
          ''
            cores="$(nproc)"
            ${buildCmd}
          '';
      };

      pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
        (
          python-final: python-prev:
          let

            callPackagePython = python-final.callPackage;

          in

          {

            imageio =
              # TODO: 2 failing tests in imageio 2.37.2 check phase (2026-03-14):
              # Python 3.13 check failure; re-enable when nixpkgs updates or upstream fixes
              python-prev.imageio.overridePythonAttrs (_: {
                doCheck = false;
              });
          }
          // inputs.nixpkgs.lib.packagesFromDirectoryRecursive {
            callPackage = callPackagePython;
            directory = ./_python-packages;
          }
        )
      ];

      nvim-nixvim =

        let
          nixvim' = inputs.nixvim.legacyPackages."${prev.stdenv.hostPlatform.system}";

          # This function takes an attribute set of the form: {pkgs,
          # extraSpecialArgs, module}. The only required argument is module, being
          # a nixvim module. This gives access to the imports, options, config
          # variables, and using functions like {config, ...}: { ... }.
        in
        nixvim'.makeNixvimWithModule {
          module = ./_custom-packages/nvim-nixvim;
          pkgs = prev;
          extraSpecialArgs = { inherit inputs; };
        };

      vimPlugins = prev.lib.recursiveUpdate prev.vimPlugins {
        blink-cmp-tmux = prev.vimUtils.buildVimPlugin {
          name = "blink-cmp-tmux";
          src = inputs.blink-cmp-tmux-src;
        };
      };
      inherit inputs lib;

    }
    // (inputs.nixpkgs.lib.packagesFromDirectoryRecursive {
      inherit (prev) callPackage;
      directory = ./_packages;
    });
}
