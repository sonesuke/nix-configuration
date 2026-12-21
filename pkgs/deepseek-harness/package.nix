# DeepSeek Harness (dsh), built from the npm registry tarball.
#
# nixpkgs has `deepseek-harness`, but it builds from the GitHub monorepo and
# is Linux-only, so Hydra does not cache it for Darwin. The published npm
# package ships prebuilt JS, so only the npm dependencies have to be fetched.
#
# To update:
#   1. Bump `version` and set `src.hash` / `npmDepsHash` to lib.fakeHash.
#   2. Regenerate the lockfile from the new tarball:
#        curl -sL https://registry.npmjs.org/@deepseek-ai/dsh/-/dsh-<version>.tgz | tar xz
#        cd package && npm install --package-lock-only --ignore-scripts
#        cp package-lock.json <this dir>/
#   3. Build and copy the real hashes from the mismatch errors.
{
  lib,
  buildNpmPackage,
  fetchurl,
  nodejs_24,
}:
buildNpmPackage (finalAttrs: {
  pname = "deepseek-harness";
  version = "0.3.0-rc.4";

  src = fetchurl {
    url = "https://registry.npmjs.org/@deepseek-ai/dsh/-/dsh-${finalAttrs.version}.tgz";
    hash = "sha256-tPsdRBoiSa0Pv9rb5Dli3JNh7JAYaSG5yOk9YVrOg4I=";
  };

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-a6W0gLfSZVWP3sMd4rLLVz7To4MlvlhHpGY6qD7CidU=";

  nodejs = nodejs_24;

  # The tarball is already built.
  dontNpmBuild = true;

  # Native addons (node-pty etc.) ship prebuilds for Darwin, so npm install
  # scripts are not needed.

  postInstall = ''
    pkgDir=$out/lib/node_modules/@deepseek-ai/dsh

    # node-addon-require-builtin scans the node binary for a known machine-code
    # pattern, which toolchain-built Node (nixpkgs) does not match, so every
    # profile boot fails with Unsupported/no-getter. Under --expose-internals
    # a plain require() of internal modules works, so prefer that. Same
    # workaround as nixpkgs' deepseek-harness, applied to the published JS.
    substituteInPlace $pkgDir/node_modules/node-addon-require-builtin/lib/index.js \
      --replace-fail \
        'function requireBuiltin(moduleId) {' \
        'function requireBuiltin(moduleId) {
        if (process.execArgv.includes("--expose-internals")) {
            try { return require(moduleId); } catch {}
        }'

    # Replace the default bin wrapper so node always gets --expose-internals.
    rm $out/bin/dsh
    makeWrapper ${nodejs_24}/bin/node $out/bin/dsh \
      --add-flags "--expose-internals $pkgDir/lib/bin.js"
  '';

  meta = {
    description = "AI agent harness with a plugin-based architecture";
    homepage = "https://github.com/deepseek-ai/deepseek-harness";
    license = lib.licenses.mit;
    mainProgram = "dsh";
    platforms = lib.platforms.darwin ++ lib.platforms.linux;
  };
})
