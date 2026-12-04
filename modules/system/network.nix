{
  username,
  ...
}:
{
  networking = {
    networkmanager = {
      enable = true;
    };
    extraHosts = ''
      172.16.0.1 atatepeyurtlari.artinwifi
      159.253.47.228 atatepeyurtlari.artinwifi.com
    '';
  };

  users.users.${username}.extraGroups = [ "networkmanager" ];
}
