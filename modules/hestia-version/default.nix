# Adds a `hestia-version` check. It fails if a workflow does not set `version`
# to the release in the comment after the Hestia action:
#
#   - uses: Mic92/hestia@<commit> # v3.2.0
#     with:
#       version: v3.2.0
#
# The commit pins only the action, which downloads the latest Hestia program
# unless `version` is set.
{ localFlakeModules, ... }:
{ self, ... }:
{
  imports = [ localFlakeModules.check-tags ];

  perSystem =
    { lib, pkgs, ... }:
    {
      checkTags.hestia-version = lib.mkDefault [
        "lint"
        "nightly"
      ];

      checks.hestia-version =
        pkgs.runCommand "hestia-version"
          {
            nativeBuildInputs = [ pkgs.yq-go ];
            src = self;
          }
          ''
            cd $src
            shopt -s nullglob
            workflows=(.github/workflows/*.{yml,yaml})
            if [ ''${#workflows[@]} -gt 0 ]; then
              # These are the Hestia actions that have a `version` setting.
              # GitHub ignores upper and lower case in their names.
              wrong=$(yq --no-doc '
                .jobs[].steps[]
                | select(.uses // "" | test("(?i)^mic92/hestia(/action|/gc)?@"))
                | select((.uses | line_comment | trim) != .with.version)
                | filename + ": the comment says \"" + (.uses | line_comment)
                  + "\", but version is \"" + (.with.version // "latest") + "\""
              ' "''${workflows[@]}")
              if [ -n "$wrong" ]; then
                echo "$wrong"
                exit 1
              fi
            fi
            touch $out
          '';
    };
}
