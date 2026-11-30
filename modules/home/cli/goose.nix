{
  config,
  lib,
  pkgs,
  goosePkg,
  ...
}:
{

  options.gooseAgent = {
    defaultProvider = lib.mkOption {
      type = lib.types.str;
      default = "custom_zai";
    };
    defaultModel = lib.mkOption {
      type = lib.types.str;
      default = "glm-5.3";
    };
  };

  config =
    let
      # Globale Markdown (goose "tom"-Extension, in config.yaml aktiv): wird
      # über GOOSE_MOIM_MESSAGE_FILE in JEDE Session injiziert. Dient als
      # Skills-Index (Name + 1-Zeiler), weil die Prompt-Skillliste nicht
      # vertrauenswürdig ist — ein kaputtes YAML-Frontmatter lässt goose den
      # Skill still verwerfen (gemessen 1.55.0 mit terminal-browser), der
      # Index hier kennt ihn trotzdem.
      # Inhalte liegen als eigene MD-Dateien im Repo — Textpflege ohne Nix-Edit:
      #   assets/goose/goose.md          — Kopf + Nutzungshinweise
      #   assets/goose/skills/<name>.md  — ein Abschnitt pro Skill
      # Neuer Skill = neue .md-Datei, wird automatisch (alphabetisch
      # sortiert) in den Index aufgenommen.
      skillsDir = ../../../assets/goose/skills;
      skillFiles =
        let
          names = builtins.attrNames (builtins.readDir skillsDir);
        in
        map (name: skillsDir + "/${name}") (
          builtins.sort builtins.lessThan (builtins.filter (lib.hasSuffix ".md") names)
        );
      globalContext = pkgs.writeText "goose-global-context.md" (
        lib.concatStringsSep "\n" (map builtins.readFile ([ ../../../assets/goose/goose.md ] ++ skillFiles))
      );

      # Custom-Provider-JSONs: __GOOSE_VERSION__-Platzhalter wird mit der
      # Version des goose-Pakets ersetzt (z. B. User-Agent in
      # custom_nous.json) — kein manuelles Bumpen bei goose-Updates.
      customProvider =
        name:
        pkgs.writeText name (
          lib.replaceStrings [ "__GOOSE_VERSION__" ] [ goosePkg.version ] (
            builtins.readFile (../../../assets/goose + "/${name}")
          )
        );
    in
    {

      home.packages = [ goosePkg ];

      home.sessionVariables = {
        GOOSE_PROVIDER = config.gooseAgent.defaultProvider;
        GOOSE_MODEL = config.gooseAgent.defaultModel;
        # Skills-Index in jede Session (siehe globalContext oben).
        GOOSE_MOIM_MESSAGE_FILE = "${globalContext}";
      };

      home.file.".config/goose/custom_providers/custom_zai.json" = {
        source = customProvider "custom_zai.json";
        force = true;
      };

      home.file.".config/goose/custom_providers/custom_opencode.json" = {
        source = customProvider "custom_opencode.json";
        force = true;
      };

      home.file.".config/goose/custom_providers/custom_nous.json" = {
        source = customProvider "custom_nous.json";
        force = true;
      };
    };
}
