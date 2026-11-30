# Remote-Desktop-Adapter: Sunshine (virtueller Monitor, Eingabe ueber mutter),
# Portal-Patch fuer virtuelle Monitore, gdrd-vnc und Selkies (derzeit aus).
{ }:
let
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

              patch -p1 < ${../assets/patches/sunshine-mutter-input.patch}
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
  # Patch: assets/patches/xdg-desktop-portal-gnome-*.patch
  # Rückbau: Block entfernen (dann kommt der virtuelle Monitor mit der
  # Größe hoch, die mutter selbst wählt).
  xdg-desktop-portal-gnome-virtual = final: prev: {
    xdg-desktop-portal-gnome = prev.xdg-desktop-portal-gnome.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ../assets/patches/xdg-desktop-portal-gnome-virtual-monitor-size.patch
      ];
    });
  };

  grd-vnc = final: prev: {
    # libvncserver wählt beim SetEncodings-Handshake das erste Encoding aus
    # der Client-Liste als "preferred". RFB erlaubt dem Server aber jedes
    # client-angefragte Encoding — der Patch lässt Tight gewinnen, sobald
    # der Client es anbietet (auch wenn er es z. B. hinter Hextile listet).
    libvncserver = prev.libvncserver.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../assets/patches/libvncserver-prefer-tight.patch ];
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
  selkies = final: prev: {
    selkies = final.callPackage ../packages/selkies.nix { };
  };

in
{
  inherit
    sunshine-virtual
    xdg-desktop-portal-gnome-virtual
    grd-vnc
    selkies
    ;
}
