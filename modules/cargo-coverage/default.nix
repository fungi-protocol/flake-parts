# Adds a `coverage` check for each workspace in `cargoWorkspaces`. It runs the
# tests, and fails if they do not run every line of the code. Doctests do not
# count. To accept less than 100%:
#
#   perSystem.cargoCoverage.minimumPercent = 90;
#
# Also adds a `coverage-report` check, which combines the coverage of all the
# workspaces into one report. The check fails if a test fails, but not if the
# coverage is low. To show the report on GitHub, build the check and upload its
# cobertura.xml with https://github.com/actions/upload-code-coverage.
{ localFlakeModules, ... }:
{
  imports = [ localFlakeModules.cargo-workspaces ];

  perSystem =
    {
      config,
      lib,
      pkgs,
      toolchains,
      ...
    }:
    let
      # The coverage of one workspace, as an lcov file.
      measure =
        workspace:
        toolchains.nightly.cargoLlvmCov (
          workspace.checkArgs
          // {
            # The report is made with grcov, which only reads lcov files with a
            # name that ends in `.info`.
            name = "${workspace.name}-coverage.info";
            cargoArtifacts = workspace.cargoArtifacts.nightly.dev;
            nativeBuildInputs = workspace.checkArgs.nativeBuildInputs ++ [ pkgs.cargo-nextest ];
            cargoLlvmCovCommand = "nextest";
            # A workspace without tests counts as 0% instead of being an error, so
            # that the report is still created.
            cargoLlvmCovExtraArgs = "--no-tests=pass --lcov --output-path $out";
            # GitHub expects paths that start at the root of the repository, so
            # remove the folder that Nix builds in.
            postBuild = ''
              sed -i "s|^SF:$NIX_BUILD_TOP/[^/]*/|SF:|" $out
            '';
          }
        );
    in
    {
      options.cargoCoverage.minimumPercent = lib.mkOption {
        type = lib.types.numbers.between 0 100;
        default = 100;
        description = "Percentage of lines that the tests of each workspace must run.";
      };

      config = {
        cargoChecks.coverage = {
          tags = [ "nightly" ];
          package =
            workspace:
            pkgs.runCommand "${workspace.name}-coverage"
              {
                nativeBuildInputs = [ pkgs.lcov ];
                coverage = measure workspace;
              }
              ''
                lcov --summary $coverage --fail-under-lines ${toString config.cargoCoverage.minimumPercent}
                touch $out
              '';
        };

        checkTags = lib.mkIf (config.cargoWorkspaces != { }) {
          coverage-report = lib.mkDefault [ "nightly" ];
        };

        checks = lib.mkIf (config.cargoWorkspaces != { }) {
          coverage-report =
            pkgs.runCommand "coverage-report"
              {
                nativeBuildInputs = [ pkgs.grcov ];
                files = map measure (lib.attrValues config.cargoWorkspaces);
              }
              ''
                mkdir $out
                grcov $files --output-types cobertura --output-path $out/cobertura.xml
                # grcov writes the current time into the report. Replace it with 0,
                # so that the same code always gives the same report.
                sed -i 's/ timestamp="[0-9]*"/ timestamp="0"/' $out/cobertura.xml
              '';
        };
      };
    };
}
