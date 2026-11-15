# Provides the perSystem options `cargoWorkspaces`, the Cargo workspaces of
# the importing flake, and `cargoChecks`, the checks created for each of them.
{ localFlakeModules, ... }:
{ self, ... }:
{
  imports = [
    localFlakeModules.check-tags
    localFlakeModules.rust-toolchains
  ];

  perSystem =
    {
      config,
      lib,
      options,
      toolchains,
      ...
    }:
    let
      craneLib = toolchains.nightly;
      cargoChecks = config.cargoChecks;
      readOnly =
        description:
        lib.mkOption {
          inherit description;
          type = lib.types.raw;
          readOnly = true;
        };

      workspaceModule =
        { config, name, ... }:
        let
          manifest = config.root + "/${config.manifestPath}";
          workspaceDir = builtins.dirOf config.manifestPath;
          lockfile = config.root + "/${workspaceDir}/Cargo.lock";

          commonArgs =
            assert lib.assertMsg (builtins.pathExists manifest)
              "cargoWorkspaces.${name}.manifestPath: ${toString manifest} does not exist";
            assert lib.assertMsg (builtins.pathExists lockfile)
              "cargoWorkspaces.${name}: ${toString lockfile} does not exist";
            {
              inherit (config) src buildInputs nativeBuildInputs;
              cargoToml = builtins.path {
                path = manifest;
                name = "Cargo.toml";
              };
              pname = name;
              strictDeps = true;
              version = "0.0.0";
              # Checks act on every member, not only on Cargo's default
              # members.
              cargoExtraArgs = "--locked --workspace";
              # Downloads every library in Cargo.lock, once for all toolchains.
              cargoVendorDir = craneLib.vendorCargoDeps {
                inherit (config) src;
                cargoLock = lockfile;
              };
              postUnpack = ''
                cd "$sourceRoot"/${lib.escapeShellArg workspaceDir}
                sourceRoot=.
              '';
            };

          # Built once here so that packages and checks share them.
          cargoArtifacts = builtins.mapAttrs (
            _: toolchain:
            lib.genAttrs [ "dev" "release" ] (
              profile:
              toolchain.buildDepsOnly (
                commonArgs
                // {
                  # Set even for release: crane defaults to it only in a shell
                  # hook, so unset and "release" are different derivations.
                  CARGO_PROFILE = profile;
                  # Installed in the workspace directory, since crane's dummy
                  # source has only the root Cargo.lock. It gets its own store
                  # path so that source edits do not rebuild dependencies.
                  cargoLock = builtins.path {
                    path = lockfile;
                    name = "Cargo.lock";
                  };
                }
              )
            )
          ) toolchains;
        in
        {
          options = {
            manifestPath = lib.mkOption {
              type = lib.types.str;
              default = "Cargo.toml";
              example = "tools/Cargo.toml";
              description = ''
                Path of the workspace's Cargo.toml relative to `root`. Cargo
                runs in its folder, with the Cargo.lock there, so a repository
                can have several workspaces.
              '';
            };
            buildInputs = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
              description = "Libraries added to `commonArgs`, for dependency builds and checks.";
            };
            nativeBuildInputs = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
              description = "Build tools added to `commonArgs`, for dependency builds and checks.";
            };
            root = lib.mkOption {
              type = lib.types.either lib.types.path lib.types.attrs;
              default = self;
              defaultText = lib.literalExpression "self";
              description = "Source tree of the repository.";
            };
            src = lib.mkOption {
              type = lib.types.either lib.types.path lib.types.attrs;
              default = craneLib.cleanCargoSource config.root;
              defaultText = lib.literalExpression "craneLib.cleanCargoSource root";
              description = "Source for crane derivations.";
            };
            checkPrefix = lib.mkOption {
              type = lib.types.str;
              default = "${name}-";
              defaultText = lib.literalExpression ''"''${name}-"'';
              description = ''
                Put in front of the names of the workspace's checks, as in
                `tools-clippy`. Use `""` for a repository with one workspace, to
                keep names such as `clippy`. Workspaces with the same prefix
                produce the same check names, which is an error.
              '';
            };

            commonArgs = readOnly ''
              Arguments for every crane derivation of the workspace. They
              select every member with `--workspace`; a package can replace it
              with `--package <name>` in `cargoExtraArgs`.
            '';
            checkArgs = readOnly ''
              `commonArgs` for checks: nothing is installed, and cargo uses its
              default profile.
            '';
            cargoArtifacts = readOnly ''
              Dependency-only builds by toolchain of `toolchains` and by
              profile, `dev` or `release`. Each sets `CARGO_PROFILE` to its
              profile; a package built on one passes the same.
            '';
            cargoVendorDir = readOnly "Vendored dependencies.";
            srcDir = readOnly ''
              Shell expression for the workspace folder inside `$src`, the
              read-only source in the store, for use in double quotes.
            '';
            name = readOnly "Name of the workspace.";
            checks = readOnly "Name in `checks` of each check of `cargoChecks`, by check id.";
          };

          config = {
            inherit
              name
              commonArgs
              cargoArtifacts
              ;
            checks = builtins.mapAttrs (id: _: "${config.checkPrefix}${id}") cargoChecks;
            checkArgs = commonArgs // {
              dontFixup = true;
              doInstallCargoArtifacts = false;
              CARGO_PROFILE = "";
            };
            inherit (commonArgs) cargoVendorDir;
            srcDir = "$src/${workspaceDir}";
          };
        };
    in
    {
      options = {
        cargoWorkspaces = lib.mkOption {
          default = { };
          description = "Cargo workspaces of the repository, by name.";
          type = lib.types.attrsOf (lib.types.submodule workspaceModule);
        };

        cargoChecks = lib.mkOption {
          default = { };
          description = "Checks instantiated for every workspace, by check id.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                tags = lib.mkOption {
                  type = options.checkTags.type.nestedTypes.elemType;
                  default = [ ];
                  description = ''
                    Aggregate groups that include the check, as in
                    `checkTags`; a plain `checkTags` definition replaces them.
                  '';
                };
                package = lib.mkOption {
                  type = lib.types.functionTo lib.types.package;
                  description = ''
                    Derivation that runs the check, from the attributes of a
                    workspace, including `name`.
                  '';
                };
              };
            }
          );
        };
      };

      config = {
        # One definition per workspace, so that workspaces with the same
        # checkPrefix conflict instead of one silently replacing the other.
        checks = lib.mkMerge (
          lib.mapAttrsToList (
            _: workspace:
            lib.mapAttrs' (
              id: check: lib.nameValuePair workspace.checks.${id} (check.package workspace)
            ) cargoChecks
          ) config.cargoWorkspaces
        );

        checkTags = lib.mkMerge (
          lib.mapAttrsToList (
            _: workspace:
            lib.mapAttrs' (
              id: check: lib.nameValuePair workspace.checks.${id} (lib.mkDefault check.tags)
            ) cargoChecks
          ) config.cargoWorkspaces
        );
      };
    };
}
