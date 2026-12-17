{...}: {
  imports = [
    ./modules/disabled-peripherals.nix
    ./modules/root-storage.nix
  ];
  boot.initrd.availableKernelModules = ["nvme" "xhci_pci" "ahci" "usbhid"];
  boot.kernelModules = ["kvm-amd"];
  boot.kernelParams = ["boot.shell_on_fail" "amd_iommu=on"];
  jaidCustomModules = {
    lan-dns.enable = true;
    performance.unhinged = true;
    performance.cpuVendor = "amd";
    dockerPartition = {
      enable = true;
      target = "/mnt/docker";
    };
  };
  fileSystems."/" = {
    fsType = "ext4";
    device = "/dev/disk/by-label/root";
  };
  fileSystems."/boot" = {
    fsType = "vfat";
    device = "/dev/disk/by-label/boot";
    options = ["fmask=0077" "dmask=0077"];
  };
  fileSystems."/mnt/storage" = {
    fsType = "nfs";
    device = "10.0.0.22:/mnt/storage";
    options = ["defaults" "nofail" "x-mount.mkdir" "x-systemd.automount" "x-systemd.idle-timeout=3600" "rw"];
  };
  swapDevices = [
    {
      device = "/dev/disk/by-label/swap";
    }
  ];
  networking.interfaces.enp104s0.wakeOnLan.enable = true;
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;
  system.stateVersion = "25.11";
}
