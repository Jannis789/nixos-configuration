# CLI-Adapter: ohne Display bedienbar (Shell, TUI, Agenten, Sync-Services).
{
  imports = [
    ./atuin.nix
    ./starship.nix
    ./ssh.nix
    ./gh.nix
    ./goose.nix
    ./heron.nix
    ./terminal-browser.nix
    ./rclone-kdbx.nix
  ];
}
