# Ghostty + tmux-Substrat: Jedes Ghostty-Fenster/Tab startet sofort tmux.
# Ghostty behält seine NATIVEN Tabs (jede Tab-Surface führt `command` neu
# aus und bekommt eine eigene tmux-Session g0, g1, …); Panes, Splits und
# Scripting laufen danach in tmux. Damit ist $TMUX in jeder interaktiven
# Shell gesetzt — terminal-browser läuft nativ (tmux-Adapter, kitty-
# Graphics via allow-passthrough) und eine uniforme Terminal-API (tmux-
# Verben) funktioniert identisch in Ghostty und im Web-Terminal.
#
# Namensraum auf dem geteilten default-Socket: Desktop = g<n>, Web-Terminal
# = webterm-* (modules/nixos/web/web-terminal.nix). Keine Überschneidung.
{
  pkgs,
  lib,
  ...
}:
let
  ghosttyTmuxStart = pkgs.writeShellApplication {
    name = "ghostty-tmux-start";
    runtimeInputs = [ pkgs.tmux ];
    text = ''
      # Kleinste freie Desktop-Session (g0, g1, …) — deterministisch und
      # unabhängig von der Anzahl geöffneter Ghostty-Tabs/Fenster.
      n=0
      while tmux has-session -t "g$n" 2>/dev/null; do
        n=$((n+1))
      done

      # Vordergrund-Client auf dem Ghostty-pty (=> $TMUX gesetzt). Die
      # Session stirbt beim Schließen des Tabs: destroy-unattached gilt
      # NUR hier pro Session — webterm-Sessions müssen detached überleben.
      if tmux new-session -s "g$n" \; set-option -t "g$n" destroy-unattached on; then
        exit 0
      fi
      # Fallback: nie ein totes Ghostty-Tab, falls tmux nicht starten kann.
      exec /bin/sh -l
    '';
  };
in
{
  programs.ghostty = {
    enable = true;
    package = pkgs.ghostty;
    settings = {
      # Pro Fenster/Tab: sofort tmux (siehe Launcher oben).
      command = lib.getExe ghosttyTmuxStart;
      # Übernommen aus der bisherigen Hand-Config (~/.config/ghostty/config),
      # die HM mit diesem Modul übernimmt (Backup via backupFileExtension).
      keybind = "ctrl+v=paste_from_clipboard";
    };
  };

  # tmux ist das Substrat jeder interaktiven Shell (Ghostty-Tabs, Web-
  # Terminal, terminal-browser). Bisher war es nur über Wrapper-PATHs
  # erreichbar: ghostty-tmux-start und der web-terminal-Service prependen
  # den Store-Pfad. Eine Login-Shell, die PATH aus /etc/profile aufbaut,
  # fand damit kein tmux — seit dem Guard-Fix in web-terminal.nix auch in
  # den Web-Terminal-Tabs nicht mehr (und ohnehin nicht über SSH). Ins
  # Profil: dann ist tmux in jeder Shell dieses Users.
  home.packages = [ pkgs.tmux ];

  # tmux.conf gilt für ALLE tmux-Clients dieses Users: Desktop-Launcher UND
  # Web-Terminal-Service (läuft als jannis, gleicher default-Socket, liest
  # dieselbe XDG-Config). Graphics-kritisch: allow-passthrough + escape-time 0.
  xdg.configFile."tmux/tmux.conf".text = ''
    # Kitty-Graphics/DA-Passthrough (tmux 3.8: Pane-Option, global gesetzt;
    # terminal-browser setzt zusätzlich pro Pane `set -p allow-passthrough on`).
    set -g allow-passthrough on
    set -sg escape-time 0
    set -g focus-events on
    set -g mouse on
    set -g history-limit 50000
    set -s set-clipboard on
    set -s default-terminal "tmux-256color"
    # Statuszeile aus: tmux ist hier reines Substrat, die Struktur zeigt das
    # umgebende Terminal (Ghostty-Tab-Leiste bzw. Web-Terminal-Tab-Leiste).
    # Die grüne tmux-Default-Bar wäre doppeltes Chrome. Zum Ad-hoc-Anzeigen:
    # `tmux set status on`.
    set -g status off
  '';
}
