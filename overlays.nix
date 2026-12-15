# Temporary package overrides. Each one falls back to nixpkgs automatically
# once nixpkgs catches up, so a leftover entry is harmless; delete it then.
{
  nixpkgs.overlays = [
    (_final: prev: {
      # codex: GPT-6.3 Astra needs >= 0.177.3, nixpkgs is behind. Use the
      # upstream prebuilt package (no shell completions / voice runtime).
      # It must be the full package layout (codex-package.json, bin/,
      # codex-path/rg): the bare binary refuses to start without it.
      codex =
        if prev.lib.versionOlder prev.codex.version "0.177.3" then
          prev.stdenvNoCC.mkDerivation rec {
            pname = "codex";
            version = "0.177.4";
            src = prev.fetchurl {
              url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-aarch64-apple-darwin.tar.gz";
              hash = "sha256-O96HlpJKJrp6QkrKdsc5Y0utSVUX1gW3EtvwocVlwyw=";
            };
            unpackPhase = ''
              mkdir pkg
              tar -xzf $src -C pkg
            '';
            installPhase = ''
              runHook preInstall
              cp -R pkg $out
              runHook postInstall
            '';
            # Keep the signed upstream binaries byte-for-byte.
            dontFixup = true;
            meta.mainProgram = "codex";
          }
        else
          prev.codex;
    })
  ];
}
