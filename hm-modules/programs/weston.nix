{
  lib,
  pkgs,
  file,
  terminal,
  wallpaper,
  ...
}:
{
  home.packages = with pkgs; [
    weston
  ];

  xdg.configFile."weston.ini" = {
    text = ''
      [keyboard]
      numlock-on=true
      keymap_layout=trq

      [core]
      xwayland=true

      [shell]
      panel-position=top
      panel-color=0x001e1e2e
      clock-format=minutes-24h

      background-image=${wallpaper}
      background-type=scale-crop

      startup-animation=none

      cursor-size=24

      [launcher]
      icon=${pkgs.weston}/share/weston/home.png
      path=${lib.getExe' pkgs.tofi "tofi-drun"}
      displayname=Launcher

      [launcher]
      icon=${pkgs.adwaita-icon-theme}/share/icons/Adwaita/16x16/places/folder.png
      path=${lib.getExe pkgs.kdePackages.${file}}
      displayname=File Manager

      [launcher]
      icon=${pkgs.${terminal}}/share/icons/hicolor/256x256/apps/${terminal}.png
      path=${lib.getExe pkgs.${terminal}}
      displayname=Terminal
    '';
  };
}
