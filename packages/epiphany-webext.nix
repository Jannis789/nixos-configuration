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
    rev = "cd5c6b97b1e0b3c2b19b304107670849df19f4e2";
    hash = "sha256-T0AzftEy7qvsZpOThW7I1I26jtK+KJB28ciNx3G2FyE=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
