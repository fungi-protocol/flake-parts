# Adds a `build` check for each workspace in `cargoWorkspaces`. It runs a normal
# `cargo build`, without the features that only the tests turn on, so it finds
# code that compiles only together with its tests.
#
# The workspace must use Cargo's resolver 2 or newer. Resolver 1 also turns on
# the features that only the tests need, so the check would not find such code.
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    { toolchains, ... }:
    {
      cargoChecks.build = {
        tags = [ "nightly" ];
        package =
          workspace:
          toolchains.nightly.cargoBuild (
            workspace.checkArgs // { cargoArtifacts = workspace.cargoArtifacts.nightly.dev; }
          );
      };
    };
}
