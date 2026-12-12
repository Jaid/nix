{
  config,
  pkgs,
  ...
}: {
  imports = [
    ../../../modules/fish.nix
    ../../../software/docker.nix
    ../../../software/vscode-server.nix
  ];
  environment.variables.NODE_EXTRA_CA_CERTS = "/etc/ssl/certs/ca-certificates.crt";
  # Transient services started by systemd-run skip shell initialization.
  systemd.settings.Manager.DefaultEnvironment = "NODE_EXTRA_CA_CERTS=${config.environment.variables.NODE_EXTRA_CA_CERTS}";
  environment.systemPackages = [
    pkgs.nixd
    pkgs.alejandra
  ];
  programs.nix-ld.enable = true;
  environment.etc."ssh/sshd_conf.d/allow_stream_local_forwarding.conf".text = "AllowStreamLocalForwarding yes";
  networking.firewall.enable = false;
}
