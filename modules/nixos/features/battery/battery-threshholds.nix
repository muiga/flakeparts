{ ... }:
{
  flake.nixosModules.batteryThresholds =
    { pkgs, lib, ... }:
    let
      batteryThresholds = pkgs.writers.writePython3Bin "battery-thresholds" {
        doCheck = false;
      } (builtins.readFile ./battery-thresholds.py);
    in
    {
      systemd.services.battery-thresholds = {
        description = "Software battery charge thresholds";
        wantedBy = [ "multi-user.target" ];
        environment = {
          CHARGE_STOP = "80";
          CHARGE_START = "60";
        };
        serviceConfig = {
          ExecStart = lib.getExe batteryThresholds;
          Restart = "always";
          RestartSec = 5;
        };
      };
    };
}
