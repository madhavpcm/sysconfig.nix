# Dell G5 5505 (Ryzen 5 4600H, 16 GiB RAM), two 512 GB NVMe SSDs
{ config, lib, modulesPath, ... }:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules =
    [ "nvme" "xhci_pci" "usbhid" "usb_storage" "sd_mod" ];
  boot.kernelModules = [ "kvm-amd" ];

  # ========== GPUs: Renoir iGPU (08:00.0) + RX 5600M dGPU (03:00.0) ==========
  # No amdgpu flags needed. Checked on 6.18, BIOS 1.20.0:
  # - The built-in screen is on the iGPU, the HDMI port is on the dGPU.
  # - Runtime power management is on (BOCO, cuts the card's power completely),
  #   but the driver keeps the dGPU awake while any display is connected to it.
  #   HDMI is always plugged in here, so it stays on, at about 9 W idle.
  # - PCIe ASPM L1 works, so there is no need for pcie_aspm=off.
  # - SmartShift is a hidden BIOS setting, not a kernel flag. It is probably off:
  #   the known BIOS mod turns it off and S3 on together, and S3 is on here.
  # - "Fence fallback timer expired on ring sdma0" showed up twice at boot. Watch
  #   for it if the GPU misbehaves (drm/amd issue 1599).
  # If that changes, add to boot.kernelParams:
  #   "amdgpu.runpm=0"   GPU crashes or freezes on wake. dGPU never sleeps.
  #   "amdgpu.runpm=-2"  let the dGPU sleep with an unused display connected. May
  #                      cause extra display wakeups.
  # https://wiki.archlinux.org/title/Dell_G5_SE_5505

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
  # One 225 GiB partition per SSD. Created once, by hand:
  #   zpool create -o ashift=12 -O compression=lz4 -O atime=off -O xattr=sa \
  #     -O acltype=posixacl -O mountpoint=/data data [mirror] \
  #     /dev/disk/by-id/<disk0>-partN /dev/disk/by-id/<disk1>-part4
  # With "mirror" it survives losing an SSD. Without it (raid0) there is twice
  # the space, but losing either SSD loses everything.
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
  hardware.cpu.amd.updateMicrocode =
    lib.mkDefault config.hardware.enableRedistributableFirmware;
}
