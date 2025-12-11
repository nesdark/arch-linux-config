#!/bin/bash
# Sync a Vivaldi theme to the current Wallust palette.
# Generates/updates a custom theme and points Vivaldi at it.

set -euo pipefail

# Always target the real user home (even if launched via sudo)
TARGET_USER="${SUDO_USER:-${LOGNAME:-${USER:-}}}"
TARGET_HOME="$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f6)"
[ -z "${TARGET_HOME}" ] && TARGET_HOME="$HOME"

LOG_FILE="$TARGET_HOME/.config/hypr/UpdateVivaldiTheme.log"
PREFERENCES="$TARGET_HOME/.config/vivaldi/Default/Preferences"
BACKUP="$PREFERENCES.bak"
TEMPLATE_PALETTE="$TARGET_HOME/.config/hypr/wallust/wallust-hyprland.conf"
WALLUST_CACHE="$TARGET_HOME/.cache/wallust"
mkdir -p "$(dirname "$LOG_FILE")"

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG_FILE"
}

notify_restart() {
  if command -v notify-send >/dev/null 2>&1; then
    notify-send "Vivaldi theme updated" "Restart Vivaldi to apply the wallpaper colors." -u low
  fi
}

if [ ! -f "$PREFERENCES" ]; then
  log "Skipping: Vivaldi preferences not found at $PREFERENCES"
  exit 0
fi

palette_file=""
palette_source="template"
if [ -f "$TEMPLATE_PALETTE" ]; then
  palette_file="$TEMPLATE_PALETTE"
else
  palette_file=$(find "$WALLUST_CACHE" -maxdepth 2 -type f -name 'Kmeans*Dark' -printf '%T@ %p\n' 2>/dev/null \
    | sort -nr \
    | head -n1 \
    | cut -d' ' -f2-)
  palette_source="cache"
fi

if [ -z "$palette_file" ] || [ ! -f "$palette_file" ]; then
  log "Skipping: no Wallust palette found"
  exit 0
fi

vivaldi_running=0
if pgrep -x vivaldi-bin >/dev/null 2>&1; then
  vivaldi_running=1
  log "Vivaldi is running (vivaldi-bin); applying theme anyway and notifying to restart."
fi

cp -f "$PREFERENCES" "$BACKUP" 2>/dev/null || true

python - "$palette_file" "$palette_source" "$PREFERENCES" <<'PY'
import json
import pathlib
import re
import sys
from datetime import datetime

if len(sys.argv) < 4:
    sys.exit(0)

palette_path = pathlib.Path(sys.argv[1])
palette_source = sys.argv[2]
prefs_path = pathlib.Path(sys.argv[3])
THEME_ID = "WallustAuto"
THEME_NAME = "Wallust Auto"


def read_palette(path: pathlib.Path, source: str):
    if source == "template":
        pattern = re.compile(r"\$(\w+)\s*=\s*rgb\(([0-9a-fA-F]{6})\)")
        colors = {}
        for line in path.read_text().splitlines():
            m = pattern.search(line)
            if m:
                key, value = m.groups()
                colors[key] = f"#{value}"
        if colors:
            return colors
    return json.loads(path.read_text())


def read_prefs(path: pathlib.Path):
    try:
        return json.loads(path.read_text())
    except Exception as exc:
        print(f"Failed to parse Vivaldi preferences: {exc}", file=sys.stderr)
        sys.exit(1)


def write_prefs(path: pathlib.Path, data: dict):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2))
    tmp.replace(path)


palette = read_palette(palette_path, palette_source)

# Map Wallust palette to Vivaldi with stronger accents (closer to terminal/VS Code)
bg = palette.get("background") or palette.get("color0") or "#1d1e21"
fg = palette.get("foreground") or palette.get("color7") or "#d3d9e3"
accent = (
    palette.get("color4")  # usually a bright accent
    or palette.get("color6")
    or palette.get("color2")
    or fg
)
highlight = palette.get("color6") or accent

prefs = read_prefs(prefs_path)
vivaldi = prefs.setdefault("vivaldi", {})
themes = vivaldi.setdefault("themes", {})
user_themes = themes.setdefault("user", [])

new_theme = {
    "engineVersion": 1,
    "id": THEME_ID,
    "name": THEME_NAME,
    "accentFromPage": False,
    "accentOnWindow": True,
    "accentSaturationLimit": 1,
    "alpha": 1,
    "backgroundImage": "",
    "backgroundPosition": "stretch",
    "blur": 0,
    "colorAccentBg": accent,
    "colorBg": bg,
    "colorFg": fg,
    "colorHighlightBg": highlight,
    "colorWindowBg": bg,
    "contrast": 0,
    "dimBlurred": False,
    "preferSystemAccent": False,
    "radius": 14,
    "simpleScrollbar": True,
    "transparencyTabBar": False,
    "transparencyTabs": False,
    "url": "",
    "version": 1,
    "updated": datetime.utcnow().isoformat() + "Z",
}

# Replace or append the custom theme
replaced = False
for idx, theme in enumerate(user_themes):
    if isinstance(theme, dict) and theme.get("id") == THEME_ID:
        user_themes[idx] = new_theme
        replaced = True
        break
if not replaced:
    user_themes.append(new_theme)

themes["current"] = THEME_ID
themes["current_private"] = THEME_ID

schedule = vivaldi.setdefault("theme", {}).setdefault("schedule", {})
os_sched = schedule.setdefault("o_s", {})
os_sched["light"] = THEME_ID
os_sched["dark"] = THEME_ID

write_prefs(prefs_path, prefs)
print(f"Updated Vivaldi theme to {THEME_ID} using palette {palette_path} ({palette_source})")
PY

log "Updated Vivaldi theme from $palette_source palette ($palette_file)"
if [ "$vivaldi_running" -eq 1 ]; then
  notify_restart
fi

exit 0
