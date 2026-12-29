# Adds a `clippy` check for each workspace in `cargoWorkspaces`. It runs Clippy
# with all features on, and fails on any warning, in the tests too.
#
# Some warnings only show when a feature is off. To also check each crate with
# no features, with its default features, and with each feature alone, which
# takes longer:
#
#   perSystem.cargoClippy.eachFeature = true;
#
# To turn on more lints, list them in Cargo.toml, so that `cargo clippy` and
# editors show them too.
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    {
      config,
      lib,
      pkgs,
      toolchains,
      ...
    }:
    let
      cfg = config.cargoClippy;
      # An optional dependency can be turned on like a feature, but cargo-hack
      # skips it without `--optional-deps`.
      command =
        if cfg.eachFeature then "hack clippy --each-feature --optional-deps" else "clippy --all-features";
    in
    {
      options.cargoClippy = {
        eachFeature = lib.mkEnableOption "checking each Cargo feature alone";
        extraArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [
            "--cfg"
            "coverage_nightly"
          ];
          description = ''
            Compiler arguments for the crates of the workspace. Declare a name
            passed with `--cfg` in Cargo.toml too, under `unexpected_cfgs`, or
            Rust reports it as unknown and the check fails.
          '';
        };
      };

      config.cargoChecks.clippy = {
        tags = [
          "lint"
          "nightly"
          "quick"
        ];
        package =
          workspace:
          toolchains.nightly.mkCargoDerivation (
            workspace.checkArgs
            // {
              cargoArtifacts = workspace.cargoArtifacts.nightly.dev;
              pnameSuffix = "-clippy";
              nativeBuildInputs =
                workspace.checkArgs.nativeBuildInputs ++ lib.optional cfg.eachFeature pkgs.cargo-hack;
              # `-D unused` also turns on the unused-code lints that are off by
              # default, which `-D warnings` does not.
              buildPhaseCargoCommand = ''
                cargo ${command} ${workspace.commonArgs.cargoExtraArgs} --all-targets \
                  -- -D warnings -D unused ${lib.escapeShellArgs cfg.extraArgs}
              '';
            }
          );
      };
    };
}
