{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  deepseekHarness = pkgs.callPackage ./pkgs/deepseek-harness/package.nix { };
  # ACP reads its initial model from the acp plugin instead of agent-default-model.
  acpPatch = pkgs.writeText "dsh-acp.yml" (
    builtins.replaceStrings [ "agent-default-model" ] [ "acp" ] (
      builtins.readFile ./dsh/cordis.patch.yml
    )
  );
  loadOpenRouterKey = ''
    if [[ -z "$OPENROUTER_API_KEY" ]]; then
      if OPENROUTER_API_KEY=$(/usr/bin/security find-generic-password -s openrouter -a "${username}" -w 2>/dev/null); then
        export OPENROUTER_API_KEY
      else
        unset OPENROUTER_API_KEY
      fi
    fi
  '';
in
{
  imports = [
    ./docker.nix
    ./icloud-exclude.nix
    ./karabiner.nix
    ./vim.nix
  ];

  home.username = username;
  home.homeDirectory = "/Users/${username}";
  home.stateVersion = "25.05";

  home.packages = with pkgs; [
    ripgrep
    watch
    awscli2
    # Coding agents. Updated with `nix flake update`; their own auto-updaters
    # are disabled. Settings in ~/.claude, ~/.codex and ~/.pi are left
    # unmanaged because the tools write to them.
    claude-code
    codex
    pi-coding-agent
    # Existing shells and GUI launches may not have sourced the zsh configuration.
    (writeShellScriptBin "dsh" ''
      ${loadOpenRouterKey}
      exec ${lib.getExe deepseekHarness} "$@"
    '')
  ];

  # Keep the patches writable so dsh can save settings between activations.
  home.activation.dshProfiles = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    installDshPatch() {
      local patchFile="$HOME/.dsh/profiles/$1/cordis.patch.yml"
      if ! cmp -s "$2" "$patchFile"; then
        if [[ -f "$patchFile" && ! -e "$patchFile.before-nix" ]]; then
          run cp -p "$patchFile" "$patchFile.before-nix"
        fi
        run ${pkgs.coreutils}/bin/install -Dm600 "$2" "$patchFile"
      fi
    }
    installDshPatch web ${./dsh/cordis.patch.yml}
    installDshPatch acp ${acpPatch}
  '';

  # Tools installed outside Nix (e.g. by their own install scripts) live here.
  home.sessionPath = [ "$HOME/.local/bin" ];

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    initContent = ''
      # Secrets and machine-local settings (not managed by Nix).
      [ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"

      ${loadOpenRouterKey}
    '';
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
    settings = {
      user = {
        name = "sonesuke";
        email = "iamsonesuke@gmail.com";
      };
      core.autocrlf = "input";
    };
    # Sign every commit and tag with SSH so they show as Verified on GitHub.
    # The key has no passphrase, so signing never prompts and works from
    # non-interactive shells (coding agents) too. Its public half must be
    # registered on GitHub as a *Signing Key* (separate from auth keys):
    #   gh ssh-key add ~/.ssh/id_ed25519.pub --type signing
    signing = {
      format = "ssh";
      key = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
      signByDefault = true;
      # Lets `git log --show-signature` / `git verify-commit` check signatures locally.
      allowedSigners = ''
        iamsonesuke@gmail.com namespaces="git" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMK6j3cSj30BK4trrzJRRsAcLK+EX84cI9ydVuMTj0ty
      '';
    };
    ignores = [ "**/.claude/settings.local.json" ];
  };

  # Also registers `gh auth git-credential` as the GitHub credential helper,
  # which is required for expiring tokens to be refreshed during git operations.
  programs.gh = {
    enable = true;
    settings = {
      # Expiring OAuth tokens (gh >= 2.103, public preview): 8h access token,
      # refreshed automatically via a refresh token stored in the keychain.
      expiring_credentials = "enabled";
    };
  };

  # Per-directory environments: `use flake` in .envrc loads a flake's devShell on cd.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableZshIntegration = true;
    # Don't print the long "direnv: export +AR +CC ..." line on cd.
    config.global.hide_env_diff = true;
  };

  # AWS profile switching (`assume <profile>`), replaces awsp.
  programs.granted = {
    enable = true;
    enableZshIntegration = true;
  };
}
