# Adds a `mutants` check for each workspace in `cargoWorkspaces`. It uses
# cargo-mutants to make small changes to the code, and fails if the tests still
# pass after one of them. The check is slow, so the `quick`, `lint` and
# `nightly` checks do not include it.
#
# The `tests-nightly-dev` check must pass before this check starts, so this
# module also adds the checks of the cargo-tests module.
#
# The check tests all the code by default. To test only the code that a commit
# changes, run it with https://github.com/fungi-protocol/validate-commits, which
# replaces this input with the diff of each commit:
#
#   inputs.mutants-diff = { url = "path:./mutants-diff"; flake = false; };
#
# The input needs a `mutants-diff` folder in the repository. Git does not store
# empty folders, so put a file in it, such as a README. A workspace in a
# subfolder is always tested in full.
{ localFlakeModules, ... }:
{ inputs, self, ... }:
{
  imports = [
    localFlakeModules.cargo-tests
    localFlakeModules.cargo-workspaces
  ];

  perSystem =
    {
      config,
      lib,
      pkgs,
      toolchains,
      ...
    }:
    let
      cfg = config.cargoMutants;
      diff = inputs.mutants-diff or null;
      hasDiff = diff != null && lib.pathIsRegularFile diff.outPath;
    in
    {
      options.cargoMutants = {
        jobs = lib.mkOption {
          type = lib.types.ints.positive;
          default = 1;
          description = ''
            How many changes to test at the same time. Each job needs its own
            copy of the build, so more jobs use more memory and disk space.
          '';
        };

        incremental = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to compile incrementally.";
        };
      };

      config.cargoChecks.mutants.package =
        workspace:
        let
          # Paths in the diff start at the root of the repository, but
          # cargo-mutants expects them to start at the workspace. If the two
          # differ, no path matches and the check would pass without testing.
          atRepositoryRoot =
            toString workspace.root == toString self && builtins.dirOf workspace.manifestPath == ".";
          args = [
            "--workspace"
            # Do not run the normal tests again. `passedTests` already did.
            "--baseline=skip"
            "--profile=dev"
            # Also run the tests of the crates that depend on the changed one.
            "--test-workspace=true"
            "--test-tool=nextest"
            "--cargo-arg=--locked"
          ]
          ++ lib.optional (hasDiff && atRepositoryRoot) "--in-diff=${diff}"
          # One job can reuse the dependencies that are already built.
          ++ [ (if cfg.jobs == 1 then "--in-place" else "--jobs=${toString cfg.jobs}") ];
        in
        toolchains.nightly.mkCargoDerivation (
          workspace.checkArgs
          // {
            cargoArtifacts = workspace.cargoArtifacts.nightly.dev;
            pnameSuffix = "-mutants";
            nativeBuildInputs = workspace.checkArgs.nativeBuildInputs ++ [
              pkgs.cargo-mutants
              pkgs.cargo-nextest
            ];
            # Stop if a normal test is already broken. This check changes the code
            # and expects a test to fail. A broken test always fails, so the check
            # would always pass.
            passedTests = config.cargoChecks.tests-nightly-dev.package workspace;
            # Code without tests must not pass this check. By default, nextest
            # fails when it finds no tests, so the check would always pass.
            NEXTEST_NO_TESTS = "pass";
            CARGO_BUILD_INCREMENTAL = lib.boolToString cfg.incremental;
            buildPhaseCargoCommand = "cargo mutants ${lib.escapeShellArgs args}";
          }
        );
    };
}
