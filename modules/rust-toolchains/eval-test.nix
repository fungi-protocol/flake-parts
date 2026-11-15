# Evaluation tests of rust-toolchains. They check that each toolchain is the
# right channel with the right components, that it is built from the
# importing flake's `pkgs`, and that `pkgs` itself is not changed. Rust
# versions are not checked, because they change whenever rust-overlay is
# updated.
{
  lib,
  inputs,
  pkgs,
  flakeModules,
  evalPerSystem,
  ...
}:
let
  alone =
    modules:
    evalPerSystem {
      modules = [ flakeModules.rust-toolchains ] ++ modules;
      allFlakeModules = false;
    };
  toolchains = (alone [ ])._module.args.toolchains;

  # The components among `names` that a toolchain installs.
  installed =
    names: craneLib:
    let
      inherit (craneLib) rustc;
    in
    lib.filter (name: builtins.elem "${rustc.availableComponents.${name}}" rustc.paths) names;
in
{
  testChannelOfEachToolchain = {
    expr = lib.mapAttrs (
      _: craneLib:
      let
        name = craneLib.rustc.name;
      in
      {
        nightly = lib.hasInfix "-nightly-" name;
        beta = lib.hasInfix "-beta." name;
      }
    ) toolchains;
    expected = {
      nightly = {
        nightly = true;
        beta = false;
      };
      beta = {
        nightly = false;
        beta = true;
      };
      stable = {
        nightly = false;
        beta = false;
      };
    };
  };

  # Every toolchain has the components the cargo modules rely on; only nightly
  # has llvm-tools, for coverage.
  testComponents = {
    expr = lib.mapAttrs (
      _:
      installed [
        "clippy"
        "llvm-tools"
        "rust-analyzer"
        "rust-src"
        "rustfmt"
      ]
    ) toolchains;
    expected =
      let
        common = [
          "clippy"
          "rust-analyzer"
          "rust-src"
          "rustfmt"
        ];
      in
      {
        stable = common;
        beta = common;
        nightly = lib.sort lib.lessThan (common ++ [ "llvm-tools" ]);
      };
  };

  # The module does not replace the importing flake's `pkgs`.
  testPkgsNotReplaced = {
    expr = (alone [ ])._module.args.pkgs ? rust-bin;
    expected = false;
  };

  # The toolchains are built from the importing flake's `pkgs`, so its
  # overlays apply to the toolchain derivation itself.
  testToolchainsUseOwnPkgs = {
    expr =
      let
        own = pkgs.appendOverlays [
          (_: prev: {
            symlinkJoin =
              args:
              prev.symlinkJoin (
                args
                // {
                  passthru = (args.passthru or { }) // {
                    fungiToolchainProbe = true;
                  };
                }
              );
          })
        ];
        config = alone [ { perSystem._module.args.pkgs = lib.mkForce own; } ];
      in
      {
        default = toolchains.nightly.rustc.fungiToolchainProbe or false;
        own = config._module.args.toolchains.nightly.rustc.fungiToolchainProbe or false;
      };
    expected = {
      default = false;
      own = true;
    };
  };

  testCrossToolchainIsSpliced = {
    expr =
      let
        cross = inputs.nixpkgs.legacyPackages.x86_64-linux.pkgsCross.aarch64-multiplatform;
        config = alone [ { perSystem._module.args.pkgs = lib.mkForce cross; } ];
      in
      config._module.args.toolchains.stable.rustc ? __spliced;
    expected = true;
  };
}
