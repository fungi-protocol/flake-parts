# Runs the test checks on code with a failing test, and on a workspace that has
# nothing to test.
{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    let
      # The checks of a workspace that has one program, and no tests.
      noTests =
        (fixture.evalPerSystem {
          allFlakeModules = false;
          self.outPath = ./fixtures;
          modules = [
            fixture.flakeModules.cargo-tests
            { perSystem.cargoWorkspaces.w.checkPrefix = ""; }
          ];
        }).checks;
    in
    {
      checks = {
        cargo-tests-accepts-no-tests = noTests.tests-nightly-dev;
        cargo-tests-accepts-no-doctests = noTests.doctests-nightly-dev;

        cargo-tests-rejects-failing-unit-test = fixture.rejects {
          check = config.checks.tests-nightly-dev;
          patches = [ ./failing-unit-test.patch ];
          exitCode = 100;
          logEntries = [ "fixture-base tests::adds" ];
        };

        cargo-tests-rejects-failing-doctest = fixture.rejects {
          check = config.checks.doctests-nightly-dev;
          patches = [ ./failing-doctest.patch ];
          exitCode = 101;
          logEntries = [ "crates/base/src/lib.rs - add" ];
        };
      };
    };
}
