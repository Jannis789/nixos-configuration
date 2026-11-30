# Web-Adapter: VS Code im Browser (code-insiders serve-web) hinter nginx.
# Die Optionen liegen in modules/options/vscode-insiders.nix.
#
# Wichtig: Der Browser-Client haelt User-Settings lokal (wie Remote-SSH) —
# data/User/settings.json wird ignoriert. Deshalb schreibt der Seed die
# Settings zusaetzlich als Machine-Settings; die liest der Server aus und
# sie greifen auch fuer WINDOW-scoped Keys wie workbench.colorTheme.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.vscode-insiders;
in
{
  config = lib.mkIf cfg.serveWeb.enable {
    systemd.user.services.vscode-insiders-web = lib.mkIf cfg.serveWeb.enable {
      Unit = {
        Description = "VS Code Insiders Web-UI (serve-web)";
      };
      Service = {
        ExecStart = toString (
          [
            "${cfg.package}/bin/code-insiders"
            "serve-web"
            "--host"
            "127.0.0.1"
            "--port"
            (toString cfg.serveWeb.port)
            "--server-base-path"
            cfg.serveWeb.serverBasePath
            "--server-data-dir"
            "${config.home.homeDirectory}/.local/share/vscode-insiders-web"
            "--without-connection-token"
            "--accept-server-license-terms"
            "--disable-telemetry"
          ]
          ++ lib.optionals (cfg.serveWeb.defaultFolder != null) [
            "--default-folder"
            cfg.serveWeb.defaultFolder
          ]
        );

        ExecStartPre = toString ([
          "${pkgs.python3}/bin/python3"
          "${pkgs.writeText "vscode-web-seed.py" ''
            import json, os, glob
            home = os.path.expanduser("~")
            D = home + "/.local/share/vscode-insiders-web"
            ext = D + "/extensions"
            os.makedirs(ext, exist_ok=True)
            os.makedirs(D + "/data/User", exist_ok=True)
            os.makedirs(D + "/data/Machine", exist_ok=True)
            settings = json.loads(${builtins.toJSON (builtins.toJSON cfg.settings)})
            # Achtung: Der Browser-Client haelt User-Settings lokal (wie Remote-SSH) —
            # data/User/settings.json wird von serve-web ignoriert (verifiziert 2026-11-30).
            # Machine-Settings kommen dagegen vom Server und greifen im Web-Client,
            # auch fuer WINDOW-scoped Keys wie workbench.colorTheme.
            open(D + "/data/User/settings.json", "w").write(json.dumps(settings))
            open(D + "/data/Machine/settings.json", "w").write(json.dumps(settings))
            entries = json.load(open(home + "/.vscode-insiders/extensions/extensions.json"))
            for l in glob.glob(ext + "/*"):
                if os.path.islink(l):
                    os.unlink(l)
            reg_path = ext + "/extensions.json"
            reg = json.load(open(reg_path)) if os.path.exists(reg_path) else []
            # manuell (Marketplace) installierte Extensions behalten: echte
            # Verzeichnisse, die noch existieren
            keep = [
                e for e in reg
                if os.path.isdir(e["location"]["path"])
                and not os.path.islink(e["location"]["path"])
            ]
            out = list(keep)
            for e in entries:
                name = os.path.basename(e["location"]["path"])
                target = os.path.realpath(e["location"]["path"])
                if not os.path.isdir(target):
                    raise SystemExit("Extension-Ordner fehlt: " + name)
                os.symlink(target, ext + "/" + name)
                ne = dict(e)
                ne["location"] = {"$mid": 1, "path": ext + "/" + name, "scheme": "file"}
                ne["relativeLocation"] = name
                out.append(ne)
            json.dump(out, open(reg_path, "w"))
          ''}"
        ]);
        Environment = [

          "NIX_LD=${pkgs.stdenv.cc.bintools.dynamicLinker}"
          "NIX_LD_LIBRARY_PATH=${
            lib.makeLibraryPath [
              (pkgs.lib.getLib pkgs.stdenv.cc.cc)
              pkgs.zlib
            ]
          }"
        ];
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = [ "default.target" ];
    };

  };
}
