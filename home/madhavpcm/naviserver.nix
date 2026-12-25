# Takes the shell and CLI parts of common/core and leaves out fonts and the
# desktop packages. GNOME and Firefox come from the host config.
{ pkgs, hostSpec, ... }:
let
  # AI vocal remover (Demucs). It is not in nixpkgs, so uv downloads it on first
  # use, with versions that work together.
  removeVocals = pkgs.writeShellApplication {
    name = "remove-vocals";
    runtimeInputs = with pkgs; [ uv ffmpeg libnotify ];
    text = ''
      if [ $# -eq 0 ]; then
        echo "usage: remove-vocals song.mp3 [more songs...]" >&2
        exit 1
      fi
      out="$HOME/Music/Karaoke"
      mkdir -p "$out"
      notify-send "Remove vocals" "Working, this can take a few minutes" || true
      if uvx --python 3.11 --index https://download.pytorch.org/whl/cpu \
        --with "torch==2.5.1" --with "torchaudio==2.5.1" \
        --with "numpy<2" --with soundfile \
        demucs --two-stems=vocals --mp3 --filename "{track} ({stem}).{ext}" \
        -o "$out" "$@"; then
        notify-send "Remove vocals" "Done. Saved in Music/Karaoke" || true
      else
        notify-send "Remove vocals" "Something went wrong" || true
        exit 1
      fi
    '';
  };
in {
  imports = [
    ./common/core/kitty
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

      # Everyday apps. Firefox comes from the host config.
      inherit (pkgs)
        audacity # audio editor
        bitwarden-desktop
        easyeffects # audio effects, with AI noise removal
        libreoffice
        naps2 # scan and print
        spotify
        ultrastardx # karaoke game
        vlc;
      inherit removeVocals;
    };

    # Files: right-click a song > Scripts > Remove vocals
    file.".local/share/nautilus/scripts/Remove vocals".source =
      "${removeVocals}/bin/remove-vocals";
  };

  programs.home-manager.enable = true;
  systemd.user.startServices = "sd-switch";
}
