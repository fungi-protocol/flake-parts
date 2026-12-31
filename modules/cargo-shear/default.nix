# Adds a `cargo-shear` check for each workspace in `cargoWorkspaces`. It fails
# if Cargo.toml lists a dependency that the code does not use, or if a Rust file
# in a `src` folder is not part of its crate.
#
# If a dependency is needed but reported as unused, list it in the Cargo.toml of
# the workspace:
#
#   [workspace.metadata.cargo-shear]
#   ignored = ["name"]
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    { pkgs, toolchains, ... }:
    {
      cargoChecks.cargo-shear = {
        tags = [
          "lint"
          "nightly"
        ];
        package =
          workspace:
          toolchains.nightly.mkCargoDerivation (
            workspace.checkArgs
            // {
              # cargo-shear only reads the source, so it needs no compiled
              # dependencies.
              cargoArtifacts = null;
              pnameSuffix = "-cargo-shear";
              nativeBuildInputs = workspace.checkArgs.nativeBuildInputs ++ [ pkgs.cargo-shear ];
              # Without `--deny-warnings`, the check passes when an unused
              # dependency is optional or a file in `src` is not part of its
              # crate.
              buildPhaseCargoCommand = "cargo shear --locked --deny-warnings";
            }
          );
      };
    };
}
