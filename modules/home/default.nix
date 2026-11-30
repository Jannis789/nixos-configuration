# Aggregator fuer alle Home-Manager-Module. Einstieg fuer hosts/<host>/home.nix.
{
  imports = [
    ./cli
    ./gui
    ./common
    ./web
  ];
}
