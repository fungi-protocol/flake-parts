# Tests which formatters are enabled, their order, and the tags of the check.
{
  lib,
  flakeModules,
  evalPerSystem,
  ...
}:
let
  withTreefmt =
    treefmt:
    evalPerSystem {
      modules = [
        flakeModules.treefmt
        { perSystem = { inherit treefmt; }; }
      ];
      allFlakeModules = false;
    };
  enabled = treefmt: lib.attrNames (withTreefmt treefmt).treefmt.build.programs;
  defaults = withTreefmt { };
in
{
  testDefaultPrograms = {
    expr = enabled { };
    expected = [
      "nixfmt"
      "rustfmt"
      "shellcheck"
      "shfmt"
      "taplo"
      "yamlfmt"
    ];
  };

  testProgramsCanBeChanged = {
    expr = enabled {
      programs.yamlfmt.enable = false;
      programs.mdformat.enable = true;
    };
    expected = [
      "mdformat"
      "nixfmt"
      "rustfmt"
      "shellcheck"
      "shfmt"
      "taplo"
    ];
  };

  testCargoSortRunsBeforeTaplo = {
    expr =
      let
        inherit (defaults.treefmt.settings) formatter;
      in
      formatter.cargo-sort.priority < formatter.taplo.priority;
    expected = true;
  };

  testCheckIsTagged = {
    expr = {
      default = defaults.checkTags;
      withoutCheck = (withTreefmt { flakeCheck = false; }).checkTags;
    };
    expected = {
      default.treefmt = [
        "lint"
        "quick"
      ];
      withoutCheck = { };
    };
  };
}
