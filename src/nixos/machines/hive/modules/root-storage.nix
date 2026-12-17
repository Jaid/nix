{
  config,
  lib,
  pkgs,
  ...
}: let
  root = config.fileSystems."/";
  victoria = config.environment.sessionVariables;
  reservePercent = 1;
  warningGB = 20;
in {
  systemd.services.hive-root-reserve = {
    description = "Reserve ${toString reservePercent}% of Hive’s ext4 root filesystem";
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target"];
    path = [pkgs.util-linux pkgs.e2fsprogs pkgs.gawk];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail
      export LC_ALL=C
      device=$(findmnt --noheadings --raw --mountpoint / --types ext4 --output SOURCE)
      if [[ ! -b "$device" || ! "$device" -ef ${lib.escapeShellArg root.device} ]]; then
        echo "Refusing to tune $device: it isn’t the configured root device." >&2
        exit 1
      fi

      # Avoid rewriting the superblock on every boot.
      counts=$(tune2fs -l "$device" | awk '
        /^Block count:/ { blocks = $NF }
        /^Reserved block count:/ { reserved = $NF }
        END {
          if (!blocks || reserved == "") exit 1
          print blocks, reserved
        }')
      read -r blocks reserved <<< "$counts"
      if (( reserved != blocks * ${toString reservePercent} / 100 )); then
        tune2fs -m ${toString reservePercent} "$device"
      fi
    '';
  };

  systemd.timers.hive-root-space = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "1min";
      AccuracySec = "5s";
    };
  };
  systemd.services.hive-root-space = {
    description = "Report available root space and warn below ${toString warningGB} GB";
    wants = ["network-online.target"];
    after = ["hive-root-reserve.service" "network-online.target"];
    path = [pkgs.coreutils pkgs.util-linux pkgs.curl];
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "hive-root-space";
      RuntimeDirectoryPreserve = "yes";
    };
    script = ''
      set -euo pipefail
      # Use blocks available to unprivileged processes, excluding the ext4 reserve.
      stats=$(stat -f -c '%a %S' /)
      read -r blocks size <<< "$stats"
      available=$((blocks * size))
      marker="$RUNTIME_DIRECTORY/low"
      if (( available < ${toString warningGB} * 1000000000 )); then
        if [[ ! -e $marker ]]; then
          message="Hive: less than ${toString warningGB} GB available on / ($available bytes)."
          echo "<4>$message"
          wall --nobanner --timeout 5 "$message" || echo "<4>Couldn’t notify logged-in users."
          touch "$marker"
        fi
      elif [[ -e $marker ]]; then
        echo "Hive: at least ${toString warningGB} GB available on / again."
        rm "$marker"
      fi

      curl --fail --silent --show-error --max-time 10 \
        --data-binary 'node_filesystem_avail_bytes{instance="hive",job="hive-root-space",mountpoint="/",fstype="ext4"} '"$available" \
        ${lib.escapeShellArg "${victoria.VICTORIA_METRICS_INGESTION_ENDPOINT}/prometheus"}
    '';
  };
}
