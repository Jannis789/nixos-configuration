# Aggregator fuer alle System-Module. Import-Namen bleiben stabil, auch wenn
# eine Datei intern den Unterordner wechselt.
{
  imports = [
    ./base
    ./services
    ./desktop
    ./web
  ];
}
