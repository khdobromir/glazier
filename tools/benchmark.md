# Measuring the exported game on the target laptop

No dev engine or Python dependencies beyond the standard library are required. Run the exact Linux export after unpacking it. On a working Wayland session, verify in the output that the reported adapter is the expected Radeon Vega and renderer is Mobile Vulkan, not llvmpipe/lavapipe or a dummy display.

```sh
python3 tools/benchmark.py --binary /path/to/glazier --out ~/glazier-benchmark --display-driver wayland
```

By default this runs twice: uncapped and max_fps 60, both with VSync disabled to separate the cap from display refresh. The script gives the game a separate XDG profile. No player saves or preferences are read or changed in the ordinary profile. Use `--quick` for smoke (less sampling), `--long` for 100 extra room transitions, `--quality 0|1|2` and `--size WIDTHxHEIGHT` for a deliberate comparison. Tier 0 scales the 3D renderer; do not label it native 1080p. Close other heavy applications and keep laptop power profile consistent.

Without the Python script, the shipping executable itself exposes the same opt-in runner (standalone with its assets packed):

```sh
./glazier -- --benchmark --bench-cap=0 --bench-size=1920x1080 --bench-quality=1 --bench-report=/absolute/path/uncapped.json
./glazier -- --benchmark --bench-cap=60 --bench-size=1920x1080 --bench-quality=1 --bench-report=/absolute/path/capped.json
```

The game refuses the normal save path in benchmark mode. Fixtures start with a new unique `user://benchmark/run-…/body-of-glass.save`. Only this isolated path is written. In direct CLI use it may be deleted manually after reviewing a report; the ordinary save remains unchanged. The script retains its own isolated profile alongside evidence.

## What runs

- **normal_play / greenhouse**: ordinary physics and HUD/audio in actual court/greenhouse rooms, repeated movement, jump, aim, shots, recall and attacks against real actors.
- **boss_gardener / boss_last_form**: real boss controller and arena. The user needn't honestly defeat the boss to measure a fixture; this is not campaign acceptance.
- **destruction_burst**: the live gardener arena with explicit decorative shatter event injection into the shipping particle pipeline; records the maximum live MultiMesh instances/chips. These messages do not create ledger plates.
- **transitions**: settle the current room, actually stream in the production scene from another region, save, update audio/HUD. 12 entries (4 quick), plus optional 100 long run.
- **reloads**: reload the actual isolated save envelope and reconstruct room/view. Eight reloads (three quick).

For each phase the report contains a warmup period before collection; standard phases have at least 480 physics ticks and 240 timing samples, quick 48/48. Histories include raw wall-clock frame intervals and nearest-rank p50, p95, p99, max, mean, fractions over 16.67 and 33.33 ms. Draw/object/primitive counters are measured in the same game renderer. Process/physics monitor times and a separate view/HUD script timer aid diagnosis. RSS sampled through Linux procfs, node/resource counts and driver-reported video memory are shown. Linux process CPU seconds and average core-equivalents are derived from process accounting ticks when `getconf CLK_TCK` is available. If readable, the harness samples AMD-style sysfs GPU-busy counters; it records device/vendor IDs without claiming a particular sysfs card is the rendering adapter. On a headless/cloud run they may be absent. Zero or missing GPU counters may mean unavailable, not zero GPU work. Each memory sample records its timestamp, simulation ticks and operation count so long-streaming trends can be inspected.

A frame interval is the wall-clock delta between adjacent process callbacks; it includes scheduling, simulation and preceding rendering submission. This is not a GPU fence measurement. Operation latency includes the synchronous runtime call, view regeneration and committed save. Cold fixture time is initialization of that named scenario, not the process launch-to-menu time. A separate engine-uptime startup marker measures boot-to-first-fixture setup/first processed view before warmup; this is not a GPU fence timestamp, nor necessarily a cold OS file cache. The long test exposes trends in sampled memory and objects, not a formal leak proof.

Cloud/dummy headless can verify determinism and runner plumbing but cannot support visual performance claims. On offscreen software Vulkan, actual draw measurements are informative only about that device; they do not prove Vega 7's performance, power consumption or screen pacing. Real 60 Hz gameplay should be evaluated on the target laptop and with representative human input in addition to this benchmark.

Developer regression commands (run from repository root with the pinned engine):

```sh
godot --headless --path . --script res://tests/bench_runtime.gd
godot --headless --path . -- --benchmark --bench-quick --bench-report=/absolute/path/headless.json
python3 tools/benchmark.py --validate-existing /absolute/path/headless.json --allow-dummy
```
