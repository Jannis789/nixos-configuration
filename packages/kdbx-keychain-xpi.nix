{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs,
}:

# KDBX-Keychain (Firefox-Build) aus dem Quell-Repo — kein Release-Asset-Pin:
# Repo-Commit 8efbf229 (Tag v0.1.11). Die npm-Abhängigkeiten werden aus dem
# package-lock.json dieses Commits geholt (npmDepsHash, fetcherVersion 2 für
# npm-Workspaces). Ergebnis ist das entpackte Extension-Verzeichnis.
let
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "kdbx-keychain-extension";
    rev = "8efbf229929c4d212c7fd06e5929ab762c82ff54"; # Tag v0.1.11
    hash = "sha256-LhjYYWoV9lXydmwrflu7fsL/h8teu2SFvaMF7KLFWow=";
  };
in
buildNpmPackage {
  pname = "kdbx-keychain-firefox";
  version = "0.1.11";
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
