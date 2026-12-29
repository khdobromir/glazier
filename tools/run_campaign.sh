#!/usr/bin/env bash
# Full action-level session QA. Uses isolated data dirs and never a real player's saves.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export GODOT_SILENCE_ROOT_WARNING=1
godot_bin="${GODOT:-godot}"
artdir="${1:-$root/artifacts/campaign}"
mkdir -p "$artdir"
artdir="$(cd "$artdir" && pwd)"
runbase="$(mktemp -d "$artdir/run.XXXXXXXX")"
mkdir -p "$runbase/xdg"
export XDG_DATA_HOME="$runbase/xdg"
run() {
    local name="$1"; shift
    local -a exe
    if [[ -n "${GLAZIER_QA_BINARY:-}" ]]; then
        # The separate configuration-driven QA export has the identical game
        # sources and a test-only SceneTree main-loop. Not the shipping binary.
        exe=("$GLAZIER_QA_BINARY" --headless)
    else
        exe=("$godot_bin" --headless --path "$root" --script res://tests/campaign_runner.gd)
    fi
    "${exe[@]}" -- --save-dir="$runbase/$name-save" --report="$runbase/$name.json" "$@" 2>&1 | tee "$runbase/$name.log"
}

printf 'Campaign reports: %s\n' "$runbase"
# Both orders and both endings. Garden-first includes an actual persisted save/reload.
# Tide-first is uninterrupted. If a route fails, keep and report that trace but test the other.
status=0
run garden --branch=garden --ending=window --secret || status=1
run tide --branch=tide --ending=lamp --continuous --no-gift || status=1
if [ "$status" -eq 0 ]; then
    run replay --replay="$runbase/tide.json" || status=1
fi
printf 'Campaign QA exit %d (0 = both branch routes and independent replay verified)\n' "$status"
exit "$status"
