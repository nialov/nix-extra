{ self, ... }:
{
  perSystem =
    {
      system,
      pkgs,
      lib,
      ...
    }:
    {
      packages = {
        inherit (pkgs)
          wsl-open-dynamic
          pretty-task
          bootstrapSecretsScript
          copier
          rstcheck
          pre-commit-hook-ensure-sops
          git-branch-clean
          allas-cli-utils
          swarmholler
          mosaic
          sync-git-tag-with-poetry
          resolve-version
          python311-with-c-tooling
          python312-with-c-tooling
          python313-with-c-tooling
          jupytext-nb-edit
          template-check
          nvim-nixvim

          gdal
          fhs
          fhs-no-ld
          nix-flake-remote-eval-and-build
          ;
        inherit (pkgs.python3Packages)
          doit-ext
          sphinxcontrib-mermaid
          sphinx-gallery
          # item-synchronizer
          powerlaw
          python-ternary
          mplstereonet
          pyvtk
          drillcore-transformations
          gempy
          gemgis
          gempy-plugins
          headroom-ai
          ;
      };
      checks = lib.filterAttrs (
        name: _:
        !(builtins.elem name [
          "nbstripout"
          "black-nb"
          "cogapp"
          "rstcheck"
          "check-added-large-files"
          "trim-trailing-whitespace"
          "detect-secrets"
          "sqlfluff-lint"
          "sqlfluff-fix"
          "ruff"
          "no-pushes-to-branch"
        ])
      ) self.packages.${system};
      legacyPackages = pkgs;
    };
}
