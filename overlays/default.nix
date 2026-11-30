# Overlay-Aggregator. flake.nix importiert dieses Verzeichnis und erhaelt
# dieselben Attributnamen wie die frueher einzelne overlays.nix.
# Groups sind thematisch geschnitten: ein Adapter pro Datei, kein Querzugriff.
{ ... }@args:
let
  groups = [
    (import ./vscode-insiders.nix args)
    (import ./remote-desktop.nix args)
    (import ./desktop.nix args)
    (import ./packages.nix args)
  ];
in
builtins.foldl' (acc: group: acc // group) { } groups
