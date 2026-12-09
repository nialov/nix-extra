{
  buildFHSEnv,
  lib,
  appimageTools,
  stdenv,
  ldLibraryEnv ? true,
  ...
}:

let

  base = appimageTools.defaultFhsEnvArgs;

  customConfig = {
    name = "fhs";

    targetPkgs =
      fhsPkgs:

      let
        pythons =
          builtins.map
            (
              python:
              python.withPackages (p: [
                p.setuptools
                p.pip
                p.wheel
                p.virtualenv
              ])
            )
            (
              lib.filter builtins.isAttrs [
                (fhsPkgs.python312 or null)
                (fhsPkgs.python313 or null)
                (fhsPkgs.python314 or null)
              ]
            );
        basePkgs = base.targetPkgs fhsPkgs;
        extraPkgs =
          lib.attrValues {
            inherit (fhsPkgs)
              fish
              cacert
              gcc
              pkg-config
              wget
              openmpi
              mpich
              cmake
              gnumake
              libffi
              poetry
              uv
              micromamba
              pixi
              ;
          }
          ++ [
            fhsPkgs.libxcb
            fhsPkgs.libxcb-util
            fhsPkgs.libxcb-image
            fhsPkgs.libxcb-keysyms
            fhsPkgs.libxcb-render-util
            fhsPkgs.libxcb-wm
          ];
      in
      extraPkgs ++ pythons ++ basePkgs;
    extraOutputsToInstall = [ "dev" ];
    runScript = ''
      bash "$@"
    '';
    profile = ''
      export POETRY_VIRTUALENVS_IN_PROJECT=1
      export MAMBA_ROOT_PREFIX=./.mamba
      export UV_LINK_MODE=copy
      export UV_PYTHON_PREFERENCE=only-managed
    ''
    +

      lib.optionalString ldLibraryEnv ''
        export LD_LIBRARY_PATH=${stdenv.cc.cc.lib}/lib/
      ''

    ;

  };

in
buildFHSEnv (
  lib.foldl' lib.recursiveUpdate { } [
    base
    customConfig
  ]
)
