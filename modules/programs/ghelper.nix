{
  config,
  inputs,
  username,
  ...
}:
{
  imports = [ inputs.ghelper.nixosModules.default ];

  services.ghelper = {
    enable = true;
    user = username;
    gpuBootService = true;
  };

  security.sudo-rs.extraRules = config.security.sudo.extraRules;
}
