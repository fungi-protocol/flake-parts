# Evaluation tests of work-item-markers: empty patterns and the names of the
# check-tags aggregates are rejected, each attribute gives one check, and each
# pattern is quoted for the shell.
{
  lib,
  evalPerSystem,
  throws,
  ...
}:
let
  withMarkers = markers: evalPerSystem { modules = [ { perSystem.workItemMarkers = markers; } ]; };
  config = withMarkers {
    no-markers = [
      "TO[D]O"
      "it's"
    ];
    no-hacks = [ "HA[C]K" ];
  };
in
{
  testRejectsEmptyPattern = {
    expr = throws (builtins.deepSeq (withMarkers { empty = [ "" ]; }).workItemMarkers true);
    expected = true;
  };

  testRejectsAggregateName = {
    expr =
      map (name: throws (builtins.deepSeq (withMarkers { ${name} = [ "TO[D]O" ]; }).workItemMarkers true))
        [
          "lint"
          "nightly"
        ];
    expected = [
      true
      true
    ];
  };

  testOneCheckPerAttribute = {
    expr = map (name: config.checks.${name}.name) [
      "no-hacks"
      "no-markers"
    ];
    expected = [
      "no-hacks"
      "no-markers"
    ];
  };

  testPatternsAreQuoted = {
    expr = lib.hasInfix "-e 'TO[D]O' -e 'it'\\''s'" config.checks.no-markers.buildCommand;
    expected = true;
  };
}
