# Runs the tests of every module and package. A test is one of these files, next
# to the module or package:
#
# - test.nix defines checks to build. They use the small Rust workspace in
#   tests/fixture, and are named `fixture-<name>`.
# - eval-test.nix returns tests such as `testName = { expr; expected; }`, which
#   are only evaluated. `expr` is evaluated in full, so compare plain values and
#   not derivations.
#
# A module that defines no checks until it is configured also needs a
# test-config.nix with the smallest configuration that works.
{
  config,
  inputs,
  lib,
  ...
}:
let
  # A path and not a string, so that a build copies only this folder and not the
  # whole repository.
  fixtureSelf = {
    outPath = ./fixture;
  };

  partFiles = import ./part-files.nix {
    inherit lib;
    roots = {
      modules = ../modules;
      packages = ../packages;
    };
  };

  testModuleFiles = lib.attrValues (partFiles "test.nix");

  testConfig =
    name:
    let
      path = ../modules + "/${name}/test-config.nix";
    in
    lib.optional (builtins.pathExists path) path;

  evalTestFiles = partFiles "eval-test.nix" // {
    harness = ./eval-test.nix;
  };

  # Provides the perSystem argument `fixture` to test modules.
  fixtureArgs =
    { self, ... }:
    {
      perSystem =
        { pkgs, system, ... }:
        {
          _module.args.fixture = rec {
            # The fixture source path.
            src = self.outPath;

            # `src` with these patches applied. Paths in a patch start at the
            # root of the fixture, as in `a/Cargo.toml`.
            patched =
              patches:
              pkgs.applyPatches {
                name = "fixture-patched";
                inherit src patches;
              };

            # A check that passes when building `drv` fails with `exitCode`
            # and its log contains each of `logEntries`.
            expectFailure =
              {
                drv,
                exitCode ? 1,
                logEntries ? [ ],
              }:
              pkgs.testers.testBuildFailure' {
                inherit drv;
                expectedBuilderExitCode = exitCode;
                expectedBuilderLogEntries = logEntries;
              };

            # `expectFailure` for `check` run on `patched patches`. Only for a
            # check that takes its source from `src`; other checks override
            # their source themselves and call `expectFailure`.
            rejects =
              {
                check,
                patches,
                exitCode ? 1,
                logEntries ? [ ],
              }:
              expectFailure {
                drv = check.overrideAttrs { src = patched patches; };
                inherit exitCode logEntries;
              };

            # For tests that make up their own flake: the packages and modules
            # of this repository, and `evalFlake` for the current system.
            packages = config.allSystems.${system}.packages;
            flakeModules = config.flake.flakeModules;
            evalPerSystem = args: (evalFlake args).allSystems.${system};
          };
        };
    };

  # Returns the outputs of a flake that is made up for a test.
  evalFlake =
    {
      # Modules that the flake imports.
      modules ? [ ],
      # Source of the flake: a path, or an attribute set with `outPath`.
      self ? fixtureSelf,
      # Also import every module of this repository.
      allFlakeModules ? true,
      # Also import every test.nix.
      testModules ? false,
      # Flake inputs to add to the inputs of this repository.
      extraInputs ? { },
    }:
    let
      flakeInputs = inputs // extraInputs;
    in
    inputs.flake-parts.lib.mkFlake
      {
        inputs = flakeInputs // {
          # A flake's `self` has its inputs, which flake-parts reads for
          # `inputs'` and its default `pkgs`.
          self = (if builtins.isAttrs self then self else { outPath = self; }) // {
            inputs = flakeInputs;
          };
        };
      }
      {
        inherit (config) systems;
        debug = true;
        imports =
          lib.optionals allFlakeModules (lib.attrValues config.flake.flakeModules)
          ++ lib.optionals testModules ([ fixtureArgs ] ++ testModuleFiles)
          ++ modules;
      };

  fixtureFlake = evalFlake { testModules = true; };

  # Like lib.debug.runTests, but a test that throws fails with its name
  # instead of aborting, and a misnamed test fails instead of being ignored.
  runEvalTests =
    tests:
    lib.concatLists (
      lib.mapAttrsToList (
        name: test:
        let
          result = builtins.tryEval (builtins.deepSeq test.expr test.expr);
          failure = actual: [
            {
              inherit name;
              expected = test.expected or null;
              result = actual;
            }
          ];
        in
        if !lib.hasPrefix "test" name then
          failure "<not a test: the name must start with 'test'>"
        else if !result.success then
          failure "<throws>"
        else
          lib.optionals (result.value != test.expected) (failure result.value)
      ) tests
    );

  evalTests =
    system:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      # The arguments of every eval-test.nix.
      args = {
        inherit
          lib
          pkgs
          system
          inputs
          ;
        inherit (config.flake) flakeModules;
        src = fixtureSelf.outPath;
        # The fixture flake's perSystem config, e.g. `perSystem.checks`.
        perSystem = fixtureFlake.allSystems.${system};
        inherit evalFlake;
        evalPerSystem = args: (evalFlake args).allSystems.${system};
        packages = config.allSystems.${system}.packages;
        inherit runEvalTests;
        # Catches `throw` and failed assertions, not every error; it only
        # forces `expr` to its outermost value, so deepSeq deeper ones.
        throws = expr: !(builtins.tryEval expr).success;
        inherit testConfig;
      };
    in
    lib.mapAttrs (_: file: import file args) evalTestFiles;
in
{
  flake.tests = lib.genAttrs config.systems evalTests;

  perSystem =
    { pkgs, system, ... }:
    {
      checks =
        lib.mapAttrs' (name: check: lib.nameValuePair "fixture-${name}" check) (
          fixtureFlake.checks.${system} or { }
        )
        // lib.mapAttrs' (
          part: tests:
          let
            failures = runEvalTests tests;
          in
          lib.nameValuePair "eval-tests-${part}" (
            if failures == [ ] then
              pkgs.runCommand "eval-tests-${part}" { } "touch $out"
            else
              throw "eval-tests-${part}: ${toString (builtins.length failures)} failing test(s):\n${
                lib.generators.toPretty { } failures
              }"
          )
        ) config.flake.tests.${system};
    };
}
