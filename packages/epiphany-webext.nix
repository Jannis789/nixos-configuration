{
  epiphany,
  libpwquality,
  fetchFromGitHub,
}:

# Epiphany (GNOME Web) mit WebExtension-Unterstützung aus dem eigenen Fork
# github:Jannis789/epiphany-webextension, Default-Branch `main`. Upstream-
# Rezept aus nixpkgs, nur Source/Version getauscht. Rev = main-HEAD
# (Merge von feature/webext-ubo-kdbx); Update: rev + hash anfassen.
epiphany.overrideAttrs (old: {
  pname = "epiphany-webext";
  version = "51.2+20261217";
  src = fetchFromGitHub {
    owner = "Jannis789";
    repo = "epiphany-webextension";
    rev = "8727437c81cd40e983efa8f44d379ea9a630368e";
    hash = "sha256-Q0D3EpdcDlVLWq4aP6pePgFaSXoO6drmYEn/9VQ/n6c=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
})
