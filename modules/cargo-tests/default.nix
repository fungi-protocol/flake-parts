# Runs the tests of each workspace in `cargoWorkspaces` with stable, beta and
# nightly Rust, in the dev and release profiles. Only the default features are
# on. The checks are:
#
# - `tests-<toolchain>-<profile>`, which runs the tests with cargo-nextest and
#   saves a record of the run as `nextest-run.zip`.
# - `doctests-<toolchain>-<profile>`, which runs the examples in the
#   documentation, because nextest does not run them.
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    {
      lib,
      pkgs,
      toolchains,
      ...
    }:
    let
      mkTests =
        args: craneLib:
        craneLib.cargoNextest (
          args
          // {
            # A workspace may have no tests, or only doctests.
            cargoNextestExtraArgs = "--no-tests=pass";
            NEXTEST_USER_CONFIG_FILE = ./nextest-record.toml;
            # nextest saves its records in the home folder by default, which
            # does not exist in a Nix build.
            preCheck = ''
              export NEXTEST_STATE_DIR="$TMPDIR/nextest-state"
            '';
            postCheck = ''
              cargo nextest store export latest --no-pager --archive-file $out/nextest-run.zip
            '';
          }
        );

      mkDoctests =
        args: craneLib:
        craneLib.mkCargoDerivation (
          args
          // {
            pnameSuffix = "-doctest";
            nativeBuildInputs = args.nativeBuildInputs ++ [ pkgs.jq ];
            # `cargo test --doc` fails if no crate can have doctests, as in a
            # workspace with only programs.
            buildPhaseCargoCommand = ''
              hasDoctests=$(cargo metadata --locked --no-deps --format-version 1 |
                jq 'any(.packages[].targets[]; .doctest)')
              if [ "$hasDoctests" = true ]; then
                cargoWithProfile test --doc ${args.cargoExtraArgs}
              fi
            '';
          }
        );

      checksFor =
        { toolchain, profile }:
        let
          check = mkCheck: {
            tags = [
              "nightly"
            ]
            ++ lib.optional (toolchain == "nightly" && profile == "dev") "quick";
            package =
              workspace:
              mkCheck (
                workspace.checkArgs
                // {
                  cargoArtifacts = workspace.cargoArtifacts.${toolchain}.${profile};
                  CARGO_PROFILE = profile;
                }
              ) toolchains.${toolchain};
          };
        in
        {
          "tests-${toolchain}-${profile}" = check mkTests;
          "doctests-${toolchain}-${profile}" = check mkDoctests;
        };
    in
    {
      cargoChecks = lib.mkMerge (
        lib.mapCartesianProduct checksFor {
          toolchain = lib.attrNames toolchains;
          profile = [
            "dev"
            "release"
          ];
        }
      );
    };
}
