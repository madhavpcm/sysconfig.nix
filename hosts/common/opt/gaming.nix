{ pkgs, ... }: {
  hardware.xone.enable = true; # xbox controller
  environment.systemPackages = with pkgs; [
    # Choose one of the following:
    wineWow64Packages.stable
    winetricks # Helper script for installing libraries
  ];

  programs = {
    steam = {
      enable = true;
      protontricks = {
        enable = true;
        package = pkgs.protontricks;
      };
      package = pkgs.steam.override {
        extraPkgs = pkgs:
          (builtins.attrValues {
            inherit (pkgs.stdenv.cc.cc) lib;

            inherit (pkgs)
              libpng libpulseaudio libvorbis libkrb5 keyutils gperftools
              libxscrnsaver libxcursor libxi libxinerama;
          });
      };
      extraCompatPackages = [ pkgs.unstable.proton-ge-bin ];
    };
    #gamescope launch args set dynamically in home/<user>/common/optional/gaming
    gamescope = {
      enable = true;
      capSysNice = true;
    };
    # to run steam games in game mode, add the following to the game's properties from within steam
    # gamemoderun %command%
    gamemode = {
      enable = true;
      settings = {
        #see gamemode man page for settings info
        general = {
          softrealtime = "on";
          inhibit_screensaver = 1;
        };
        gpu = {
          apply_gpu_optimisations = "accept-responsibility";
          gpu_device =
            1; # The DRM device number on the system (usually 0), ie. the number in /sys/class/drm/card0/
          amd_performance_level = "high";
        };
        custom = {
          start = "${pkgs.libnotify}/bin/notify-send 'GameMode started'";
          end = "${pkgs.libnotify}/bin/notify-send 'GameMode ended'";
        };
      };
    };
  };
}
