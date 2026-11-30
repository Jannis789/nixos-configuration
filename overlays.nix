{ }:
let
  vscode-insiders = final: prev: {
    vscode-insiders = (prev.vscode.override { isInsiders = true; }).overrideAttrs (oldAttrs: {
      # Versioniertes Insiders-Artefakt 1.149.0-insider (immutable CDN-URL),
      # gepinnt am sha256 der Tarball-Datei. Bump: curl -s "https://update.code.visualstudio.com/api/update/linux-x64/insider/latest"
      src = builtins.fetchTarball {
        url = "https://vscode.download.prss.microsoft.com/dbazure/download/insider/ece165ef0878f6e663a4dd0f1ef99fd318f64443/code-insider-x64-1796030358.tar.gz";
        sha256 = "sha256-GA/hEvSbfb1gUKGPgjUstoI/qloTxMp1v/O8D2MuSQw=";
      };
      version = "latest";
      buildInputs = oldAttrs.buildInputs ++ [
        prev.krb5
        prev.libsoup_3
        prev.webkitgtk_4_1
      ];
    });
  };

  # Sunshine mit VIRTUAL-Quellentyp: der Portal-Backend fragt bei
  # ScreenCast.SelectSources einen virtuellen Monitor an (Portal-Wert 4)
  # statt eines physischen. Zweck: Stream-Auflösung unabhängig von den
  # Monitor-Modi. Zwei Ersetzungen, kein Patch-File nötig.
  # Rückbau: diesen Block entfernen.
  sunshine-virtual = final: prev: {
    sunshine = prev.sunshine.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
              substituteInPlace src/platform/linux/portalgrab.cpp \
                --replace-fail 'constexpr uint32_t SOURCE_TYPE_MONITOR = 1;' \
                               'constexpr uint32_t SOURCE_TYPE_MONITOR = 1;
        constexpr uint32_t SOURCE_TYPE_VIRTUAL = 4;' \
                --replace-fail 'g_variant_new_uint32(SOURCE_TYPE_MONITOR)' \
                               'g_variant_new_uint32(SOURCE_TYPE_VIRTUAL)' \
                --replace-fail 'bool use_screencast_only = !try_remote_desktop_session(loop, &session_path, session_token);' \
                               'bool use_screencast_only = true; (void) session_token;'

              # Kein kombiniertes RemoteDesktop+ScreenCast-Portal-Session mehr
              # (Zeile darüber): bei einer RemoteDesktop-Session verlangt
              # xdg-desktop-portal-gnome für Start einen Bestätigungsdialog
              # ("Fernsteuerung erlauben"). In der headless Session gibt es kein
              # Display für den Dialog — Start bleibt hängen bzw. liefert
              # response=2 (cancelled). Reine ScreenCast-Sessions mit
              # types=VIRTUAL laufen dagegen über den Bypass im Portal-Patch
              # dialogfrei. Die Portal-RemoteDesktop-Session wird hier auch nicht
              # gebraucht: Tastatur/Maus gehen über org.gnome.Mutter.RemoteDesktop
              # direkt in den Compositor (Patch unten).

              # Tastatur/Maus über org.gnome.Mutter.RemoteDesktop in den Compositor
              # einspeisen, statt kernelweite uinput-Geräte anzulegen (die landen am
              # physischen Seat und damit am echten Schreibtisch).
              #
              # Der Patch verwirft die RemoteDesktop-Session außerdem beim Start
              # jedes Streams und prüft sie im Betrieb (alle 5 s). Grund: mutter
              # räumt diese Sessions selbst ab — am 2026-11-25 war die um 08:21
              # angelegte Session eine Stunde später weg (UnknownMethod am
              # Objektpfad), und Sunshine schickte jeden Tastendruck weiter an den
              # toten Pfad. Ergebnis: Bild lief, Eingabe tot, keine Fehlermeldung.
              # Portal-Capture ohne DMA-BUF: Speicher-Puffer + CPU-Upload.
              # 2026-11-25, nach drei Reboots belegt:
              #   * Kaltstart, Angebot "alle Modifier": die Negotiation waehlt
              #     MemPtr -> Sunshine fuellt keinen DMA-BUF-Descriptor, der
              #     VAAPI-VRAM-Konverter importiert trotzdem -> EGL_BAD_PARAMETER
              #     (0x300C, "fourcc=00000000 pitch=0"), jedes Frame verworfen,
              #     Bild schwarz.
              #   * Kaltstart, Angebot "nur LINEAR": mutter kann das nicht liefern
              #     -> "PipeWire stream error 'no more input formats'", der Stream
              #     startet gar nicht mehr.
              #   * Warmstart (Dienst neu gestartet, ohne Reboot): DMA-BUF+LINEAR
              #     funktionierte. Der GPU-Import-Pfad ist also nicht generell
              #     kaputt, sondern haengt am Zustand des Boots.
              # Konsequenz: den GPU-Import-Pfad ganz meiden. Sunshine fordert nur
              # noch MemPtr-Puffer an (use_dmabuf = false) und der Encoder nimmt
              # den RAM-Konverter (va_ram_t: Textur-Upload aus dem CPU-Puffer -
              # derselbe Pfad, den x11- und KMS-Backend benutzen). Kostet eine
              # Speicherkopie pro Frame, ist dafuer unabhaengig von GPU, Modifiern,
              # Boot-Reihenfolge und Verkabelung.
              # Rueckbau: diese substituteInPlace-Zeile entfernen.
              substituteInPlace src/platform/linux/pipewire.cpp \
                --replace-fail 'bool use_dmabuf = n_dmabuf_infos > 0 &&' \
                               'bool use_dmabuf = false &&'

              # Der Konverter wurde bisher allein danach gewaehlt, ob die GPU
              # DMA-BUF-Formate ANBIETET (nicht danach, was PipeWire wirklich
              # liefert). Bei MemPtr-Frames importiert va_vram_t dann ins Leere
              # (leerer Descriptor). Mit Speicher-Puffern ist der RAM-Pfad richtig.
              substituteInPlace src/platform/linux/pipewire.cpp \
                --replace-fail 'return va::make_avcodec_encode_device(width, height, n_dmabuf_infos > 0);' \
                               'return va::make_avcodec_encode_device(width, height, false);'

              # Diagnose: beim Import-Fehler Format/Modifier/Stride mitloggen, sonst
              # sieht man nur den EGL-Fehlercode und raet.
              substituteInPlace src/platform/linux/graphics.cpp \
                --replace-fail 'BOOST_LOG(error) << "Couldn'"'"'t import RGB Image: "sv << util::hex(eglGetError()).to_string_view();' \
                               'BOOST_LOG(error) << "Couldn'"'"'t import RGB Image: "sv << util::hex(eglGetError()).to_string_view() << " fourcc="sv << util::hex(xrgb.fourcc).to_string_view() << " modifier="sv << util::hex(xrgb.modifier).to_string_view() << " pitch="sv << xrgb.pitches[0] << " offset="sv << xrgb.offsets[0];'

              patch -p1 < ${./packages/patches/sunshine-mutter-input.patch}
      '';
    });
  };

  # xdg-desktop-portal-gnome: virtuellen Monitor in Client-Auflösung
  # anlegen. mutter 51 kennt für RecordVirtual die Property "modes"
  # (aa{sv}: size, refresh-rate, is-preferred), aber der ScreenCast-
  # Portal-Vertrag hat dafür keine Option und das GNOME-Backend reicht
  # nur cursor-mode durch. Der Patch liest die gewünschte Größe aus
  # ~/.config/sunshine/virtual_monitor_size (geschrieben vom
  # Sunshine-Prep-Command) und hängt sie als preferred mode an.
  # Patch: packages/patches/xdg-desktop-portal-gnome-*.patch
  # Rückbau: Block entfernen (dann kommt der virtuelle Monitor mit der
  # Größe hoch, die mutter selbst wählt).
  xdg-desktop-portal-gnome-virtual = final: prev: {
    xdg-desktop-portal-gnome = prev.xdg-desktop-portal-gnome.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./packages/patches/xdg-desktop-portal-gnome-virtual-monitor-size.patch
      ];
    });
  };

  helium = final: prev: {
    helium = final.callPackage ./packages/helium.nix { };
  };

  selkies = final: prev: {
    selkies = final.callPackage ./packages/selkies.nix { };
  };

  hanabi = final: prev: {
    gnomeExtensions = prev.gnomeExtensions // {
      hanabi = final.callPackage ./packages/hanabi.nix { };
    };
  };

  epiphany-webext = final: prev: {
    epiphany = prev.epiphany.overrideAttrs (old: {
      version = "51.beta";
      patches = [ ];
      buildInputs = old.buildInputs ++ [ final.libpwquality ];
      src = prev.fetchurl {
        url = "mirror://gnome/sources/epiphany/51/epiphany-51.beta.tar.xz";
        hash = "sha256-JP1jMfoWjKrcNr9JFKmuXN/8nQC3ackbufza6xEZ+0M=";
      };
    });
  };

  cockpit-nerdfont = final: prev: {
    cockpit = prev.cockpit.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        FONT_DIR=$out/share/cockpit/static
        cp ${final.nerd-fonts.fira-code}/share/fonts/truetype/NerdFonts/FiraCode/FiraCodeNerdFont-Regular.ttf $FONT_DIR/
        cp ${final.nerd-fonts.fira-code}/share/fonts/truetype/NerdFonts/FiraCode/FiraCodeNerdFont-Bold.ttf $FONT_DIR/

        TJS=$out/share/cockpit/systemd/terminal.js.gz
        zcat $TJS |
          sed -e 's/fontFamily:"Menlo, Monaco, Consolas, monospace"/fontFamily:"FiraCode Nerd Font, Menlo, Monaco, Consolas, monospace"/' \
              -e 's|this.wrapper_element=document.createElement("div")|document.fonts.ready.then(()=>{this.terminal.clearTextureAtlas();this.terminal.refresh(0,this.terminal.rows-1)});this.wrapper_element=document.createElement("div")|' |
          gzip -9 > $TJS.tmp && mv $TJS.tmp $TJS

        TCS=$out/share/cockpit/systemd/terminal.css.gz
        zcat $TCS | cat - <(echo '@font-face{font-family:"FiraCode Nerd Font";src:url("/cockpit/static/FiraCodeNerdFont-Regular.ttf") format("truetype");font-weight:400;font-display:block}@font-face{font-family:"FiraCode Nerd Font";src:url("/cockpit/static/FiraCodeNerdFont-Bold.ttf") format("truetype");font-weight:700;font-display:block}') | gzip -9 > $TCS.tmp && mv $TCS.tmp $TCS
      '';
    });
  };

  ocr-deu = final: prev: {
    gnomeExtensions = prev.gnomeExtensions // {
      native-screenshot-ui-ocr-extended =
        prev.gnomeExtensions.native-screenshot-ui-ocr-extended.overrideAttrs
          (old: {
            postPatch = (old.postPatch or "") + ''
              substituteInPlace ocrProcessor.js \
                --replace "['tesseract', filePath, 'stdout']" "['tesseract', filePath, 'stdout', '-l', 'deu+eng']"
            '';
          });
    };
  };
  # gnome-remote-desktop mit VNC-Backend: upstream/nixpkgs bauen GRD seit 47
  # ohne VNC (meson: -Dvnc=false) — der Daemon lauscht dann nur auf RDP (3389)
  # und grdctl kennt keine vnc-Subcommands. Mit -Dvnc=true + libvncserver
  # kommt der klassische VNC-Server (Port 5900) zurück; Encodings inkl. Tight
  # handelt libvncserver direkt mit dem VNC-Client aus.
  grd-vnc = final: prev: {
    # libvncserver wählt beim SetEncodings-Handshake das erste Encoding aus
    # der Client-Liste als "preferred". RFB erlaubt dem Server aber jedes
    # client-angefragte Encoding — der Patch lässt Tight gewinnen, sobald
    # der Client es anbietet (auch wenn er es z. B. hinter Hextile listet).
    libvncserver = prev.libvncserver.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./packages/patches/libvncserver-prefer-tight.patch ];
    });

    gnome-remote-desktop = prev.gnome-remote-desktop.overrideAttrs (old: {
      mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Dvnc=true" ];
      buildInputs = (old.buildInputs or [ ]) ++ [ final.libvncserver ];
    });
  };

  # GNOME-51-Kompatibilität: nixpkgs baut Extensions aus extensions.gnome.org
  # und pinnt deren metadata.json. Einträge ohne "51" lädt GNOME Shell 51 als
  # OUT OF DATE nicht.
  #
  # - window-calls: upstream-Fix ist reiner Metadata-Bump (PR #58, 2026-11-18).
  # - native-screenshot-ui-ocr-extended (ocr-to-clipboard): Metadata-Bump plus
  #   Code-Fix aus upstream-PR #23 — GNOME 51 hat St.BoxLayout.vertical
  #   entfernt, daher orientation nutzen, wenn die Property existiert.
  gnome-51 = final: prev: {
    gnomeExtensions = prev.gnomeExtensions // {
      window-calls = prev.gnomeExtensions.window-calls.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          sed -i 's/"50"/"50", "51"/' metadata.json
        '';
      });

      native-screenshot-ui-ocr-extended =
        prev.gnomeExtensions.native-screenshot-ui-ocr-extended.overrideAttrs
          (old: {
            postPatch = (old.postPatch or "") + ''
              sed -i 's/"50"/"50", "51"/' metadata.json
              substituteInPlace extension.js --replace-fail "vertical: true," \
                "...('orientation' in St.BoxLayout.prototype
                        ? { orientation: Clutter.Orientation.VERTICAL }
                        : { vertical: true }),"
            '';
          });
    };
  };

  # terminal-browser (zenbu-labs) — gepacktes Upstream-Tarball als Derivat
  # (Original zenbu-labs/terminal-browser hat keinen Flake; kein Fork,
  # nur Packaging). Quelle: packages/terminal-browser.nix, v0.15.3.
  terminal-browser = final: prev: {
    terminal-browser = final.callPackage ./packages/terminal-browser.nix { };
  };
in
{
  inherit
    vscode-insiders
    helium
    hanabi
    epiphany-webext
    cockpit-nerdfont
    ocr-deu
    gnome-51
    grd-vnc
    selkies
    sunshine-virtual
    xdg-desktop-portal-gnome-virtual
    terminal-browser
    ;
}
