{

  flake.actions-nix = {
    pre-commit.enable = true;
    defaultValues = {
      jobs = {
        timeout-minutes = 60;
        runs-on = "ubuntu-latest";
      };
    };
    workflows =

      let
        checkoutStep = {
          uses = "actions/checkout@v5";
        };
        installNixStep = {
          # uses = "DeterminateSystems/nix-installer-action@v9";
          uses = "cachix/install-nix-action@v31";
        };
        nixFlakeCheckNoBuildStep = {
          name = "Check flake";
          run = "nix -Lv flake check --no-build";
        };
        cachixStep = {
          uses = "cachix/cachix-action@v14";
          "with" = {
            authToken = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
            name = "nialov";
          };
          continue-on-error = true;
        };
        nixFastBuildStep = {
          name = "Evaluate and build checks faster";
          run = "GITHUB_STEP_SUMMARY=1 nix run .#nix-fast-build-ci";
        };
        generateAppTokenStep = {
          id = "app-token";
          uses = "actions/create-github-app-token@v2";
          "with" = {
            app-id = "\${{ secrets.APP_ID }}";
            private-key = "\${{ secrets.APP_PRIVATE_KEY }}";
          };
        };
        updateFlakeInputsStep = {
          uses = "mic92/update-flake-inputs@main";
          "with" = {
            github-token = "\${{ steps.app-token.outputs.token }}";
            auto-merge = false;
          };
        };

      in
      {
        ".github/workflows/main.yaml" = {

          jobs = {
            "nix-flake-check-no-build" = {
              steps = [
                checkoutStep
                installNixStep
                nixFlakeCheckNoBuildStep
              ];
            };
            "nix-fast-build" = {
              steps = [
                checkoutStep
                installNixStep
                cachixStep
                installNixStep
                nixFastBuildStep
              ];
            };
          };

        };
        ".github/workflows/update-flake-inputs.yaml" = {
          on = {
            schedule = [
              { cron = "0 2 1,15 * *"; }
            ];
            workflow_dispatch = { };
          };

          jobs = {
            "update-flake-inputs" = {
              permissions = {
                contents = "write";
                pull-requests = "write";
              };
              steps = [
                generateAppTokenStep
                (checkoutStep // { "with".token = "\${{ steps.app-token.outputs.token }}"; })
                cachixStep
                installNixStep
                updateFlakeInputsStep
              ];
            };
          };

        };
        ".github/workflows/nix-build.yaml" = {
          on = {
            workflow_dispatch.inputs.package = {
              description = "Nix package name to build (e.g., hello)";
              required = true;
            };
          };

          jobs = {
            "nix-build" = {
              steps = [
                checkoutStep
                cachixStep
                installNixStep
                {
                  name = "Build \${{ github.event.inputs.package }}";
                  run = "nix build .#\${{ github.event.inputs.package }}";
                }
              ];
            };
          };

        };

      };
  };
}
