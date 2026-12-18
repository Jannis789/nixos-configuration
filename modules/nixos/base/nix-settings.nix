{ ... }:
{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # llm-agents.nix (goose-cli) baut aus Rust-Quellen, CI pusht aber täglich
    # Prebuilds nach cache.numtide.com — ohne diesen Cache kompiliert ein
    # goose-Update auf dem Host komplett neu (inkl. cargo test).
    substituters = [
      "https://cache.nixos.org"
      "https://cache.numtide.com"
    ];
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };
}
