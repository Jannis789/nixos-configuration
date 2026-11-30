{
  imports = [
    ./remote-desktop.nix
    ./sunshine.nix
    ./moonlight-web.nix
    # Selkies deaktiviert (2026-11-24): kann keine adaptive Aufloesung und
    # belegt dieselbe einzige RemoteDesktop-Session von mutter wie Sunshine.
    # ./selkies.nix
  ];
}
