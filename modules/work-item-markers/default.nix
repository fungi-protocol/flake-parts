# Provides the option `workItemMarkers`. Each entry is a check name and a list
# of grep patterns. The check fails if any pattern appears in a text file of
# the importing flake, not counting the .git folder. The module forbids nothing
# by itself; each flake chooses its patterns:
#
#   perSystem.workItemMarkers.no-todo-comments = [ "TO[D]O" "FIX[M]E" ];
#
# The brackets stop a pattern from matching the line where it is written.
{ localFlakeModules, ... }:
{ self, ... }:
{
  imports = [ localFlakeModules.check-tags ];

  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.workItemMarkers = lib.mkOption {
        default = { };
        description = ''
          Grep patterns that must not appear in the flake's text files, by check
          name. Each name becomes the name of a check, so it cannot contain
          spaces or be `lint`, `nightly` or `quick`.
        '';
        type = lib.types.attrsOf (lib.types.nonEmptyListOf lib.types.nonEmptyStr);
        apply =
          markers:
          let
            # check-tags defines group checks with these names, which a marker
            # check would silently replace.
            taken = lib.intersectLists [ "lint" "nightly" "quick" ] (lib.attrNames markers);
          in
          lib.throwIf (taken != [ ])
            "workItemMarkers: `${lib.head taken}` is the name of a check-tags group; choose another name."
            markers;
      };

      config = {
        checkTags = lib.mapAttrs (
          _: _:
          lib.mkDefault [
            "lint"
            "nightly"
          ]
        ) config.workItemMarkers;

        checks = lib.mapAttrs (
          name: patterns:
          let
            grepPatterns = lib.concatMapStringsSep " " (p: "-e ${lib.escapeShellArg p}") patterns;
          in
          pkgs.runCommand name { src = self; } ''
            cd "$src"
            # grep exits with 1 when nothing matches and with 2 on an error,
            # such as an unreadable file, which must not pass the check.
            status=0
            grep -Irn --exclude-dir=.git --exclude=.git ${grepPatterns} . || status=$?
            if [ "$status" -eq 0 ]; then
              echo "FAIL: unresolved work-item markers found"
              exit 1
            elif [ "$status" -ne 1 ]; then
              exit "$status"
            fi
            mkdir -p "$out"
          ''
        ) config.workItemMarkers;
      };
    };
}
