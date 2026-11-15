# Runs the build check on code that compiles only together with its tests.
{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    {
      # `fixture-app` calls a function that needs a feature of `fixture-base`,
      # and turns that feature on only for its tests.
      checks.cargo-build-rejects-test-only-feature = fixture.rejects {
        check = config.checks.build;
        patches = [ ./test-only-feature.patch ];
        exitCode = 101;
        logEntries = [ "cannot find function `add3` in crate `fixture_base`" ];
      };
    };
}
