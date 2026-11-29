{ config, lib, ... }:
{
  # Karabiner watches this directory and expects a regular karabiner.json.
  home.activation.karabiner = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    directory=${lib.escapeShellArg config.xdg.configHome}/karabiner
    configFile="$directory/karabiner.json"
    if ! cmp -s ${./karabiner/karabiner.json} "$configFile"; then
      run mkdir -p "$directory"
      if [[ -f "$configFile" && ! -e "$configFile.before-nix" ]]; then
        run cp -p "$configFile" "$configFile.before-nix"
      fi
      if [[ -z "''${DRY_RUN:-}" ]]; then
        (
          tempFile=$(mktemp "$directory/.karabiner.XXXXXXXX")
          trap 'rm -f "$tempFile"' EXIT
          cat ${./karabiner/karabiner.json} > "$tempFile"
          mv -f "$tempFile" "$configFile"
        )
      fi
    fi
  '';
}
