# Runs the check on small consumer repositories and on the fixture. Rule names
# in brackets and the start of each message are stable across actionlint
# versions; the rest is not.
{ ... }:
{
  perSystem =
    {
      config,
      fixture,
      pkgs,
      ...
    }:
    let
      consumerCheck =
        source:
        (fixture.evalPerSystem {
          allFlakeModules = false;
          self.outPath = source;
          modules = [ fixture.flakeModules.actionlint ];
        }).checks.actionlint;
    in
    {
      checks = {
        # A repository with no workflows passes.
        actionlint-without-workflows = consumerCheck pkgs.emptyDirectory;

        # Passes only if actionlint reads the repository's actionlint.yaml.
        actionlint-uses-config = consumerCheck ./fixtures/config;

        # Fails only if actionlint reads the local action's own file. The
        # workflow is named ci.yaml, so .yaml files are tested too.
        actionlint-rejects-undefined-local-action-input = fixture.expectFailure {
          drv = consumerCheck ./fixtures/local-action;
          logEntries = [
            "[action]"
            "unexpected-input"
          ];
        };

        # The patch deletes runs-on from the sample workflow, which must fail.
        actionlint-rejects-job-without-runs-on = fixture.rejects {
          check = config.checks.actionlint;
          patches = [ ./missing-runs-on.patch ];
          logEntries = [
            ''"runs-on" section is missing in job "checks"''
            "[syntax-check]"
          ];
        };
      };
    };
}
