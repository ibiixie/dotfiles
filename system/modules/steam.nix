{
  inputs,
  pkgs,
  ...
}:

{
  imports = [
    inputs.nix-gaming.nixosModules.platformOptimizations
  ];

  environment.systemPackages = [
    pkgs.mangohud
    pkgs.osu-lazer-bin # Should probably move this to another module
  ];

  hardware.xone.enable = true;

  programs = {
    gamemode.enable = true;
    gamescope = {
      enable = true;
      # capSysNice = true;
    };

    steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;

      platformOptimizations.enable = true;

      package = pkgs.steam.override {
        extraPkgs =
          pkgs': with pkgs'; [
            libXcursor
            libXi
            libXinerama
            libXScrnSaver
            libpng
            libpulseaudio
            libvorbis
            stdenv.cc.cc.lib # Provides libstdc++.so.6
            libkrb5
            keyutils
            # Add other libraries as needed
          ];

        extraArgs = "--enable-features=UseOzonePlatform --ozone-platform=wayland -system-composer";
      };

      extraCompatPackages = [
        pkgs.proton-ge-bin
      ];

      gamescopeSession.enable = true;
    };
  };
}
