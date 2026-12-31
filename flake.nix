{
  description = "My extra nixpkgs and nixos config";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    doit-ext-src = {
      url = "github:nialov/doit-ext";
      flake = false;
    };
    mosaic-src = {
      url = "github:nialov/mosaic";
      flake = false;
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.flake-parts.follows = "flake-parts";
    };
    actions-nix = {
      url = "github:nialov/actions.nix";
      inputs = {
        git-hooks.follows = "git-hooks";
        flake-parts.follows = "flake-parts";
        nixpkgs.follows = "nixpkgs";
      };
    };
    sphinx-gallery-src = {
      url = "github:sphinx-gallery/sphinx-gallery";
      flake = false;
    };
    allas-cli-utils-src = {
      url = "github:CSCfi/allas-cli-utils";
      flake = false;
    };
    mplstereonet-src = {
      url = "github:joferkington/mplstereonet/v0.6.3";
      flake = false;
    };
    pyvtk-src = {
      url = "github:pearu/pyvtk";
      flake = false;
    };
    powerlaw-src = {
      url = "github:jeffalstott/powerlaw/6732699d790edbe27c2790bf22c3ef7355d2b07e";
      flake = false;
    };
    fractopo.url = "github:nialov/fractopo";
    python-ternary-src = {
      url = "github:marcharper/python-ternary";
      flake = false;
    };
    dask-geopandas = {
      url = "github:geopandas/dask-geopandas/f6294629e53486cb500c22b44baf05a9bfa5ee05";
      flake = false;
    };
    blink-cmp-tmux-src = {
      url = "github:mgalliou/blink-cmp-tmux";
      flake = false;
    };
    drillcore-transformations-src = {
      url = "github:nialov/drillcore-transformations";
      flake = false;
    };
    filesender-src = {
      url = "github:filesender/filesender/filesender-2.57";
      flake = false;
    };
    gempy-src = {
      url = "github:gempy-project/gempy/v2026.2.0a4";
      flake = false;
    };
    gempy-engine-src = {
      url = "github:gempy-project/gempy_engine/v2026.2.0a4";
      flake = false;
    };
    gempy-viewer-src = {
      url = "github:gempy-project/gempy_viewer/v2026.0.5";
      flake = false;
    };
    subsurface-src = {
      url = "github:terranigma-solutions/subsurface/v2026.2.6post1";
      flake = false;
    };
    gemgis-src = {
      url = "github:cgre-aachen/gemgis/v1.1.9";
      flake = false;
    };
    gempy-plugins-src = {
      url = "github:gempy-project/gempy_plugins";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ (inputs.import-tree ./modules) ];
    };
}
