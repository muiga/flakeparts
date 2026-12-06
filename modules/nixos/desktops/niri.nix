{ ... }:
{
  flake.nixosModules.niri =
    { pkgs, ... }:
    let
      astronaut = pkgs.sddm-astronaut.override {
        embeddedTheme = "astronaut";
        themeConfig.Background = "/var/lib/sddm-wallpaper/current.jpg";
      };
    in
    {
      programs.niri.enable = true;

      environment.systemPackages = with pkgs; [
        xwayland-satellite
        noctalia
        brightnessctl
        gpu-screen-recorder
        cliphist
        wl-clipboard
        bibata-cursors
        astronaut
        nautilus
        gsettings-desktop-schemas
        gtk3
      ];

      services.displayManager.sddm = {
        enable = true;
        wayland = {
          enable = true;
          compositor = "kwin";
        };
        package = pkgs.kdePackages.sddm;
        theme = "sddm-astronaut-theme";
        extraPackages = [
          astronaut
          pkgs.kdePackages.qtmultimedia
          pkgs.kdePackages.qtsvg
          pkgs.kdePackages.qtvirtualkeyboard
        ];
        settings = {
          Theme = {
            CursorTheme = "Bibata-Modern-Classic";
            CursorSize = 24;
          };
          General.GreeterEnvironment = "KWIN_FORCE_SW_CURSOR=1";
        };
      };

      xdg.portal = {
        enable = true;
        extraPortals = [
          pkgs.xdg-desktop-portal-gnome
          pkgs.xdg-desktop-portal-gtk
        ];
        config.niri = {
          default = [
            "gnome"
            "gtk"
          ];
          "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        };
      };

      environment.sessionVariables = {
        NIXOS_OZONE_WL = "1";
        XCURSOR_THEME = "Bibata-Modern-Classic";
        XCURSOR_SIZE = "18";
        # Ensures GSettings schemas are in XDG_DATA_DIRS
        XDG_DATA_DIRS = [
          "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}"
          "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}"
        ];
      };
    };
}
