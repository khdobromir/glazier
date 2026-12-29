#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
base="$(mktemp -d)"
trap 'rm -rf "$base"' EXIT
export XDG_DATA_HOME="$base/data" XDG_CACHE_HOME="$base/cache" XDG_CONFIG_HOME="$base/config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
godot="${GODOT:-godot}"
python3 tools/validate_world.py
python3 assets/art/source/verify.py
python3 -B -m unittest discover -s experiments/core -v
"$godot" --headless --path . --editor --import --quit
for t in tests/core_runtime_test.gd tests/core_session_regression.gd tests/player_controller_test.gd tests/world_parse.gd tests/world_behavior.gd tests/world_tactics.gd tests/world_low_mass.gd tests/world_mastery_geometry.gd tests/world_minimum_bosses.gd tests/audio_runtime.gd tests/audio_ui_runtime.gd tests/audio_ui_gamepad.gd tests/bench_runtime.gd tests/root_smoke.gd; do
  echo "== $t =="
  "$godot" --headless --path . --script "$t"
done
