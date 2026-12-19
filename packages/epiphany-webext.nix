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
    rev = "a8dd9c5fef15dbde35da8f4edfa0446f1747d889";
    hash = "sha256-toRCqRqvOjMmoi5b/tyiIUXY1yJ4J8yYsqtkjC/S3/k=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
