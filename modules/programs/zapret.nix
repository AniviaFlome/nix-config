let
  includeHosts = [
    "roblox.com"
    "rbxcdn.com"
    "rbxinfra.com"
  ];
in
{
  services.zapret2 = {
    enable = true;
    profiles = {
      https = {
        priority = 100;
        hosts = {
          include = includeHosts;
          autodetect = {
            enable = true;
            file = "/var/lib/zapret2/hosts.txt";
          };
        };
        parameters = [
          "--filter-tcp=443"
          "--payload=tls_client_hello"
          "--lua-desync=fake:blob=fake_default_tls:tcp_md5:tls_mod=rnd,dupsid:repeats=1"
          "--lua-desync=fakeddisorder:pos=1,midsld:tcp_md5"
        ];
      };
      http = {
        priority = 200;
        hosts = {
          include = includeHosts;
          autodetect = {
            enable = true;
            file = "/var/lib/zapret2/hosts.txt";
          };
        };
        parameters = [
          "--filter-tcp=80"
          "--payload=http_req"
          "--lua-desync=http_methodeol"
        ];
      };
      quic = {
        priority = 300;
        hosts = {
          include = includeHosts;
          autodetect = {
            enable = true;
            file = "/var/lib/zapret2/hosts.txt";
          };
        };
        parameters = [
          "--filter-udp=443"
          "--payload=quic_initial"
          "--lua-desync=fake:blob=fake_default_quic:repeats=6"
        ];
      };
    };
    firewall = {
      tcpPorts = [
        80
        443
      ];
      udpPorts = [
        443
      ];
    };
  };
}
