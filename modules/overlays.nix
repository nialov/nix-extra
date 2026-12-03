{ self, inputs, ... }:

let
  inherit (inputs.nixpkgs) lib;
  fullOverlay = lib.composeManyExtensions [
    self.overlays.localOverlay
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
