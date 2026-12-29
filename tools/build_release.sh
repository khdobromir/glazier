#!/usr/bin/env bash
# Exact tested Godot 4.8 release; use an already installed official template or
# provide GLAZIER_TEMPLATE=/path/to/linux_release.x86_64. Never alters system files.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT:-godot}"
version='4.8.stable.official.6b1d9928d'
if ! "$godot" --version | grep -Fxq "$version"; then echo "Expected Godot $version" >&2; exit 1; fi
out="${1:-$root/dist}"
mkdir -p "$out"; out="$(cd "$out" && pwd)"
build_data="${GLAZIER_BUILD_DATA:-$root/.build-data}"
mkdir -p "$build_data"/{data,cache,config}
export XDG_DATA_HOME="$build_data/data" XDG_CACHE_HOME="$build_data/cache" XDG_CONFIG_HOME="$build_data/config"
templates="$XDG_DATA_HOME/godot/export_templates/4.8.stable"
mkdir -p "$templates"
if [[ ! -x "$templates/linux_release.x86_64" ]]; then
  template="${GLAZIER_TEMPLATE:-$root/experiments/godot/.local-tools/export/linux_release.x86_64}"
  if [[ ! -r "$template" ]]; then
    echo "Install the official Godot 4.8 templates or set GLAZIER_TEMPLATE to linux_release.x86_64." >&2; exit 1
  fi
  printf '%s  %s\n' b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535 "$template" | sha256sum -c
  install -m755 "$template" "$templates/linux_release.x86_64"
fi
"$godot" --headless --path "$root" --editor --import --quit
"$godot" --headless --path "$root" --export-release "Linux x86_64" "$out/glazier"
chmod +x "$out/glazier"
echo "Export: $out/glazier"
