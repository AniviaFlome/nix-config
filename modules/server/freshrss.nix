{ config, lib, ... }:
{
  services.freshrss = {
    enable = true;
    baseUrl = "https://rss.example.com";
    defaultUser = "admin";
    # Password should be set via sops-nix or manually after first setup
    database.type = "sqlite";
  };

  # Bind FreshRSS nginx virtualHost to 127.0.0.1:8080 for Traefik reverse proxy
  # so it does not collide with Traefik's :80 entrypoint
  services.nginx.virtualHosts = lib.mkIf config.services.freshrss.enable {
    ${config.services.freshrss.virtualHost}.listen = [
      {
        addr = "127.0.0.1";
        port = 8080;
      }
    ];
  };
}
