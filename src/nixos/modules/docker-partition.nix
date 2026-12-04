{lib, ...} @ input: let
  cfg = input.config.jaidCustomModules.dockerPartition;
in {
  options.jaidCustomModules.dockerPartition = {
    enable = lib.mkEnableOption "a dedicated Btrfs partition as Docker’s data root";
    target = lib.mkOption {
      type = lib.types.pathWith {
        inStore = false;
        absolute = true;
      };
      description = "Mount point of the partition, also used as Docker’s data root";
    };
    device = lib.mkOption {
      type = lib.types.str;
      default = "/dev/disk/by-label/docker";
      description = "Block device of the Btrfs partition";
    };
  };
  config = lib.mkIf cfg.enable {
    fileSystems.${cfg.target} = {
      fsType = "btrfs";
      inherit (cfg) device;
      options = ["defaults" "nofail" "x-mount.mkdir" "ssd" "noatime" "space_cache=v2" "discard=async" "compress=zstd:1"];
    };
    # Docker’s embedded containerd keeps its image store under the data root, so images, snapshots, build cache and volumes all move along.
    virtualisation.docker.daemon.settings.data-root = cfg.target;
    # Because of `nofail` and `x-mount.mkdir`, a missing partition leaves an empty mount point on the root filesystem. Refuse to start Docker instead of letting it fill that up.
    systemd.services.docker.unitConfig.RequiresMountsFor = [cfg.target];
  };
}
