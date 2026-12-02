{ self, inputs, ... }:

let
  inherit (inputs.nixpkgs) lib;
  # localOverlay = import ./_overlays inputs;
  fullOverlay = lib.composeManyExtensions [
    self.overlays.localOverlay
    self.overlays.jailed
    inputs.fractopo.overlays.packageOverlay
  ];
in
lib.mkMerge [
  {
    flake.overlays = {
      default = fullOverlay;
    };
  }

]
