# Runs the coverage checks on untested code, and on two workspaces.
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
      # The patch adds a function of three lines that no test calls.
      checks.cargo-coverage-rejects-untested-code = fixture.expectFailure {
        drv = config.checks.coverage.overrideAttrs (check: {
          coverage = check.coverage.overrideAttrs {
            src = fixture.patched [ ./untested-code.patch ];
          };
        });
        logEntries = [ "12 of 15 lines" ];
      };

      # Both workspaces have a `src/lib.rs`, so the report must not mix them up.
      checks.cargo-coverage-reports-every-workspace =
        let
          flake = fixture.evalPerSystem {
            self = ../cargo-workspaces/fixtures;
            modules = [
              {
                perSystem.cargoWorkspaces = {
                  root = { };
                  nested.manifestPath = "nested/Cargo.toml";
                };
              }
            ];
          };
          # The patch makes the nested workspace use a macro of the root package.
          # Both workspaces then measure the file that defines the macro, and the
          # report must list that file only once.
          src = pkgs.applyPatches {
            name = "fixture-shared-macro";
            src = ../cargo-workspaces/fixtures;
            patches = [ ./shared-macro.patch ];
          };
          report = flake.checks.coverage-report.overrideAttrs (check: {
            files = map (file: file.overrideAttrs { inherit src; }) check.files;
          });
        in
        pkgs.runCommand "cargo-coverage-reports-every-workspace" { } ''
          grep -o 'filename="[^"]*"' ${report}/cobertura.xml | sort > files
          diff - files <<EOF
          filename="nested/src/lib.rs"
          filename="src/lib.rs"
          EOF
          touch $out
        '';
    };
}
