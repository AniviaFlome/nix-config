{
  username,
  ...
}:
{
  virtualisation = {
    spiceUSBRedirection.enable = true;
    libvirtd = {
      enable = true;
      qemu = {
        swtpm = {
          enable = true;
        };
      };
    };
  };

  users.users.${username}.extraGroups = [ "libvirtd" ];

  programs.virt-manager.enable = true;
}
