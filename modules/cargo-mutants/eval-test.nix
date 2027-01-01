# Evaluation tests of the cargo-mutants module (see tests/default.nix).
{
  lib,
  pkgs,
  evalPerSystem,
  ...
}:
let
  # The mutants check of a repository with this workspace and diff input.
  mutantsCheck =
    {
      workspace ? { },
      diff ? ./double.diff,
    }:
    (evalPerSystem {
      self = ../cargo-workspaces/fixtures;
      extraInputs.mutants-diff.outPath = diff;
      modules = [ { perSystem.cargoWorkspaces.w = workspace; } ];
    }).checks.w-mutants;
  usesDiff = args: lib.hasInfix "--in-diff" (mutantsCheck args).buildPhase;
in
{
  testDiffFileIsUsed = {
    expr = usesDiff { };
    expected = true;
  };

  testPlaceholderDirectoryIsNotUsed = {
    expr = usesDiff { diff = ./.; };
    expected = false;
  };

  testDiffIsNotUsedInSubfolders = {
    expr = map (workspace: usesDiff { inherit workspace; }) [
      { manifestPath = "nested/Cargo.toml"; }
      { root = ../cargo-workspaces/fixtures/nested; }
    ];
    expected = [
      false
      false
    ];
  };

  testRunsAfterTheTests = {
    expr = lib.hasInfix "-nextest" (mutantsCheck { }).passedTests.name;
    expected = true;
  };

  testKeepsNativeBuildInputs = {
    expr =
      builtins.elem pkgs.pkg-config
        (mutantsCheck {
          workspace.nativeBuildInputs = [ pkgs.pkg-config ];
        }).nativeBuildInputs;
    expected = true;
  };
}
