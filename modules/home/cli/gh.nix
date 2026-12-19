# GitHub CLI. Auth läuft über `gh auth login --with-token` (Token aus
# /run/agenix/nixos-secrets-token), daher kein Secret im Nix-Store.
{ pkgs, ... }:
{
  home.packages = [ pkgs.gh ];
}
