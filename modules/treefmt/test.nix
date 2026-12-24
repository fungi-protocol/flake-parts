# Tests the cargo-sort formatter.
{ ... }:
{
  perSystem =
    {
      config,
      fixture,
      pkgs,
      ...
    }:
    let
      unsorted = fixture.patched [ ./unsorted-manifest.patch ];
    in
    {
      # The default is flake.nix, which the fixture does not have.
      treefmt.projectRootFile = "Cargo.toml";

      checks = {
        treefmt-rejects-unsorted-manifest = fixture.expectFailure {
          drv = config.treefmt.build.check unsorted;
          logEntries = [
            "diff --git a/crates/app/Cargo.toml b/crates/app/Cargo.toml"
            "-[dependencies]"
          ];
        };

        treefmt-cargo-sort-script = pkgs.runCommand "treefmt-cargo-sort-script" { } ''
          # A folder name that could be mistaken for a command-line option.
          mkdir -- --help
          cat ${unsorted}/crates/app/Cargo.toml > ./--help/Cargo.toml
          # An empty PATH proves that the script includes the tools it needs.
          PATH= ${config.treefmt.settings.formatter.cargo-sort.command} --help/Cargo.toml
          diff --ignore-blank-lines ${fixture.src}/crates/app/Cargo.toml ./--help/Cargo.toml
          touch "$out"
        '';
      };
    };
}
