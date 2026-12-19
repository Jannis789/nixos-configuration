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
    rev = "99317bc77e2dad2add1d0f48a0e12064ebda10ed";
    hash = "sha256-3giiRs2TvrcjRold+j3pVCUm+0GX/FJnzf2ZrlnZi0Y=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
