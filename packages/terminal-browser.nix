{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  patchelf,
  tmux,
  alsa-lib,
  atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libglvnd,
  libX11,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libxcb,
  libXrandr,
  libxkbcommon,
  nspr,
  nss,
  pango,
  udev,
}:

# Gepacktes Upstream-Tarball (zenbu-labs/terminal-browser) als Nix-Derivat.
# Stil wie packages/helium.nix: kein autoPatchelfHook, stattdessen
# Interpreter-Patch auf den gebündelten ELFs + LD_LIBRARY_PATH-Wrapper.
let
  version = "0.15.3";

  # Laufzeit-Libs des Electron-Binaries "pixel" (vgl. packages/helium.nix)
  runtimeLibs = [
    alsa-lib
    atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libglvnd
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libxcb
    libXrandr
    libxkbcommon
    nspr
    nss
    pango
    udev
    # node-Addon pixel.node (dlopen) braucht libstdc++/libgcc
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "terminal-browser";
  inherit version;

  src = fetchurl {
    url = "https://terminal-browser.sh/install/dl/stable/v${version}/terminal-browser-linux-x64.tar.gz";
    hash = "sha256-JE6ZW1VO2yn2bPB/f4MKdoha5qb6Iz3sU5gL+wpQlUE=";
  };

  sourceRoot = "terminal-browser";

  nativeBuildInputs = [
    makeWrapper
    patchelf
  ];
  buildInputs = runtimeLibs;

  # Upstream ist bereits stripped; dontStrip erhält zusätzlich das
  # setuid-Bit von chrome-sandbox.
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/terminal-browser
    cp -rT . $out/lib/terminal-browser

    # NixOS hat keinen /lib64-Loader — Interpreter auf die Nix-glibc setzen
    # (vgl. patchelf-Block in packages/helium.nix). pixel hat RPATH $ORIGIN
    # und findet libffmpeg/libvulkan/libvk_swiftshader selbst.
    for f in electron/pixel electron/chrome_crashpad_handler electron/chrome-sandbox agent-browser/bin/agent-browser; do
      patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
        "$out/lib/terminal-browser/$f" 2>/dev/null || true
    done

    # RPATH statt LD_LIBRARY_PATH: Der CLI startet Split-Panes über den
    # INNEREN bin/terminal-browser (clientLaunchCommand) — ohne die
    # LD_LIBRARY_PATH-Kette des /out/bin-Wrappers, mit der nackten Env des
    # tmux-Servers. Ohne RPATH crasht pixel dort sofort mit
    # "libglib-2.0.so.0: cannot open shared object file" (Status 127), der
    # Split-Pane verschwindet und `open` endet mit
    # "browser did not register within 20s (is the split open?)". Gleiche
    # Problematik beim Daemon (spawnDaemon erbt nur die CLI-Env).
    # $ORIGIN zuerst: gebündelte libffmpeg/libvulkan/libvk_swiftshader
    # müssen die Store-Libs schlagen.
    for f in electron/pixel electron/chrome_crashpad_handler electron/chrome-sandbox agent-browser/bin/agent-browser; do
      patchelf --set-rpath "$out/lib/terminal-browser/electron:\$ORIGIN:${lib.makeLibraryPath runtimeLibs}:${stdenv.cc.cc.lib}/lib" \
        "$out/lib/terminal-browser/$f" 2>/dev/null || true
    done

    # Chromium-SUID-Sandbox-Helper (siehe security.wrappers, falls gewünscht)
    chmod 4755 $out/lib/terminal-browser/electron/chrome-sandbox || true

    mkdir -p $out/bin
    makeWrapper $out/lib/terminal-browser/bin/terminal-browser $out/bin/terminal-browser \
      --prefix LD_LIBRARY_PATH : "$out/lib/terminal-browser/electron:${lib.makeLibraryPath runtimeLibs}" \
      --prefix PATH : "${lib.makeBinPath [ tmux ]}"

    runHook postInstall
  '';

  meta = with lib; {
    description = "A real browser that runs inside your terminal";
    homepage = "https://github.com/zenbu-labs/terminal-browser";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "terminal-browser";
  };
}
