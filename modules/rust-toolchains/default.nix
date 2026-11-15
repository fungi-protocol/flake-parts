# Provides the perSystem argument `toolchains`: Crane libraries for the latest
# stable, beta and nightly Rust, built from the importing flake's `pkgs`.
{ localInputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      # rust-bin for a package set, without importing nixpkgs again.
      rustBin = localInputs.rust-overlay.lib.mkRustBin { };

      commonExtensions = [
        "clippy"
        "rust-analyzer"
        "rust-src"
      ];

      # Functions of a package set, so that Crane builds the right toolchain
      # for each one when cross-compiling.
      rustToolchains = {
        nightly =
          p:
          (rustBin p).selectLatestNightlyWith (
            t: t.default.override { extensions = commonExtensions ++ [ "llvm-tools" ]; }
          );
        beta = p: (rustBin p).beta.latest.default.override { extensions = commonExtensions; };
        stable = p: (rustBin p).stable.latest.default.override { extensions = commonExtensions; };
      };

      craneLib = localInputs.crane.mkLib pkgs;
    in
    {
      _module.args.toolchains = builtins.mapAttrs (_: craneLib.overrideToolchain) rustToolchains;
    };
}
