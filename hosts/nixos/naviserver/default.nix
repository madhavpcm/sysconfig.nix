# #####################################################
#
# naviserver - home server
# NixOS - single node k3s + podman, with GNOME for basic use
#
######################################################

{ inputs, config, lib, pkgs, ... }:

{
  imports = lib.flatten [
    ./hardware-configuration.nix
    inputs.hardware.nixosModules.common-pc-ssd
    (map lib.custom.relativeToRoot [
      # ========== Required Configs ==========
      "hosts/common/core"
      # ========== Optional Configs ==========
      "hosts/common/opt/audio.nix" # pipewire
      "hosts/common/opt/firefox.nix" # browser, for every user
      "hosts/common/opt/gnome.nix" # desktop
      "hosts/common/opt/k8s.nix" # podman + k3s server
      "hosts/common/opt/net-tools.nix" # network debugging tools
    ])
  ];

  hostSpec = {
    hostName = "naviserver";
    isServer = true;
  };

  # Own secrets file, so this machine cannot decrypt anyone else's secrets
  hostSecrets = {
    file = "${config.hostSpec.hostName}.yaml";
    installUserKey = false;
  };

  boot.loader = {
    efi.canTouchEfiVariables = true;
    efi.efiSysMountPoint = "/boot";
    systemd-boot = {
      enable = true;
      configurationLimit = 7;
    };
  };

  # Windows drives, through ntfs-3g
  boot.supportedFilesystems = [ "ntfs" ];

  # ========== ZFS (/data) ==========
  boot.zfs.forceImportRoot = false; # root is not on ZFS
  services.zfs = {
    autoScrub.enable = true;
    trim.enable = true;
  };

  # ========== Networking ==========
  networking = {
    # Required by ZFS to tell which machine owns the pool. Do not change.
    hostId = "86961ec7";
    firewall = {
      enable = true;
      allowedTCPPorts = [
        80 # traefik (bundled with k3s)
        443
        6443 # kubernetes API
      ];
      # Pod and service traffic
      trustedInterfaces = [ "cni0" "flannel.1" ];
    };
    # GNOME turns on NetworkManager. Keep it off the interfaces k3s creates.
    networkmanager.unmanaged = [
      "interface-name:cni*"
      "interface-name:flannel*"
      "interface-name:veth*"
    ];
  };

  # ========== Tailscale ==========
  # Join once with `sudo tailscale up`. The login is kept in /var/lib/tailscale
  # and reconnects on boot. Disable key expiry for this machine in the Tailscale
  # admin console, or it drops off the network when the key expires.
  services.tailscale = {
    enable = true;
    openFirewall = true; # direct connections instead of relays
  };

  # ========== SSH ==========
  services.openssh = {
    enable = true; # also opens port 22
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      # Key only. Used for remote deploys, and as a way in if sops fails to
      # provide the user password.
      PermitRootLogin = "prohibit-password";
    };
  };

  users.users.madhavpcm.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC6Un4eXe85341EBHP9mqgLacaeEZ9SF0ElelNT0NSWU"
  ];

  # Root has its own key. mkForce because hosts/common/users/god would otherwise
  # give root the user's keys.
  users.users.root.openssh.authorizedKeys.keys = lib.mkForce [
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQCtAbJH7LJcTJeT6OSeBOAdkovqPkDEnDRmUVbaXkyRvT4lSNLhjXxTlG4osq1nEwbnx6KTPubWsXTZaSUmmMfJOIBWu9VefxqSpdrK9b1ClDZaPQQYWT5eFwAYbggLdTcRUtEaeqTnlEz/3vbclpB9GLi7u/KX0Zb7pTfproDvO2LMKYPwQWlmzg40kHTSByKs2AI5z+GvMmrYWsN8QK1hGuSNC+EsHTVKoVuZOqiQPitt9wmAPbPkenoaq9DlnmV3/jrfVkoWibHc+nnZDJbpAGjGhS5KqaSvssvr8fXbq5VB6iwd5PIFpm46beA/3jPX454lK5sO5RUAjfou0alVYqjQnZOiUZco34JWLd65JwVHWY9n9b12k47M3w8s1VfYlbJvEymmXYU1VoJ0kdgcF+wStYsXmeWYX0gxSwqYWKTp70dS8rFdMOirqRHIYej7+qkmgIfDnniihCHXOmnkL8Xu2PuDvzFEVOGpsX6jz2oaeajaDtrRFgnY/adww0JUY7InZTZf0/BU7M4QTQpRuJfYfISDtfVTD48oVM4G6UkTru2P9kMXAGunKXqQUD9n51RSVewAPo0pFgM+YLr5IUFKrszwp3pvKXM2Io20g1lINJOvT6KiPe8T8yh1aPBDTn3N/b0n/NrpH8mO9OPY0WEcj1VAg9BNnoZpy7Z9Ew=="
  ];

  # ========== Containers ==========
  # k8s.nix puts podman's storage in the user's home through fuse-overlayfs.
  # Use the default system location and native overlayfs here instead.
  # Rootless podman still stores its images in ~/.local/share/containers.
  virtualisation.containers.storage.settings = lib.mkForce {
    storage = {
      driver = "overlay";
      graphroot = "/var/lib/containers/storage";
      runroot = "/run/containers/storage";
    };
  };

  # ========== Desktop ==========
  # Runs 24/7. GNOME suspends when idle, so block suspend and hibernate.
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };
  services.displayManager.gdm.autoSuspend = false;
  # It is a laptop: keep running with the lid closed
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };
  # Power outage: the battery carries it, then shut down cleanly when it is
  # nearly empty. The default is to sleep, which is blocked above.
  # Starting again when power returns is a BIOS setting (Wake on AC).
  services.upower.criticalPowerAction = "PowerOff";

  # Someone only has to press the power button: everything must come up without
  # a login or keyboard.
  # If a disk fails to mount, carry on so ssh still works, instead of waiting at
  # a rescue prompt.
  systemd.enableEmergencyMode = false;
  # Start k3s after /data has been tried, so pods do not write to the empty
  # folder underneath. k3s still starts if the pool is missing.
  systemd.services.k3s = {
    wants = [ "data.mount" ];
    after = [ "data.mount" ];
  };
  programs.dconf.profiles.user.databases = [{
    settings."org/gnome/settings-daemon/plugins/power" = {
      sleep-inactive-ac-type = "nothing";
      sleep-inactive-battery-type = "nothing";
    };
  }];

  # Printers and scanners. Most network and recent USB ones need no driver.
  services.printing.enable = true;
  services.avahi = {
    enable = true; # finds them on the network
    nssmdns4 = true;
    openFirewall = true;
  };
  hardware.sane = {
    enable = true;
    extraBackends = [ pkgs.sane-airscan ];
  };

  # For apps that are not in nixpkgs, such as Zen:
  #   flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  #   flatpak install flathub app.zen_browser.zen
  services.flatpak.enable = true;

  xdg.mime.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
  };

  # Smaller set than hosts/common/core/fonts.nix, without the Apple fonts
  fonts.packages = lib.mkForce (with pkgs; [
    adwaita-fonts # GNOME interface
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    meslo-lgs-nf # powerlevel10k prompt symbols
    nerd-fonts.jetbrains-mono # kitty
  ]);

  services.kanata.enable = lib.mkForce false; # keyboard remapping
  documentation.nixos.enable = false;

  environment.systemPackages = with pkgs; [
    htop
    nvme-cli
    smartmontools

    # Kubernetes, on top of kubectl, kubectx and kubens from k8s.nix
    kubecolor # kubectl with colors
    kubectl-neat # hides clutter in -o yaml
    kubectl-tree # shows what owns what
    kubernetes-helm
    kustomize
    stern # logs from many pods at once

    # Hardware
    lm_sensors # sensors
    lshw
    pciutils # lspci
    usbutils # lsusb

    # Network, on top of net-tools.nix
    ethtool # link speed and driver
    iperf3 # bandwidth test
    iw # wifi
    lsof
    tshark # packet capture with decoding

    # AMD GPUs
    amdgpu_top # usage, clocks, power and sensors per GPU
    libva-utils # vainfo, video decoding
    mesa-demos # glxinfo
    nvtopPackages.amd # nvtop, usage per process
    radeontop
    vulkan-tools # vulkaninfo
  ];

  # Watch the health of both SSDs
  services.smartd.enable = true;

  system.stateVersion = "26.05"; # Do not change after install
}
