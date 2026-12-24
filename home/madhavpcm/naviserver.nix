# Takes the shell and CLI parts of common/core and leaves out kitty, fonts and
# the desktop packages. GNOME and Firefox come from the host config.
{ pkgs, hostSpec, ... }: {
  imports = [
    ./common/core/zsh

    ./common/core/bash.nix
    ./common/core/bat.nix
    ./common/core/direnv.nix
    ./common/core/git.nix
    ./common/core/screen.nix
    ./common/core/zoxide.nix
  ];

  home = {
    username = hostSpec.username;
    homeDirectory = hostSpec.home;
    stateVersion = "26.05";
    sessionPath = [ "$HOME/.local/bin" ];
    sessionVariables = {
      VISUAL = "nvim";
      EDITOR = "nvim";
    };

    packages = builtins.attrValues {
      inherit (pkgs)
        delta # git pager, set in common/core/git.nix
        dust fd fzf jq ncdu neovim ripgrep tree unzip wget yq-go zip;
    };
  };

  programs.home-manager.enable = true;
  systemd.user.startServices = "sd-switch";
}
