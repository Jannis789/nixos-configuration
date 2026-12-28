{
  secrets,
  pkgs,
  betterfox,
  ...
}:
{
  home.username = "jannis";
  home.homeDirectory = "/home/jannis";
  home.stateVersion = "26.11";

  imports = [
    ../../modules/options/home.nix
    ../../modules/home
  ];

  programs.bash.enable = true;

  programs.firefox = {
    enable = true;
    profiles."default" = {
      extraConfig = builtins.readFile "${betterfox}/user.js" + ''

        /* Stylix-/Theme-Prefs nachziehen (Firefox-GNOME-Theme + base16) */
        user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
        user_pref("svg.context-properties.content.enabled", true);
      '';
    };
    configPath = ".mozilla/firefox";
  };

  programs.bash.initExtra = ''
    unset __HM_SESS_VARS_SOURCED
    . "$HOME/.local/state/home-manager/gcroots/current-home/home-path/etc/profile.d/hm-session-vars.sh"
    if [ -r /run/agenix/api-keys-env ]; then . /run/agenix/api-keys-env; fi
    fastfetch
  '';

  programs.vscode-insiders = {
    enable = true;
    serveWeb = {
      enable = true;
      defaultFolder = "/home/jannis/workspace";
    };
  };

  programs.terminal-browser.enable = true;

  epiphany.policies.extensionSettings = {
    "uBlock0@raymondhill.net" = {
      installation_mode = "force_installed";
      install_url = "file://${pkgs.local.ublock-origin-xpi}";
    };
    "kdbx-keychain@nix-dev.link" = {
      installation_mode = "force_installed";
      install_url = "file://${pkgs.local.kdbx-keychain-xpi}";
    };
  };

  programs.git = {
    enable = true;
    settings.user = {
      name = "jannis";
      email = "jannis@nix-dev.link";
    };
  };

  home.file.".ssh/authorized_keys".text = secrets.SSH_KEYS.lannitz.public + "\n";

  home.packages = with pkgs; [
    # ghostty: jetzt via programs.ghostty (modules/home/gui/ghostty.nix)
    fastfetch
    ffmpeg
    wl-clipboard
    btop
    # Agenten/Tools im Web-IDE und in der Shell erwarten ein `python3` auf dem
    # PATH. Nix statt uv-Installer (astral.sh legt unverwaltete Binaries in
    # ~/.local/bin ab, das ist nicht im PATH der systemd-User-Services).
    python3
    uv
  ];

  # API-Keys kommen aus dem age-Secret "api-keys-env" und werden in
  # programs.bash.initExtra aus /run/agenix/api-keys-env gesourced.
}
