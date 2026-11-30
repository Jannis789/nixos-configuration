# User-Services, die im Browser erreichbar sind (kein Desktop-Fenster, aber
# auch kein Systemdienst — sie laufen als systemd --user).
{
  imports = [
    ./vscode-serve-web.nix
  ];
}
