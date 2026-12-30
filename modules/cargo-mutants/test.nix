# Runs the mutants check on versions of the fixture with weaker tests.
{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    {
      # Only the tests of fixture-app, which depends on fixture-base, can catch
      # the change of `a + b` to `a * b` in fixture-base.
      checks.cargo-mutants-uses-dependent-tests = config.checks.mutants.overrideAttrs {
        src = fixture.patched [ ./dependent-tests.patch ];
      };

      # With this patch, the tests of both crates miss the change of `a + b` to
      # `a * b`. The doctests would catch it, but nextest does not run them.
      checks.cargo-mutants-rejects-missed-mutant = fixture.rejects {
        check = config.checks.mutants;
        patches = [ ./missed-mutant.patch ];
        exitCode = 2;
        logEntries = [
          "MISSED"
          "replace + with * in add"
        ];
      };

      # The patch removes all the tests, so the check must fail.
      checks.cargo-mutants-rejects-code-without-tests = fixture.rejects {
        check = config.checks.mutants;
        patches = [ ./no-tests.patch ];
        exitCode = 2;
        logEntries = [ "6 missed" ];
      };

      # The patch lets a change in `add` go unnoticed, but the diff covers only
      # `double`. The check passes because it does not test `add`.
      checks.cargo-mutants-tests-only-the-diff =
        (fixture.evalPerSystem {
          extraInputs.mutants-diff.outPath = ./double.diff;
          modules = [
            {
              perSystem = {
                cargoWorkspaces.w = { };
                cargoMutants.jobs = 2;
              };
            }
          ];
        }).checks.w-mutants.overrideAttrs
          {
            src = fixture.patched [ ./missed-mutant.patch ];
            postBuild = "grep double mutants.out/caught.txt";
          };
    };
}
