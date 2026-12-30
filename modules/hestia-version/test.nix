# Runs the check on a workflow that sets the wrong Hestia version, on one that
# sets none, and on a repository without workflows.
{ ... }:
{
  perSystem =
    {
      config,
      fixture,
      pkgs,
      ...
    }:
    {
      checks = {
        hestia-version-without-workflows =
          (fixture.evalPerSystem {
            allFlakeModules = false;
            self.outPath = pkgs.emptyDirectory;
            modules = [ fixture.flakeModules.hestia-version ];
          }).checks.hestia-version;

        hestia-version-rejects-mismatched-version = fixture.rejects {
          check = config.checks.hestia-version;
          patches = [ ./mismatched-version.patch ];
          logEntries = [ ''the comment says "v3.1.0", but version is "v3.0.1"'' ];
        };

        hestia-version-rejects-unset-version = fixture.rejects {
          check = config.checks.hestia-version;
          patches = [ ./unset-version.patch ];
          logEntries = [ ''the comment says "v3.1.0", but version is "latest"'' ];
        };
      };
    };
}
