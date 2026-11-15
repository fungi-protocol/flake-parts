{ ... }:
{
  perSystem =
    { config, fixture, ... }:
    {
      # The broken link is in the documentation of a function that needs a
      # feature, so the test also fails if the check does not turn on all
      # features.
      checks.cargo-doc-rejects-broken-link = fixture.rejects {
        check = config.checks.doc;
        patches = [ ./broken-link.patch ];
        exitCode = 101;
        logEntries = [ "unresolved link to `missing`" ];
      };
    };
}
