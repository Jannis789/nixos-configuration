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
    rev = "ee201445ce41cadcf8786e808fae0cb0a1cc7ef0";
    hash = "sha256-GLGb5g4265sb76DqCiEpvpDe2O0KhyuPV5cDp4jrt94=";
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
