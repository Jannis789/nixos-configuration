# Öffentliche SSH-Keys (Public-Key-Material — keine Secrets).
# Früher via path:-Input aus ~/.config/nixos-secrets bezogen; das escrow-Repo
# bleibt als offline-Backup bestehen (lannitz-Kopie + Restore-README), wird
# aber nicht mehr vom Build konsumiert.
{
  SSH_KEYS = {
    lannitz.public = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOFLkow1lN0X8m8Wc84hXx22dTEpCpcx00kevF4ieVQF jannis@jannis";
    arbeit.public = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFfq2ljLyzRX+kVATeeqR3KGOpo9ECOhTvkUN58FoZ/A jrustige@wonko";
  };
}
