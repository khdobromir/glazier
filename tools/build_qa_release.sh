#!/usr/bin/env bash
# Build the same committed production sources with an internal QA main loop.
# This binary is NEVER put in the user-facing game archive.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$root/dist/qa}"
mkdir -p "$out"; out="$(cd "$out" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git -C "$root" archive HEAD | tar -xf - -C "$tmp"
python3 - "$tmp" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1])
cfg=p/'project.godot'
s=cfg.read_text().replace('[application]','[application]\nrun/main_loop_type="GlazierCampaignTest"').replace('run/main_scene="res://game/main.tscn"','run/main_scene="res://tests/qa_empty.tscn"')
(p/'tests/qa_empty.tscn').write_text('[gd_scene format=3]\n\n[node name="QANoop" type="Node"]\n')
cfg.write_text(s)
exp=p/'export_presets.cfg'
s=exp.read_text().replace('tests/*,','')
exp.write_text(s)
PY
export GLAZIER_TEMPLATE="${GLAZIER_TEMPLATE:-$root/experiments/godot/.local-tools/export/linux_release.x86_64}"
"$tmp/tools/build_release.sh" "$out"
mv "$out/glazier" "$out/glazier-qa"
printf '%s\n' "QA only: $out/glazier-qa"
