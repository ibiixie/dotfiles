{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  # TODO: i should move these into their own module along with the rest :v
  gpuSysfs = "/sys/bus/pci/devices/0000:03:00.0/tile0/gt0/freq0";

  pinArcGpuFreq = pkgs.writeShellScript "pin-arc-freq" ''
    ${pkgs.coreutils}/bin/cat "${gpuSysfs}/max_freq" > "${gpuSysfs}/min_freq"
  '';

  unpinArcGpuFreq = pkgs.writeShellScript "unpin-arc-freq" ''
    ${pkgs.coreutils}/bin/cat "${gpuSysfs}/rpe_freq" > "${gpuSysfs}/min_freq"
  '';
in
{
  imports = [
    ./audio

    ./settings.nix
    ./secrets.nix

    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  hardware.cpu.intel.updateMicrocode = true;

  # CachyOS kernel
  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  boot.kernelPackages =
    inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-latest-lto-x86_64-v3;

  # Gaming
  boot.kernelModules = [ "ntsync" ];

  # The SCX Flash scheduler seems to perform a lot better under load.
  # Especially noticeable when using low-latency audio during high CPU stress.
  # ADNDM:
  # Flash causes massive lagspikes in some games, switching to bpfland instead.
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_bpfland";
      default_mode = "LowLatency";
      scheds.scx_bpfland.lowlatency_mode = [
        "-m"
        "performance"
        "-w"
      ];
    };
  };

  # SCX flash fails on boot but succeeds later on. As a workaround
  # I just introduce a delay to the startup of the service.
  # systemd.services.scx.serviceConfig.ExecStartPre = "${pkgs.coreutils}/bin/sleep 10";

  # QuickSync/VAAPI is mostly broken on Alchemist GPUs when using the
  # newer `xe` graphics driver due to lack of HuC support. This patch
  # implements support for the GPU to enable QuickSync/VAAPI properly.
  boot.kernelPatches = [
    {
      name = "xe-dg2-huc-mei";
      patch = pkgs.fetchpatch2 {
        url = "https://gitlab.freedesktop.org/drm/xe/kernel/-/commit/4fc0ff994edb4e1e6c00e42ea2ac6d72a3c27efb.patch";
        hash = "sha256-yvnAtOeozZQcbVhv7pdpADHLKJsEAQvvxlO4dgWfZ7Q=";
      };
    }
  ];

  powerManagement.cpuFreqGovernor = "performance";

  hardware.enableAllFirmware = true;
  # hardware.enableAllHardware = true;

  # To make Keychron Launcher work with my keyboard
  # TODO: move to a separate module?

  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "keychron-udev-rules";
      destination = "/lib/udev/rules.d/50-keychron.rules";
      text = ''
        # Keyboard and Keychron Link (use your own product IDs)
        KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="0c11", TAG+="uaccess"

        # DFU mode, for firmware upgrades
        SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="df11", TAG+="uaccess"
        SUBSYSTEM=="usb", ATTR{idVendor}=="2e3c", ATTR{idProduct}=="df11", TAG+="uaccess"
      '';
    })
  ];

  environment.systemPackages = with pkgs; [
    dfu-util
    usbutils
  ];

  networking.hostName = "twinktop";
  networking.firewall.allowedTCPPorts = [
    21622
    26900

    # Jellyfin
    8096
    8920
  ];
  networking.firewall.allowedUDPPorts = [
    26900
    26901
    26902

    # Jellyfin
    7359
    1900
  ];

  # Quad9 DoH
  networking = {
    nameservers = [
      "127.0.0.1"
    ];
    dhcpcd.extraConfig = "nohook resolv.conf";
    networkmanager.dns = "none";
  };

  services.dnscrypt-proxy = {
    enable = true;
    settings = {
      sources.public-resolvers = {
        urls = [
          "https://raw.githubusercontent.com/DNSCrypt/dnscrypt-resolvers/master/v3/public-resolvers.md"
          "https://download.dnscrypt.info/resolvers-list/v3/public-resolvers.md"
        ];
        minisign_key = "RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3";
        cache_file = "/var/lib/dnscrypt-proxy/public-resolvers.md";
      };

      ipv6_servers = false;
      require_dnssec = true;
      require_nolog = true;

      server_names = [
        # "quad9-doh-ip4-port443-nofilter-pri"
        "quad9-dnscrypt-ip4-nofilter-pri"
      ];
    };
  };

  # TODO: Move this?
  programs.nix-ld.enable = true;

  # Gamemode has no powerformance mode for Arc GPUs
  # Pin the GPU frequency to max as a custom step.
  # TODO: i should move this into its own module :v
  programs.gamemode.settings.custom = lib.mkIf config.programs.gamemode.enable ({
    start = "/run/wrappers/bin/sudo ${pinArcGpuFreq}";
    end = "/run/wrappers/bin/sudo ${unpinArcGpuFreq}";
  });

  hardware.graphics.extraPackages = [
    pkgs.intel-media-driver
    pkgs.vpl-gpu-rt
    pkgs.intel-compute-runtime
  ];

  # Probably not used, but might as well c:
  services.xserver.videoDrivers = [ "modesetting" ];

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";

    # I hit the limit every now and then which causes
    # games to compile shader every startup, so I'm
    # setting an overkill limit to prevent that.
    # NOTE: Might have to clear the cache manually
    # occasionally at ~/.cache/mesa_shader_cache
    MESA_SHADER_CACHE_MAX_SIZE = "50G";
  };

  boot.kernelParams = [
    "i915.force_probe=!56a0"
    "xe.force_probe=56a0"
  ];

  # See https://github.com/NixOS/nixpkgs/issues/534620
  boot.supportedFilesystems.ntfs = lib.mkForce false;

  fileSystems."/Storage" = {
    device = "/dev/disk/by-uuid/B2783C05783BC6BF";
    fsType = "ntfs";
    options = [
      "noatime"
      "nofail"
      "rw"
      "uid=1000"
    ];
  };

  # TODO: Switch to ntfs
  fileSystems."/Archive" = {
    device = "/dev/disk/by-uuid/94A4EB75A4EB57EE";
    fsType = "ntfs";
    options = [
      "noatime"
      "nofail"
      "rw"
      "uid=1000"
    ];
  };

  # TODO: Switch to ntfs
  fileSystems."/Dying-Archive" = {
    device = "/dev/disk/by-uuid/509C44B39C4494FE";
    fsType = "ntfs";
    options = [
      "noatime"
      "nofail"
      "rw"
      "uid=1000"
    ];
  };

  users.users.biixie = {
    isNormalUser = true;
    description = "Biixie";

    extraGroups = [
      "wheel"
      "networkmanager"
      "docker"
      "gamemode"
      "audio"
      "kvm"
    ];

    hashedPasswordFile = config.sops.secrets."users/biixie/password".path;

    shell = pkgs.fish;

    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG0hpm4wxNoqYj4MLqjZtUDs095vcgG7Wukb0uDryCZH"
    ];
  };

  services = {
    openssh = {
      enable = true;
      ports = [ 21622 ];
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        AllowUsers = [
          "*@192.168.1.*"
        ];
      };
    };
  };

  # arc-unpun-freq and arc-pin-freq scripts will prompt for password and
  # fail silently when gamemoded runs them, so we set NOPASSWD on them.
  # TODO: i should move this into its own module :v
  security.sudo.extraRules = lib.mkIf config.programs.gamemode.enable (
    lib.mkAfter [
      {
        users = [ "biixie" ];
        commands = [
          {
            command = "${pinArcGpuFreq}";
            options = [ "NOPASSWD" ];
          }
          {
            command = "${unpinArcGpuFreq}";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ]
  );

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?

}
