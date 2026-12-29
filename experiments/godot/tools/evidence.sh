#!/bin/sh
# Use from any directory. SW_DISPLAY=1 for the Debian single-client fallback; omit on hardware.
set -eu
cd "$(dirname "$0")/.."
project=$PWD
out=${1:-"$project/evidence-raw/verified"}
mkdir -p "$out"; out=$(cd "$out" && pwd)
run_scene() {
 method=$1; mode=$2; hz=$3; dest=$4
 mkdir -p "$dest"
 set -- godot --path "$project" --audio-driver Dummy --rendering-method "$method"
 if [ "${SW_DISPLAY:-0}" = 1 ]; then set -- python3 tools/software_display.py "$@" --display-driver wayland; fi
 "$@" -- "--mode=$mode" "--hz=$hz" "--out=$dest" >"$dest/run.log" 2>&1
 grep -q '^GLAZIER_CAPTURE_COMPLETE' "$dest/run.log"
 if grep -Eq '(^| )(ERROR|SCRIPT ERROR|SHADER ERROR):' "$dest/run.log"; then cat "$dest/run.log" >&2; exit 1; fi
}
for method in mobile forward_plus; do
 run_scene "$method" album 24 "$out/$method/still"
 run_scene "$method" bench 32 "$out/$method/bench"
 python3 tools/summary.py "$out/$method/bench" > "$out/$method/bench/summary.json"
done
for method in mobile forward_plus; do
 frames="$out/$method/movie"
 run_scene "$method" record 24 "$frames"
 ffmpeg -y -hide_banner -loglevel error -framerate 24 -i "$frames/frame%04d.png" -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -movflags +faststart -threads 2 "$out/$method/court.mp4"
 ffprobe -v error -select_streams v -show_entries stream=codec_name,width,height,nb_frames,duration -of json "$out/$method/court.mp4" > "$out/$method/clip.json"
done
