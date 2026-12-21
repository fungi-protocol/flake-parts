# Provides the check `actionlint`, which lints the importing flake's GitHub
# Actions workflows.
{ localFlakeModules, ... }:
{ self, ... }:
{
  imports = [ localFlakeModules.check-tags ];

  perSystem =
    { lib, pkgs, ... }:
    {
      checkTags.actionlint = lib.mkDefault [
        "lint"
        "nightly"
      ];

      checks.actionlint =
        pkgs.runCommand "actionlint"
          {
            nativeBuildInputs = [ pkgs.actionlint ];
            src = self;
          }
          ''
            if [ -n "$(find "$src/.github/workflows" -type f \( -name '*.yml' -o -name '*.yaml' \) -print -quit 2>/dev/null)" ]; then
              # actionlint reads a repository's actionlint.yaml and local actions
              # only in a folder with .git, which Nix's copy of the source lacks.
              mkdir source
              cp -R "$src"/. source/
              cd source
              touch .git
              # actionlint does not know the code-quality permission yet:
              # https://github.com/rhysd/actionlint/issues/672
              actionlint -ignore 'unknown permission scope "code-quality"'
            fi
            mkdir -p "$out"
          '';
    };
}
