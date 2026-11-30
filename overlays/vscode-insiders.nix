# vscode-insiders: versioniertes Insiders-Artefakt (immutable CDN-URL).
# Bump: curl -s "https://update.code.visualstudio.com/api/update/linux-x64/insider/latest"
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
in
{
  inherit vscode-insiders;
}
