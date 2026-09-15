{ pkgs, lib, inputs, config, ... }: {
  fonts = {
    # Enable installation of font packages
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      liberation_ttf
      fira-code
      fira-code-symbols
      mplus-outline-fonts.githubRelease
      # Apple fonts via apple-fonts.nix overlay
      sf-pro
      sf-mono
      sf-compact
      ny
      sf-pro-nerd
      sf-mono-nerd
      ny-nerd
    ];

    # Explicitly tell fontconfig to map generic families to these system fonts
    fontconfig = {
      enable = true;
      defaultFonts = {
        serif = [ "Liberation Serif" "Noto Serif" ];
        sansSerif = [ "Ubuntu" "Noto Sans" ];
        monospace = [ "Fira Code" "JetBrainsMono Nerd Font" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };
  };
}
