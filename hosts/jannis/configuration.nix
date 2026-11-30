{ inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos
    ../../modules/options/nixos.nix
  ];

  networking.hostName = "jannis";

  # Hub-Dashboard: statische Seite aus github:Jannis789/web-control-monitor,
  # gepinnt in flake.lock. nginx liefert sie unter "/" aus.
  services.hub.dashboardRoot = inputs.hub;

  system.stateVersion = "26.11";
}
