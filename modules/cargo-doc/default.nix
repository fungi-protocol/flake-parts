# Adds a `doc` check for each workspace in `cargoWorkspaces`. It builds the
# documentation of every crate with all features on, and fails on any
# documentation warning, such as a link to something that does not exist.
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    { toolchains, ... }:
    {
      cargoChecks.doc = {
        tags = [
          "lint"
          "nightly"
        ];
        package =
          workspace:
          toolchains.nightly.cargoDoc (
            workspace.checkArgs
            // {
              cargoArtifacts = workspace.cargoArtifacts.nightly.dev;
              cargoDocExtraArgs = "--no-deps --all-features";
              RUSTDOCFLAGS = "-D warnings";
            }
          );
      };
    };
}
