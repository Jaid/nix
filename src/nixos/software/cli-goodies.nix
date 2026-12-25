{
  lib,
  pkgs,
  pkgsLatest,
  ...
}: let
  bunVersion = "1.5.0";
  # Temporary until nixpkgs master ships Bun 1.5, becomes a no-op by itself from then on. See https://github.com/NixOS/nixpkgs/pull/605617
  bun =
    if lib.versionAtLeast pkgsLatest.bun.version bunVersion
    then pkgsLatest.bun
    else
      pkgsLatest.bun.overrideAttrs {
        version = bunVersion;
        src = pkgsLatest.fetchurl {
          url = "https://github.com/oven-sh/bun/releases/download/bun-v${bunVersion}/bun-linux-x64-baseline.zip";
          hash = "sha256-leV+7L4V1FcLA1O60Onu4zZWyKTlM67oZ3ga2+LacB0=";
        };
      };
in {
  environment.systemPackages = [
    pkgs.bat
    pkgs.curl
    pkgs.dysk
    pkgs.eza
    pkgs.fd
    pkgs.gdu
    pkgs.gh
    pkgs.inotify-tools
    pkgs.jaq
    pkgs.rclone
    pkgs.sd
    pkgs.tmux
    pkgs.wget
    pkgsLatest.btop
    bun
    pkgsLatest.fastfetch
    pkgsLatest.nodejs_latest
    pkgsLatest.uv
  ];
}
