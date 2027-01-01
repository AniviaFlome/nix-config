{
  config,
  pkgs,
  ...
}:
{
  programs.mpv = {
    enable = true;
    scripts = with pkgs.mpvScripts; [
      # keep-sorted start case=no
      chapterskip
      file-browser
      keybind-visualizer
      modernz
      mpris
      mpv-subtitle-lines
      mpv-webm
      mpvacious
      occivink.seekTo
      quality-menu
      reload
      reset-all
      skipsilence
      sponsorblock-minimal
      sub-seek
      subsync
      subtitle-sync
      subtitle-translate
      webtorrent-mpv-hook
      youtube-chat
      # keep-sorted end
    ];
    scriptOpts = {
      chapterskip = {
        skip = "prologue;opening;ending;preview";
      };
      keybind-visualizer = {
        layout = "iso";
      };
      reload = {
        reload_key_binding = "Ctrl+R";
      };
      modernz = {
        hover_effect_color = "#cba6f7";
        nibble_color = "#cba6f7";
        seekbarfg_color = "#cba6f7";
        seekbarbg_color = "#272836";
        seekbar_cache_color = "#6c7086";
        seek_handle_color = "#cba6f7";
        seek_handle_border_color = "#cba6f7";

        jump_amount = "3";
        jump_softrepeat = "no";
      };
      subs2srs = {
        enable_new_note_timer = "no";
      };
      webm = {
        output_directory = "${config.xdg.userDirs.videos}/mpv";
      };
      webtorrent = {
        path = "memory";
      };
      subtitle-translate = {
        provider = "deepl";
        word_provider = "cambridge";
        deepl_api_path = config.sops.secrets."deepl-api".path;

        ocr_backend = "rapidocr";
        ocr_cuda = "yes";

        lang_from = "en";
        lang_to = "tr";

        accent = "#cba6f7";
        position = "top-center";
      };
    };
    config = {
      osc = "no";
      title-bar = "no";

      write-filename-in-watch-later-config = "yes";
      save-watch-history = "yes";

      sub-auto = "fuzzy";
      volume = 100;

      window-maximized = "yes";
      hr-seek = "yes";
      keep-open = "yes";

      watch-later-options-remove = "sub-pos";

      profile = "high-quality";
      video-sync = "display-resample";
      interpolation = true;

      vo = "gpu-next";
      hwdec = "auto-safe";
      hwdec-codecs = "all";
      gpu-api = "vulkan";

      screenshot-dir = "${config.xdg.userDirs.pictures}/mpv";
      screenshot-format = "webp";
      screenshot-webp-lossless = "yes";
    };
    bindings = {
      "ö" = "add speed -0.05";
      "ç" = "add speed 0.05";

      "c" = "script-binding quality_menu/video_formats_toggle";
      "Alt+c" = "script-binding quality_menu/audio_formats_toggle";

      "Ctrl+f" = "script-binding subtitle_lines/list_subtitles";
      "Ctrl+F" = "script-binding subtitle_lines/list_secondary_subtitles";

      "Ctrl+e" = "script-binding file_browser/browse-files";
      "Ctrl+T" = "script-binding mpvacious/mpvacious-autocopy-toggle";
      "Ctrl+G" = "script-binding mpvacious/mpvacious-animated-snapshot-toggle";

      "Alt+j" = "script-binding seek_to/toggle-seeker";
      "DEL" = "script-binding modernz/visibility";

      "F5" = "script-binding youtube_chat/load-chat";
      "Shift+F5" = "script-binding youtube_chat/chat-hidden";
      "F6" = "script-binding sub-seek-list";
      "F7" = "script-binding keybind-visualizer";

      "Alt+r" = "script-binding reset-all";
    };
  };

  home.packages = with pkgs; [
    ffsubsync
    streamlink
  ];
}
