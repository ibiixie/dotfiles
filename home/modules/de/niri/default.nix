{
  pkgs,
  ...
}:

{
  xdg.configFile."niri/config.kdl".source = ./config.kdl;

  home.packages = with pkgs; [
    wl-clipboard-rs
    still
    satty
  ];

  # main steam window shows a black screen
  # running steam with -system-composer fixes this
  # so i add a new desktop entry to run with that
  #
  # No longer used after I switched to native Wayland mode c:
  # NOTE: Using this again to fix sluggishness with Steam, but
  #       I'm injecting it into the Steam module directly.
  # xdg.desktopEntries.steam = {
  #   name = "Steam (Niri)";
  #   exec = "steam -system-composer %U";
  # };

  # Steam sometimes stops working in a way that makes me unable to open
  # my friends list using the Steam UI, so this is a workaround for that.
  xdg.desktopEntries.steam-friends = {
    name = "Steam Friends";
    exec = "xdg-open steam://open/friends";
  };

  xdg.desktopEntries.steam-settings = {
    name = "Steam Settings";
    exec = "xdg-open steam://open/settings";
  };

  xdg.desktopEntries.steam-status-online = {
    name = "Steam Status: Online";
    exec = "xdg-open steam://friends/status/online";
  };

  xdg.desktopEntries.steam-status-invisible = {
    name = "Steam Status: Invisible";
    exec = "xdg-open steam://friends/status/invisible";
  };

  # add niri's dynamic screencast target commands to app launcher
  xdg.desktopEntries.niri-cast-target-monitor = {
    name = "Screencast: Focused Monitor";
    exec = "niri msg action set-dynamic-cast-monitor";
  };

  xdg.desktopEntries.niri-cast-target-window = {
    name = "Screencast: Focused Window";
    exec = "niri msg action set-dynamic-cast-window";
  };

  xdg.desktopEntries.niri-cast-target-clear = {
    name = "Screencast: Clear target";
    exec = "niri msg action clear-dynamic-cast-target";
  };

  xdg.desktopEntries.color-picker =
    let
      colorPicker = pkgs.writeShellApplication {
        name = "color-picker";
        runtimeInputs = [
          pkgs.gnugrep
          pkgs.wl-clipboard
        ];
        text = ''
          color=$(still -c "niri msg pick-color | grep -oE '#[0-9a-fA-F]{6}'" || true)
          [ -n "$color" ] && printf '%s' "$color" | wl-copy
        '';
      };
    in
    {
      name = "Color Picker";
      exec = "${colorPicker}/bin/color-picker";
      terminal = false;
    };
}
