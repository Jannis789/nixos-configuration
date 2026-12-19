{
  epiphany,
  libpwquality,
  fetchFromGitHub,
}:

# Epiphany (GNOME Web) mit WebExtension-Unterstützung aus dem eigenen Fork
# github:Jannis789/epiphany-webextension, Default-Branch `main`. Upstream-
# Rezept aus nixpkgs, nur Source/Version getauscht. Rev = main-HEAD
# (feature/webext-ubo-kdbx inkl. MV3 action + storage.managed); Update: rev + hash anfassen.
epiphany.overrideAttrs (old: {
  pname = "epiphany-webext";
  version = "51.2+20261219";
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "epiphany-webextension";
    rev = "5d164791a5aaf01a88582c0ae24ed2e38440e3c0";
    hash = "sha256-5oeNAB3e0P6uw/L7U6KxScsf7GPEzFbiWRyBHvdQiRY=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
