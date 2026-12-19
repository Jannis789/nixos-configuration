{
  epiphany,
  libpwquality,
  fetchFromGitHub,
}:

# Epiphany (GNOME Web) mit WebExtension-Unterstützung aus dem eigenen Fork
# github:Jannis789/epiphany-webextension, Default-Branch `main`. Upstream-
# Rezept aus nixpkgs, nur Source/Version getauscht. Rev = main-HEAD
# (feature/webext-ubo-kdbx inkl. policies.json force_installed); Update: rev + hash anfassen.
epiphany.overrideAttrs (old: {
  pname = "epiphany-webext";
  version = "51.2+20261219";
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "epiphany-webextension";
    rev = "0d47d4d4270be970d69dce15eb3a922cc9ddaa8e";
    hash = "sha256-ZyyaZo/DK/L9x2sBgwtTOKiKO7C+7kjPLs8bFOYchwQ=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
