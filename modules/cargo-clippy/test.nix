# Runs the clippy check on code with warnings that are easy to miss.
{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    {
      cargoClippy.extraArgs = [
        "--cfg"
        "extra"
        "--check-cfg"
        "cfg(extra)"
      ];

      checks = {
        # The warning is in the tests, needs a feature and `--cfg extra`, and
        # comes from a lint that is off by default.
        cargo-clippy-rejects-unused-code-in-tests = fixture.rejects {
          check = config.checks.clippy;
          patches = [ ./unused-in-tests.patch ];
          exitCode = 101;
          logEntries = [ "error: unused extern crate" ];
        };

        # The warning shows only when `fixture-base`, an optional dependency, is
        # the one feature that is on.
        cargo-clippy-rejects-warning-of-one-feature = fixture.rejects {
          check =
            (fixture.evalPerSystem {
              modules = [
                {
                  perSystem = {
                    cargoWorkspaces.fixture = { };
                    cargoClippy.eachFeature = true;
                  };
                }
              ];
            }).checks.fixture-clippy;
          patches = [ ./one-feature.patch ];
          logEntries = [ "error: using `clone` on type `u32`" ];
        };
      };
    };
}
