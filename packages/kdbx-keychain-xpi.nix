{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs,
}:

# KDBX-Keychain (Firefox-Build) aus dem Quell-Repo — kein Release-Asset-Pin:
# Repo-Commit 2698c7d1 (Tag v0.1.10). Die npm-Abhängigkeiten werden aus dem
# package-lock.json dieses Commits geholt (npmDepsHash, fetcherVersion 2 für
# npm-Workspaces). Ergebnis ist das entpackte Extension-Verzeichnis.
let
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "kdbx-keychain-extension";
    rev = "2698c7d142c6367a6c3e61b73806948ae001a92d"; # Tag v0.1.10
    hash = "sha256-S5xvIwkLD3h0BYuD4ejXTN58eoBYiDnXIgQ06bwmyBI=";
  };
in
buildNpmPackage {
  pname = "kdbx-keychain-firefox";
  version = "0.1.10";
  inherit src;
  inherit nodejs;

  npmDepsHash = "sha256-7yxhWDLB5ZWe+2jKs01itCnPpTb47na1H0+m45kORz0=";
  npmDepsFetcherVersion = 2;
  npmBuildScript = "build:firefox";

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r packages/extension/dist/firefox/. $out/
    runHook postInstall
  '';

  meta = {
    description = "KDBX-Keychain Firefox-/MV3-Build aus dem Quell-Repo";
    homepage = "https://github.com/Jannis789/kdbx-keychain-extension";
  };
}
