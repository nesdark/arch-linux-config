#!/bin/bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##
# Sync VS Code colors with the latest Wallust palette.

set -euo pipefail

LOG_FILE="$HOME/.config/hypr/UpdateVSCodeTheme.log"

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG_FILE"
}

# Prefer the currently rendered Wallust template (matches Hypr/waybar), else fall back to newest dark JSON.
TEMPLATE_PALETTE="$HOME/.config/hypr/wallust/wallust-hyprland.conf"

palette_file=""
palette_source="template"
if [ -f "$TEMPLATE_PALETTE" ]; then
  palette_file="$TEMPLATE_PALETTE"
else
  palette_file=$(
    find "$HOME/.cache/wallust" -maxdepth 2 -type f -name 'Kmeans*Dark' -printf '%T@ %p\n' 2>/dev/null \
      | sort -nr \
      | head -n1 \
      | cut -d' ' -f2-
  )
  palette_source="cache"
fi

if [ -z "$palette_file" ] || [ ! -f "$palette_file" ]; then
  log "VSCode theme sync: no Wallust palette found."
  exit 0
fi
log "Using palette ($palette_source) $palette_file"

# Best-effort detection of VS Code configuration locations.
settings_candidates=(
  "$HOME/.config/Code - OSS/User/settings.json"
  "$HOME/.config/Code/User/settings.json"
  "$HOME/.config/VSCodium/User/settings.json"
  "$HOME/.var/app/com.visualstudio.code/config/Code/User/settings.json"
  "$HOME/.var/app/com.vscodium.codium/config/VSCodium/User/settings.json"
)

# Write to every existing VS Code settings path; if none exist yet, seed the first candidate.
settings_targets=()
for candidate in "${settings_candidates[@]}"; do
  if [ -d "$(dirname "$candidate")" ]; then
    settings_targets+=("$candidate")
  fi
done

if [ ${#settings_targets[@]} -eq 0 ]; then
  settings_targets+=("${settings_candidates[0]}")
  mkdir -p "$(dirname "${settings_targets[0]}")"
fi
log "Target settings: ${settings_targets[*]}"

python - "$palette_file" "$palette_source" "${settings_targets[@]}" <<'PY' >>"$LOG_FILE" 2>&1
import json
import pathlib
import re
import sys

if len(sys.argv) < 4:
    sys.exit(0)

palette_path = pathlib.Path(sys.argv[1])
palette_source = sys.argv[2]
settings_paths = [pathlib.Path(p) for p in sys.argv[3:]]

def read_palette(path: pathlib.Path, source: str):
    if source == "template":
        # Parse lines like `$color0 = rgb(000204)`
        pattern = re.compile(r"\$(\w+)\s*=\s*rgb\(([0-9a-fA-F]{6})\)")
        colors = {}
        for line in path.read_text().splitlines():
            m = pattern.search(line)
            if not m:
                continue
            key, value = m.groups()
            colors[key] = f"#{value}"
        if colors:
            return colors
    # Fallback: JSON palette
    return json.loads(path.read_text())

palette = read_palette(palette_path, palette_source)

def get(key, fallback):
    return palette.get(key) or fallback

def with_alpha(hex_color: str, alpha: str) -> str:
    if not hex_color:
        return ""
    c = hex_color.strip()
    if not c.startswith("#"):
        c = f"#{c}"
    if len(c) == 7:
        return f"{c}{alpha}"
    if len(c) == 9:
        return f"{c[:7]}{alpha}"
    return c

def apply_settings(settings_path: pathlib.Path):
    # Read existing settings; if JSON/JSONC is invalid, do NOT overwrite the file.
    try:
        raw = settings_path.read_text()
    except FileNotFoundError:
        settings = {}
    else:
        parsed = None
        try:
            parsed = json.loads(raw)
        except Exception:
            # Attempt to handle JSON with comments (JSONC) by stripping them.
            stripped = re.sub(r"//.*?$", "", raw, flags=re.MULTILINE)
            stripped = re.sub(r"/\*.*?\*/", "", stripped, flags=re.DOTALL)
            try:
                parsed = json.loads(stripped)
            except Exception as exc:
                print(f"Skipping VS Code settings update (invalid JSON in {settings_path}): {exc}", file=sys.stderr)
                return
        settings = parsed if isinstance(parsed, dict) else {}

    # Soft, Neovim-like slab: single background, subtle highlights.
    bg = get("background", "#111111")
    fg = get("foreground", get("color7", "#dddddd"))
    # Prefer a bright primary accent (yellows from the palette), fall back to foreground.
    accent = get("color6", get("color7", fg))

    editor_bg = bg
    panel_bg = bg
    bar_bg = bg
    tab_active = bg
    tab_inactive = with_alpha(bg, "f0")
    line_highlight = with_alpha(fg, "08")          # very subtle
    selection = with_alpha(fg, "14")               # soft selection
    selection_inactive = with_alpha(fg, "10")
    gutter_bg = editor_bg
    border_color = with_alpha(accent, "20")

    colors = settings.get("workbench.colorCustomizations", {})
    colors.update({
        "editor.background": editor_bg,
        "editor.foreground": fg,
        "editor.lineHighlightBackground": line_highlight,
        "editor.selectionBackground": selection,
        "editor.inactiveSelectionBackground": selection_inactive,
        "editorGutter.background": gutter_bg,
        "editorCursor.foreground": accent,
        "editorCursor.background": accent,

        # Line numbers & editor frame (remove purple gutter/outline).
        "editorLineNumber.foreground": with_alpha(fg, "80"),
        "editorLineNumber.activeForeground": accent,
        "editor.lineHighlightBorder": with_alpha(accent, "26"),

        "sideBar.background": bar_bg,
        "sideBar.foreground": fg,
        "sideBarSectionHeader.foreground": accent,
        "sideBarSectionHeader.background": bar_bg,
        "sideBar.border": border_color,

        "activityBar.background": bar_bg,
        "activityBar.foreground": accent,
        "activityBar.inactiveForeground": with_alpha(fg, "aa"),
        "activityBar.activeBorder": accent,

        "statusBar.background": bar_bg,
        "statusBar.foreground": accent,
        "statusBarItem.prominentForeground": bg,
        "statusBarItem.prominentBackground": accent,

        "titleBar.activeBackground": bar_bg,
        "titleBar.inactiveBackground": with_alpha(bar_bg, "e0"),

        "tab.activeBackground": tab_active,
        "tab.inactiveBackground": tab_inactive,
        "tab.border": "#00000000",
        "tab.activeBorderTop": accent,
        "tab.activeForeground": fg,
        "tab.inactiveForeground": with_alpha(fg, "aa"),
        "tab.hoverBackground": with_alpha(accent, "10"),

        # Unfocused tab states (kill remaining purple from base theme).
        "tab.unfocusedActiveBackground": tab_active,
        "tab.unfocusedActiveForeground": fg,
        "tab.unfocusedInactiveBackground": tab_inactive,
        "tab.unfocusedInactiveForeground": with_alpha(fg, "88"),
        "tab.unfocusedActiveBorderTop": accent,
        "tab.unfocusedInactiveBorderTop": "#00000000",

        "panel.background": panel_bg,
        "panel.border": border_color,

        # Editor groups / top path bar (tabs header).
        "editorGroupHeader.tabsBackground": bar_bg,
        "editorGroupHeader.tabsBorder": border_color,
        "editorGroupHeader.noTabsBackground": bar_bg,
        "editorGroup.border": border_color,

        # Lists, menus, buttons – reduce Omni purples in interactive elements.
        "list.activeSelectionBackground": with_alpha(accent, "26"),
        "list.activeSelectionForeground": fg,
        "list.highlightForeground": accent,
        "list.hoverBackground": with_alpha(accent, "12"),
        "list.inactiveSelectionBackground": with_alpha(accent, "12"),
        "list.inactiveSelectionForeground": fg,

        "dropdown.background": bar_bg,
        "dropdown.border": border_color,

        "button.background": accent,
        "button.foreground": bg,
        "button.hoverBackground": with_alpha(accent, "e0"),

        "scrollbarSlider.activeBackground": with_alpha(accent, "80"),
        "scrollbarSlider.hoverBackground": with_alpha(accent, "40"),

        "editorWidget.border": border_color,
        "settings.headerForeground": accent,

        # Breadcrumb path colors.
        "breadcrumb.background": bar_bg,
        "breadcrumb.foreground": with_alpha(fg, "cc"),
        "breadcrumb.focusForeground": accent,
        "breadcrumb.activeSelectionForeground": accent,

        # Global focus / selection / inputs (search, Codex text areas, etc.).
        "focusBorder": border_color,
        "selection.background": with_alpha(accent, "26"),
        "input.background": bar_bg,
        "input.border": border_color,
        "inputOption.activeBorder": accent,
        "inputOption.activeBackground": with_alpha(accent, "26"),
        "input.placeholderForeground": with_alpha(fg, "88"),

        "list.focusBackground": with_alpha(accent, "26"),
        "list.dropBackground": with_alpha(accent, "26"),

        "quickInput.background": bar_bg,
        "quickInput.foreground": fg,
        "quickInputTitle.background": with_alpha(accent, "26"),

        "terminal.background": editor_bg,
        "terminal.foreground": fg,
        "terminalCursor.background": accent,
        "terminalCursor.foreground": accent,
        "terminal.ansiBlack": get("color0", "#000000"),
        "terminal.ansiRed": get("color1", "#cd3131"),
        "terminal.ansiGreen": get("color2", "#0dbc79"),
        "terminal.ansiYellow": get("color3", "#e5e510"),
        "terminal.ansiBlue": get("color4", "#2472c8"),
        "terminal.ansiMagenta": get("color5", "#bc3fbc"),
        "terminal.ansiCyan": get("color6", "#11a8cd"),
        "terminal.ansiWhite": get("color7", "#e5e5e5"),
        "terminal.ansiBrightBlack": get("color8", get("color0", "#666666")),
        "terminal.ansiBrightRed": get("color9", get("color1", "#f14c4c")),
        "terminal.ansiBrightGreen": get("color10", get("color2", "#23d18b")),
        "terminal.ansiBrightYellow": get("color11", get("color3", "#f5f543")),
        "terminal.ansiBrightBlue": get("color12", get("color4", "#3b8eea")),
        "terminal.ansiBrightMagenta": get("color13", get("color5", "#d670d6")),
        "terminal.ansiBrightCyan": get("color14", get("color6", "#29b8db")),
        "terminal.ansiBrightWhite": get("color15", get("color7", "#e5e5e5")),
    })
    settings["workbench.colorCustomizations"] = colors
    settings.setdefault("workbench.colorTheme", "Default Dark Modern")

    # Apply JetBrains Mono Nerd as the main editor / terminal font.
    settings["editor.fontFamily"] = "JetBrains Mono Nerd Font, JetBrains Mono, monospace"
    settings["terminal.integrated.fontFamily"] = "JetBrains Mono Nerd Font, JetBrains Mono, monospace"

    settings_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        settings_path.write_text(json.dumps(settings, indent=4))
    except PermissionError as exc:
        print(f"VS Code colors skipped (no write permission for {settings_path}): {exc}", file=sys.stderr)
        return

    print(f"VS Code colors updated using {palette_path.name} -> {settings_path}")

for target in settings_paths:
    apply_settings(target)
PY

exit 0
