{
  lib,
  pkgs,
  ...
}:
let
  llama-server = "${lib.getExe' pkgs.llama-cpp-cuda "llama-server"} --port \${PORT}";
in
{
  services.llama-swap = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 8080;
    openFirewall = false;
    settings = {
      healthCheckTimeout = 180;
      models = {
        "translategemma:4b" = {
          cmd = "${llama-server} -hf mradermacher/translategemma-4b-it-GGUF:Q4_K_M";
          ttl = 300;
        };
      };
    };
  };

  environment.systemPackages = [ pkgs.llama-cpp-cuda ];
}
