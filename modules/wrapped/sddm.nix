# { ... }:
# {
#   flake.nixosModules.sddmWallpaper =
#     { pkgs, ... }:
#     {
#       systemd.tmpfiles.rules = [ "d /var/lib/sddm-wallpaper 0755 root root -" ];
#
#       systemd.services.sddm-wallpaper-sync = {
#         description = "Copy Noctalia wallpaper for the SDDM greeter";
#         wantedBy = [ "multi-user.target" ];
#         path = [
#           pkgs.jq
#           pkgs.coreutils
#         ];
#         serviceConfig.Type = "oneshot";
#         script = ''
#           src=$(jq -r '
#             ((.wallpapers // {}) | to_entries | .[0].value
#               | if type == "object" then (.dark // .light) else . end)
#             // .defaultWallpaper // empty
#           ' /home/muiga/.cache/noctalia/wallpapers.json)
#
#           if [ -z "$src" ] || [ ! -f "$src" ]; then
#             echo "wallpaper not found: '$src'"
#             exit 0
#           fi
#           install -m 644 "$src" /var/lib/sddm-wallpaper/current.jpg
#         '';
#       };
#
#       systemd.paths.sddm-wallpaper-sync = {
#         wantedBy = [ "multi-user.target" ];
#         pathConfig.PathChanged = "/home/muiga/.cache/noctalia/wallpapers.json";
#       };
#     };
# }

{ ... }:
{
  flake.nixosModules.sddmWallpaper =
    { pkgs, ... }:
    {
      systemd.tmpfiles.rules = [ "d /var/lib/sddm-wallpaper 0755 root root -" ];

      systemd.services.sddm-wallpaper-sync = {
        description = "Copy Noctalia wallpaper for the SDDM greeter";
        wantedBy = [ "multi-user.target" ];
        path = [
          pkgs.python3
          pkgs.coreutils
        ];
        serviceConfig.Type = "oneshot";
        script = ''
          src=$(python3 - <<'PY'
          import glob, tomllib

          home = "/home/muiga"

          def load(p):
              try:
                  with open(p, "rb") as f:
                      return tomllib.load(f)
              except Exception:
                  return {}

          def pick(cfg):
              w = cfg.get("wallpaper", {})
              p = w.get("default", {}).get("path")
              if p:
                  return p
              # fallback: first per-monitor entry with a path (key name unverified)
              for key in ("monitors", "monitor"):
                  for v in w.get(key, {}).values():
                      if isinstance(v, dict) and v.get("path"):
                          return v["path"]
              return None

          path = None
          for f in sorted(glob.glob(home + "/.config/noctalia/*.toml")):
              path = pick(load(f)) or path
          path = pick(load(home + "/.local/state/noctalia/settings.toml")) or path

          if path:
              if path.startswith("~/"):
                  path = home + path[1:]
              print(path)
          PY
          )

          if [ -z "$src" ] || [ ! -f "$src" ]; then
            echo "wallpaper not found: '$src'"
            exit 0
          fi
          install -m 644 "$src" /var/lib/sddm-wallpaper/current.jpg
        '';
      };

      systemd.paths.sddm-wallpaper-sync = {
        wantedBy = [ "multi-user.target" ];
        pathConfig.PathChanged = "/home/muiga/.local/state/noctalia/settings.toml";
      };
    };
}
