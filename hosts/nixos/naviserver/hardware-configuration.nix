# PLACEHOLDER until the machine is partitioned. Compare with the output of
# `nixos-generate-config --root /mnt --show-hardware-config` before installing.
{ config, lib, modulesPath, ... }:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules =
    [ "nvme" "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod" ];

  # ========== System ==========
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos-root";
    fsType = "ext4";
  };

  # NixOS gets its own EFI partition. The two existing ones stay untouched:
  # they are small, and Windows boots from one of them.
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [ "umask=0077" ];
  };

  swapDevices = [{ device = "/dev/disk/by-label/nixos-swap"; }]; # 10 GB

  # ========== Both SSDs: ZFS pool "data" ==========
  # One partition per SSD. Created on disk 0 first, so files can be copied over
  # before the disk 1 partition is freed:
  #   zpool create -o ashift=12 -O compression=lz4 -O atime=off -O xattr=sa \
  #     -O acltype=posixacl -O mountpoint=/data data /dev/disk/by-id/<disk0>-partN
  # Then add disk 1, as ONE of:
  #   mirror (survives losing an SSD):
  #     zpool attach data /dev/disk/by-id/<disk0>-partN /dev/disk/by-id/<disk1>-partN
  #   stripe / raid0 (twice the space, losing either SSD loses everything):
  #     zpool add data /dev/disk/by-id/<disk1>-partN
  fileSystems."/data" = {
    device = "data";
    fsType = "zfs";
    options = [
      "zfsutil" # the mountpoint is set on the pool, not legacy
      "nofail" # still boot, with ssh, if the pool cannot be imported
    ];
  };

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  # CPU vendor not known yet, and each of these only applies to its own vendor
  hardware.cpu.amd.updateMicrocode =
    lib.mkDefault config.hardware.enableRedistributableFirmware;
  hardware.cpu.intel.updateMicrocode =
    lib.mkDefault config.hardware.enableRedistributableFirmware;
}
