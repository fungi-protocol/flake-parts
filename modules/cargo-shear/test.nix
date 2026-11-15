# Runs the cargo-shear check on a crate with an unused optional dependency.
{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    {
      # cargo-shear only warns about an unused dependency that is optional, so
      # this also tests that the check treats warnings as errors.
      checks.cargo-shear-rejects-unused-dependency = fixture.rejects {
        check = config.checks.cargo-shear;
        patches = [ ./unused-dependency.patch ];
        logEntries = [ "unused optional dependency `fixture-base`" ];
      };
    };
}
