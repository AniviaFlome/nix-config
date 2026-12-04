{
  pkgs,
  video,
  ...
}:
let
  tomlFormat = pkgs.formats.toml { };

  nyaaPlay = pkgs.writeShellScript "nyaa-play" ''
    set -eu
    url="''${1:-}"
    case "$url" in
      magnet:* | http://* | https://* | /*) ;;
      *)
        echo "Refusing unexpected torrent URI" >&2
        exit 1
        ;;
    esac
    nohup ${video} -- "$url" >/dev/null 2>&1 &
  '';
in
{
  home.packages = with pkgs; [ nyaa ];

  xdg.configFile."nyaa/config.toml" = {
    force = true;
    source = tomlFormat.generate "nyaa-config.toml" {
      theme = "Catppuccin Mocha";
      default_source = "Nyaa";
      download_client = "RunCommand";
      timeout = 30;
      scroll_padding = 3;
      cursor_padding = 4;
      save_config_on_change = true;
      hot_reload_config = true;

      client.command = {
        cmd = "${nyaaPlay} '{torrent}'";
        shell_cmd = "bash -c";
      };
    };
  };

  xdg.configFile."nyaa/themes/catppuccin-mocha.toml" = {
    force = true;
    source = tomlFormat.generate "nyaa-catppuccin-mocha.toml" {
      name = "Catppuccin Mocha";
      bg = "#11111b";
      fg = "#cdd6f4";
      border = "Rounded";
      border_color = "#6e738d";
      border_focused_color = "#cba6f7";
      hl_bg = "#6e738d";
      solid_bg = "#a6e3a1";
      solid_fg = "#181926";
      trusted = "#a6e3a1";
      remake = "#f38ba8";
    };
  };
}
