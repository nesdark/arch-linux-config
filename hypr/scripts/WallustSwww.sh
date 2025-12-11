#!/bin/bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##
# Wallust Colors for current wallpaper

# Define the path to the swww cache directory
cache_dir="$HOME/.cache/swww"

# Get current focused monitor (may be empty if Hyprctl not reachable)
current_monitor=$(hyprctl monitors 2>/dev/null | awk '/^Monitor/{name=$2} /focused: yes/{print name}')

# Pick the cache file for the focused monitor, else fall back to the first cache file available
if [ -n "$current_monitor" ] && [ -f "$cache_dir/$current_monitor" ]; then
  cache_file="$cache_dir/$current_monitor"
else
  cache_file=$(find "$cache_dir" -maxdepth 1 -type f | head -n1)
fi

# Parse swww cache (null-delimited; contains scaler + path). Pick first absolute path entry.
if [ -f "$cache_file" ]; then
  wallpaper_path=$(tr '\0' '\n' < "$cache_file" | awk '/^\// {print; exit}')
fi

# Bail if we still do not have a path
if [ -z "$wallpaper_path" ] || [ ! -f "$wallpaper_path" ]; then
  echo "No wallpaper path found (cache: ${cache_file:-none})"
  exit 1
fi

# Symlink for rofi preview
ln -sf "$wallpaper_path" "$HOME/.config/rofi/.current_wallpaper"

# Copy for imagemagick effects
cp -r "$wallpaper_path" "$HOME/.config/hypr/wallpaper_effects/.wallpaper_current"

# Execute wallust to apply theme (skip tty/terminal changes)
echo "Applying wallust for $wallpaper_path"
if wallust run "$wallpaper_path" -s; then
  # Reload kitty colors in running sessions
  if command -v kitty >/dev/null 2>&1; then
    kitty @ set-colors ~/.config/kitty/kitty-colors.conf >/dev/null 2>&1
  fi
  # Refresh VS Code theme to match the new palette
  "$HOME/.config/hypr/scripts/UpdateVSCodeTheme.sh" >/dev/null 2>&1 &
  # Refresh Vivaldi theme to match the new palette
  "$HOME/.config/hypr/scripts/UpdateVivaldiTheme.sh" >/dev/null 2>&1 &
  # Reload Hyprland so new colors apply to borders/bars
  if command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload
  fi
fi
