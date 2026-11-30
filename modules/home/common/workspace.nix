{
  lib,
  pkgs,
  ...
}:
let
  # Repos, die nach ~/workspace geklont werden, falls sie fehlen.
  # Nur oeffentliche Repos: die URL-Liste landet im Nix-Store und in jedem
  # Build-Log (world-readable). Private Repos (secrets,
  # nixos-configuration-private) und lokale Experimente stehen bewusst nicht
  # drin. nixos-configuration selbst auch nicht — das ist der Checkout, aus
  # dem dieser Aktivierungscode kommt. Alte Repos (GtkChess, SnakeJava,
  # spring-cart, MES_SystemMonitor, gtkChess) werden bei Bedarf von Hand
  # geklont statt bei jeder Aktivierung mitgezogen.
  repos = {
    heron = "git@github.com:Jannis789/heron.git";
    kdbx-keychain-extension = "git@github.com:Jannis789/kdbx-keychain-extension.git";
    nixvim = "git@github.com:Jannis789/nixvim.git";
    vscode-sql-ext = "git@github.com:Jannis789/vscode-sql-ext.git";
    web-control-monitor = "git@github.com:Jannis789/web-control-monitor.git";
  };
in
{
  home.activation.workspace = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ensure() {
      if [ ! -d "$HOME/workspace/$1" ]; then
        # Kein Prompt: ohne SSH-Key oder offline soll der Switch nicht haengen.
        # Fehlschlag bricht die Aktivierung nicht ab, ein Clone ist Komfort.
        if ! GIT_TERMINAL_PROMPT=0 $DRY_RUN_CMD ${pkgs.git}/bin/git clone --quiet "$2" "$HOME/workspace/$1"; then
          echo "workspace: clone von $2 fehlgeschlagen (SSH-Key? offline?) — $1 bleibt leer" >&2
        fi
      fi
    }
    ${lib.concatStringsSep "\n    " (
      lib.mapAttrsToList (name: url: "ensure ${lib.escapeShellArg name} ${lib.escapeShellArg url}") repos
    )}
  '';
}
