{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  zip,
}:

# uBlock Origin (Firefox/MV2-Build) aus den Quell-Repos — kein Release-Asset-
# Pin: Haupt-Repo auf Commit ac55a03f (Tag 1.73.0), die Filter-/Asset-Listen
# aus uBlockOrigin/uAssets (deren master → dist/build/uAssets/main und
# gh-pages → dist/build/uAssets/prod), jeweils per Commit gepinnt.
# tools/pull-assets.sh des Repos klont uAssets sonst zur Buildzeit online.
let
  ublock = fetchFromGitHub {
    owner = "gorhill";
    repo = "uBlock";
    rev = "ac55a03f7dbeb673b8b3daf46cb0d154b17c6b85"; # Tag 1.73.0
    hash = "sha256-z5JJd5udCMZkVtzUZbN0VKZ0/0aIVdKGYjE7c8ue6tE=";
  };

  uAssetsMain = fetchFromGitHub {
    owner = "uBlockOrigin";
    repo = "uAssets";
    rev = "17a401d37704876386e3068c6c51ae3c76179748"; # master
    hash = "sha256-wPGzfd1OduQQcCVqlm35BWlAuYLLL9kTWoSQrRnI0ek=";
  };

  uAssetsProd = fetchFromGitHub {
    owner = "uBlockOrigin";
    repo = "uAssets";
    rev = "e608d11255febd5b74695fed735a208c3da0f22f"; # gh-pages
    hash = "sha256-8Fbji7HTUyX3MAnUmQ84pJu6l6OUUw7cPdZv/XZoPEI=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "ublock-origin-firefox";
  version = "1.73.0";
  src = ublock;
  nativeBuildInputs = [
    python3
    zip
  ];

  buildPhase = ''
    runHook preBuild
    chmod -R u+w .
    mkdir -p dist/build/uAssets
    cp -r ${uAssetsMain} dist/build/uAssets/main
    cp -r ${uAssetsProd} dist/build/uAssets/prod
    chmod -R u+w dist/build/uAssets
    bash tools/make-firefox.sh all
    runHook postBuild
  '';

  # Entpacktes Extension-Verzeichnis (manifest.json im Wurzelverzeichnis) —
  # Epiphany lädt das direkt aus ~/.local/share/epiphany/web_extensions/<name>.
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r dist/build/uBlock0.firefox/. $out/
    runHook postInstall
  '';

  meta = {
    description = "uBlock Origin Firefox-Build (MV2) aus dem Quell-Repo";
    homepage = "https://github.com/gorhill/uBlock";
    license = lib.licenses.gpl3Plus;
  };
}
