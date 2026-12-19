{
  epiphany,
  libpwquality,
  libsoup-h2-trailers,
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
    rev = "c9e50052bdbe046ef49d1b952252a06bcb68377e";
    hash = "sha256-OzYBURSMFj3PH8BiLWlH7Zl6vhhELjlGMUB75U0JZUs=";
  };
  patches = [ ];
  buildInputs = old.buildInputs ++ [ libpwquality ];
  # Der WebKitNetworkProcess erbt LD_LIBRARY_PATH von Epiphany. Die gepatchte
  # libsoup hat denselben SONAME wie die ungepatchte aus dem WebKit-Closure
  # und gewinnt daher zur Laufzeit.
  preFixup = (old.preFixup or "") + ''
    gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : "${libsoup-h2-trailers}/lib")
  '';
})
