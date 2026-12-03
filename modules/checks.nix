{ ... }:
{
  perSystem =
    {
      pkgs,
      ...
    }:
    {
      checks = {
        nvim-nixvim-test = pkgs.nvim-nixvim.config.build.test;
      };
    };
}
