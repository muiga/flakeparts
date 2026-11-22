{ ... }:
{
  flake.nixosModules.backlight =
    { pkgs, lib, ... }:
    let
      kbdBacklight = pkgs.writers.writePython3Bin "kbd-backlight-idle" {
        libraries = [ pkgs.python3Packages.evdev ];
        doCheck = false;
      } (builtins.readFile ./kbd-backlight.py);
    in
    {
      systemd.services.kbd-backlight-idle = {
        description = "Keyboard backlight idle timeout + day/night level";
        wantedBy = [ "multi-user.target" ];
        environment = {
          IDLE_SECONDS = "30";
          DAY_START_HOUR = "7";
          NIGHT_START_HOUR = "19";
        };
        serviceConfig = {
          ExecStart = lib.getExe kbdBacklight;
          Restart = "always";
          RestartSec = 2;
        };
      };
    };
}
