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
  version = "51.2+20261218";
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "epiphany-webextension";
    rev = "bf74e26ea05f0f6420574d901ec3146185d29bff";
    hash = "sha256-SKioCugojJOF4s0NnnPdJcr+pkMoA1GgQAVaDgRRedo=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
