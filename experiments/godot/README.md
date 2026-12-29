# Iris Court: comparative study A

Godot 4.8.stable.official.6b1d9928d, orthographic 3D, gameplay coordinates X/Y (+Z toward the viewer). This folder is a repeatable renderer and timing study, not a second version of the game. It reads the **same generated GLBs, vertex normals, thickness channel, pivot rig and color swatches** as the other experiment. It does not import the provided illustration or render from a flattened backdrop.

## Run

From this directory, with the shared kit under `../../assets/art/generated`:

```sh
godot --path . --rendering-method mobile
godot --path . --rendering-method forward_plus
godot --headless --path . -- --mode=verify
./tools/evidence.sh /tmp/glazier-godot-study
```

The room loops. To use a nonstandard shared kit, append `-- --art=/absolute/path/to/generated`. For a single still: `godot --path . -- --mode=still --at=4.5 --out=/tmp/iris`. Evidence requires Godot 4.8, Python 3 and FFmpeg for packaging PNG frames into a silent 24 FPS H.264 file. Make sure a native 1920×1080 drawable fits the display; check the captured PNG and manifest. The test does not upscale from a lower internal resolution. The editor/renderer binaries or OS packages are **not** bundled with this isolated study.

No accessible hardware GPU? On this Debian 13 worker we used the application's ordinary Wayland client with Weston's headless backend in its documented single-client mode, and Mesa lavapipe. To reproduce on a matching Debian userland:

```sh
SW_DISPLAY=1 ./tools/evidence.sh /tmp/glazier-godot-software
```

It downloads version-pinned Debian distribution packages into an ignored directory if needed, verifies their SHA-256 against the HTTPS index and extracts without installing. Weston and the child communicate over one inherited local descriptor pair: no TCP port, listener or changes to system settings. Other machines with a desktop should use the first commands (without SW_DISPLAY). The wrapper is **not part of production**.

## What is actually rendered

- Genuine indexed 3D geometry, occluding beveled faces, split angular normals, and selected rounded surfaces. Stained glass samples the opaque scene with a bounded screen-space offset, depth-ordered near-opaque surface color and controlled edge reflections. The opaque environment, patterned shadow-side color, analytical neighbouring light spill/contact under the hero and arch-shaped reflection lobes are intentionally cheaper than tracing refraction. It is not physical multi-bounce optics. Glints and weld glow are local; no global bloom or achromatic noise.
- Individually named body joints and eight authored plates. A specific chest plate disappears into a shot, follows a ballistic arc in XY, hits the ledge via chord-swept slab collision (including high speed), pauses on contact, and returns to the socket only at completion. The other amber shard is a stationary world landmark, not another copy of the fired plate.
- A mantis wind-up and opposed claw strike, an offset camera cycle, separately moving distant architecture, a localized seam glow, and a deterministic 64-instance shatter. No rigid body per cosmetic chip.
- In the first render the petals were washed out, bands hung without support and the distant stair and cupolas floated. The second pass strengthened transmission in the window, lowered the contrast of the far stone, restored the pupil of the iris, thickened the platform lip, attached the brass fittings and put the stair on a structure. `evidence-raw/baseline/t006.png` is the unmodified early frame; see the verified native stills/clips for the later view. The distant lighting is painted procedurally; fine bubbles may disappear at small size; deep glass overlap is approximate because only the opaque scene is copied. The silhouette is more graphic and the interior less richly volumetric than the concept illustration.
- There is **no claim of Vega 7 frame rate**. The smoke tests on this worker ran through a software Vulkan implementation, not GPU hardware. `frames.csv` is the time between completed presentation callbacks in an uncapped Wayland session (VSync configured off; the compositor can still affect pacing). It is neither per-pass GPU time nor a handheld/desktop benchmark. 48 presented warm-up frames sample the whole score. The next 256 frames sample eight seconds of scripted motion at 32 poses/sec, separately categorized; no PNG readbacks in that measured span. The recorded clip runs the same clock at 24 poses/sec and performs synchronous PNG readbacks; it is **not** the timing source. `process.json` reports process peak RSS via wait4 (not “GPU memory”). The fixed output clock ensures that a slow machine does not skip impact and latch from the recording.
- Headless dummy verifies seven scene checks (8 socket topology, continuous hit on 1 mm sheet, time and location of impact, visual ownership mid-flight, immobile latch, restored plate vs. 64 nonpersistent fragments). It cannot verify pixels. The gallery and recorded clip use rendering devices.

## Authoring costs in this version

1. **Move right support and keep the shot/fracture aligned:** set the one exported `right_support_offset` in the room inspector. The study recalculates both the landing geometry and the animation in that space. Moving just the platform mesh in an external DCC would break that alignment.
2. **Change a casting material:** edit one canonical swatch in the shared art source and run the relevant generator so the JSON/GLB stay paired; both test clients reload from disk. For optical response rather than color, edit one shader material family in this folder. The test loads raw GLBs at runtime to avoid a second copy: convenient for this comparison, slower to start and less editor-friendly than imported, compressed PackedScenes for production.
3. **Change the telegraph onset:** one `telegraph_start_seconds` field. Pose envelopes and physical collision remain independent; rerun the eight-second clip for contact review. The right elbow/forearm keys are shared between the animated test and snapshots, not hand-painted over still frames.
4. Production would benefit from imported PackedScenes and an inspector preview gizmo for the extent of the solid top; this experiment deliberately does not implement a room designer, hit damage, AI, save system or HUD.

## Exact production export template acquisition

For editor version 4.8.stable.official.6b1d9928d, on Linux x86_64:

```sh
python3 tools/get_linux_template.py "$HOME/.cache/glazier/godot-4.8"
"$HOME/.cache/glazier/godot-4.8/linux_release.x86_64" --version
sha256sum "$HOME/.cache/glazier/godot-4.8/linux_release.x86_64"
```

Reads only the needed ZIP member over HTTPS byte ranges from the official Godot builds release `https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz` (archive length 1,351,038,273). The central entry is `templates/linux_release.x86_64`, decompressed length 75,827,976 bytes, CRC32 3984460190; the extracted ELF SHA-256 is `b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535`. The extraction script checks all three. No install or package-manager changes; use the resulting file as the Linux export preset's custom release template. Only the script goes into Git.
