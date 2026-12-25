{
  lib,
  pkgs,
  ...
} @ input: let
  cfg = input.config.jaidCustomModules.nas.prochotMetric;
  machine = input.config.networking.hostName;
  metric = builtins.toJSON {
    __name__ = "nas_cpu_prochot_active";
    inherit machine;
    job = "nas-prochot";
    instance = "nas-prochot-metric";
    "host.name" = machine;
    "service.name" = "nas-prochot-metric";
    "service.namespace" = "nas";
  };
  prochotMetric = pkgs.writeShellApplication {
    name = "nas-prochot-metric";
    runtimeInputs = [pkgs.coreutils pkgs.curl pkgs.msr-tools];
    text = ''
      readonly metric=${lib.escapeShellArg metric}
      readonly endpoint=${lib.escapeShellArg cfg.endpoint}

      last_active=""
      is_delivering=1
      while true; do
        # Bit 2 of IA32_PACKAGE_THERM_STATUS is only set while something outside
        # of the CPU asserts PROCHOT, not when the CPU itself gets too hot.
        active="$(rdmsr --processor 0 --unsigned --bitfield 2:2 0x1b1)"
        timestamp="$(date +%s%3N)"

        if [ "$active" != "$last_active" ]; then
          if [ "$active" -eq 1 ]; then
            echo "<4>PROCHOT is active, the CPU gets throttled externally."
          else
            echo "PROCHOT is inactive."
          fi
          last_active="$active"
        fi

        if error="$(printf '{"metric":%s,"values":[%s],"timestamps":[%s]}\n' "$metric" "$active" "$timestamp" | curl --silent --show-error --fail --max-time 5 --data-binary @- "$endpoint" 2>&1)"; then
          if [ "$is_delivering" -eq 0 ]; then
            echo "Metric delivery recovered."
          fi
          is_delivering=1
        else
          if [ "$is_delivering" -eq 1 ]; then
            echo "<4>Metric delivery failed, dropping samples until it recovers: $error"
          fi
          is_delivering=0
        fi

        sleep ${toString cfg.intervalSeconds}
      done
    '';
  };
in {
  options.jaidCustomModules.nas.prochotMetric = {
    enable = lib.mkEnableOption "a VictoriaMetrics metric for external CPU throttling through PROCHOT";
    endpoint = lib.mkOption {
      type = lib.types.str;
      default = input.config.environment.sessionVariables.VICTORIA_METRICS_INGESTION_ENDPOINT;
      description = "VictoriaMetrics JSON import URL";
    };
    intervalSeconds = lib.mkOption {
      type = lib.types.ints.positive;
      default = 10;
      description = "How many seconds to wait between two samples";
    };
  };
  config = lib.mkIf cfg.enable {
    boot.kernelModules = ["msr"];
    systemd.services.nas-prochot-metric = {
      description = "Push the CPU’s PROCHOT state to VictoriaMetrics";
      wantedBy = ["multi-user.target"];
      wants = ["systemd-modules-load.service"];
      after = ["systemd-modules-load.service"];
      serviceConfig = {
        ExecStart = lib.getExe prochotMetric;
        Restart = "always";
        RestartSec = 10;
        # Reading MSRs needs root and CAP_SYS_RAWIO, so limit the rest to reading the MSRs of a single core.
        CapabilityBoundingSet = ["CAP_SYS_RAWIO"];
        DevicePolicy = "closed";
        DeviceAllow = ["/dev/cpu/0/msr r"];
        NoNewPrivileges = true;
        ProtectHome = true;
        ProtectSystem = "strict";
      };
    };
  };
}
