{
  inputs,
  pkgs,
  ...
}:
let
  catppuccin-gtk-mocha = pkgs.catppuccin-gtk.override {
    accents = [ "mauve" ];
    size = "standard";
    variant = "mocha";
  };

  openbox-catppuccin-mocha = pkgs.writeTextDir "share/themes/Catppuccin-Mocha-Mauve/openbox-3/themerc" ''
    # Catppuccin Mocha Mauve theme for Openbox
    border.width: 1
    padding.width: 6
    padding.height: 4
    window.handle.width: 0
    window.client.padding.width: 0
    window.client.padding.height: 0
    menu.overlap.x: -2
    menu.overlap.y: 0

    # Active window
    window.active.border.color: #cba6f7
    window.active.title.bg: flat solid
    window.active.title.bg.color: #181825
    window.active.title.separator.color: #313244
    window.active.label.bg: parentrelative
    window.active.label.text.color: #cdd6f4
    window.active.label.text.font: shadow=n

    window.active.button.unpressed.bg: parentrelative
    window.active.button.unpressed.image.color: #a6adc8
    window.active.button.pressed.bg: flat solid
    window.active.button.pressed.bg.color: #45475a
    window.active.button.pressed.image.color: #cdd6f4
    window.active.button.disabled.bg: parentrelative
    window.active.button.disabled.image.color: #45475a
    window.active.button.hover.bg: flat solid
    window.active.button.hover.bg.color: #313244
    window.active.button.hover.image.color: #cba6f7
    window.active.button.toggled.unpressed.bg: parentrelative
    window.active.button.toggled.unpressed.image.color: #cba6f7
    window.active.button.toggled.pressed.bg: flat solid
    window.active.button.toggled.pressed.bg.color: #45475a
    window.active.button.toggled.pressed.image.color: #cdd6f4
    window.active.button.toggled.hover.bg: flat solid
    window.active.button.toggled.hover.bg.color: #313244
    window.active.button.toggled.hover.image.color: #cba6f7
    window.active.button.close.hover.bg: flat solid
    window.active.button.close.hover.bg.color: #f38ba8
    window.active.button.close.hover.image.color: #11111b

    # Inactive window
    window.inactive.border.color: #313244
    window.inactive.title.bg: flat solid
    window.inactive.title.bg.color: #1e1e2e
    window.inactive.title.separator.color: #313244
    window.inactive.label.bg: parentrelative
    window.inactive.label.text.color: #6c7086
    window.inactive.label.text.font: shadow=n

    window.inactive.button.unpressed.bg: parentrelative
    window.inactive.button.unpressed.image.color: #585b70
    window.inactive.button.pressed.bg: flat solid
    window.inactive.button.pressed.bg.color: #313244
    window.inactive.button.pressed.image.color: #a6adc8
    window.inactive.button.disabled.bg: parentrelative
    window.inactive.button.disabled.image.color: #313244
    window.inactive.button.hover.bg: flat solid
    window.inactive.button.hover.bg.color: #313244
    window.inactive.button.hover.image.color: #cdd6f4
    window.inactive.button.toggled.unpressed.bg: parentrelative
    window.inactive.button.toggled.unpressed.image.color: #a6adc8
    window.inactive.button.toggled.pressed.bg: flat solid
    window.inactive.button.toggled.pressed.bg.color: #313244
    window.inactive.button.toggled.pressed.image.color: #cdd6f4
    window.inactive.button.toggled.hover.bg: flat solid
    window.inactive.button.toggled.hover.bg.color: #313244
    window.inactive.button.toggled.hover.image.color: #cdd6f4

    # Menus
    menu.border.width: 1
    menu.border.color: #45475a
    menu.separator.color: #313244
    menu.separator.padding.width: 4
    menu.separator.padding.height: 2
    menu.title.bg: flat solid
    menu.title.bg.color: #181825
    menu.title.text.color: #cba6f7
    menu.title.text.justify: left
    menu.items.bg: flat solid
    menu.items.bg.color: #1e1e2e
    menu.items.text.color: #cdd6f4
    menu.items.disabled.text.color: #585b70
    menu.items.active.bg: flat solid
    menu.items.active.bg.color: #cba6f7
    menu.items.active.text.color: #11111b
    menu.items.active.disabled.text.color: #45475a

    # OSD
    osd.border.width: 1
    osd.border.color: #cba6f7
    osd.bg: flat solid
    osd.bg.color: #1e1e2e
    osd.label.bg: flat solid
    osd.label.bg.color: #1e1e2e
    osd.label.text.color: #cdd6f4
    osd.hilight.bg: flat solid
    osd.hilight.bg.color: #cba6f7
    osd.unhilight.bg: flat solid
    osd.unhilight.bg.color: #313244
  '';

  openbox-rc = pkgs.runCommand "openbox-rc.xml" { } ''
    substitute ${pkgs.openbox}/etc/xdg/openbox/rc.xml $out \
      --replace-fail "<name>Clearlooks</name>" "<name>Catppuccin-Mocha-Mauve</name>"
  '';
in
{
  imports = [ inputs.nix-repository.nixosModules.default ];

  users.mutableUsers = true;

  programs.rerdp = {
    enable = true;
    patchedTigervnc = true;
    desktop = "lxqt";
    enableAccountsService = true;
    enableFlatpak = true;
  };

  environment.systemPackages = [
    catppuccin-gtk-mocha
    openbox-catppuccin-mocha
  ];

  environment.lxqt.excludePackages = [ pkgs.xscreensaver ];

  environment.etc = {
    "xdg/lxqt/windowmanagers.conf".source = "${pkgs.lxqt.lxqt-session}/share/lxqt/windowmanagers.conf";
    "xdg/openbox/rc.xml".source = openbox-rc;
    "xdg/autostart/lxqt-xscreensaver-autostart.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';
    "xdg/autostart/lxqt-powermanagement.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';
    "xdg/lxqt/lxqt.conf".text = ''
      [General]
      theme=system
      icon_theme=breeze-dark
      single_click_activate=false
      tool_button_style=ToolButtonTextBesideIcon
      palette_override=true

      [Palette]
      base_color=#181825
      highlight_color=#cba6f7
      highlighted_text_color=#11111b
      link_color=#89b4fa
      link_visited_color=#f5c2e7
      text_color=#cdd6f4
      window_color=#1e1e2e
      window_text_color=#cdd6f4
      tooltip_base_color=#313244
      tooltip_text_color=#cdd6f4

      [Qt]
      font="Sans,11,-1,5,50,0,0,0,0,0"
      doubleClickInterval=400
      style=Fusion
      wheelScrollLines=3
    '';
    "xdg/lxqt/session.conf".text = ''
      [General]
      leave_confirmation=true
      window_manager=openbox

      [Environment]
      GTK_CSD=0
      GTK_OVERLAY_SCROLLING=0
      GTK_THEME=catppuccin-mocha-mauve-standard

      [Mouse]
      cursor_size=24
      cursor_theme=catppuccin-mocha-mauve-cursors
      acc_factor=20
      acc_threshold=10
      left_handed=false

      [Keyboard]
      delay=500
      interval=30
      beep=false

      [Font]
      antialias=true
      hinting=true
      dpi=96
    '';
  };
}
