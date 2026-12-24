# Formats Nix, Rust, shell, TOML and YAML files with treefmt.
#
# Adds the `nix fmt` command, and a `treefmt` check that fails if a file is not
# formatted. Formatters can be turned off or added:
#
#   perSystem.treefmt.programs.yamlfmt.enable = false;
#   perSystem.treefmt.programs.mdformat.enable = true;
#
# This module already imports treefmt-nix, so do not import it again.
{ localFlakeModules, localInputs, ... }:
{
  imports = [
    localFlakeModules.check-tags
    localInputs.treefmt-nix.flakeModule
  ];

  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Runs cargo-sort on the folder of each Cargo.toml it is given, because
      # cargo-sort does not accept file paths.
      cargo-sort = pkgs.writeShellApplication {
        name = "treefmt-cargo-sort";
        runtimeInputs = [
          pkgs.cargo-sort
          pkgs.coreutils
        ];
        text = ''
          for manifest in "$@"; do
            cargo-sort -- "$(dirname -- "$manifest")"
          done
        '';
      };
    in
    {
      # Tagging a check that does not exist is an error.
      checkTags = lib.mkIf config.treefmt.flakeCheck {
        treefmt = lib.mkDefault [
          "lint"
          "quick"
        ];
      };

      treefmt = {
        programs = {
          nixfmt.enable = lib.mkDefault true;
          rustfmt.enable = lib.mkDefault true;
          shellcheck.enable = lib.mkDefault true;
          shfmt = {
            enable = lib.mkDefault true;
            indent_size = lib.mkDefault 2;
            simplify = lib.mkDefault true;
          };
          taplo = {
            enable = lib.mkDefault true;
            priority = 1; # run after cargo-sort
          };
          yamlfmt.enable = lib.mkDefault true;
        };

        settings.formatter.cargo-sort = {
          command = cargo-sort;
          priority = 0; # run before taplo, which sets the final indentation
          includes = [
            "Cargo.toml"
            "**/Cargo.toml"
          ];
        };
      };
    };
}
