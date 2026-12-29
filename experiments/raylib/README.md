# The iris conservatory · comparative study B
A scoped renderer/animation experiment, not the playable game. C++20, raylib 5.5 pinned by archive digest, desktop OpenGL 3.3 shaders. The authoring source and portable GGM/GLB are in `assets/art`. No frame contains the visual reference.

## Reproduce

From the repository root, with CMake ≥3.24, a C/C++ toolchain, Python 3, OpenGL/GLFW build dependencies and the common generated art files:

```sh
cmake -S experiments/raylib -B build-study -DCMAKE_BUILD_TYPE=Release
cmake --build build-study --parallel 2
ctest --test-dir build-study --output-on-failure
python3 experiments/raylib/run.py --binary build-study/glazier-study
```

The SDL API is not used. By default raylib brings its own GLFW. On a headless Linux machine with GLFW 3.4 and OSMesa, configure with `-DUSE_EXTERNAL_GLFW=ON`, add `--headless` to the following invocations, and verify that the recorded GL renderer is what you intended. For offline builds, unpack the *pinned* raylib tarball and set `-DFETCHCONTENT_SOURCE_DIR_RAYLIB=/path/to/raylib`. No files are read from a previous game, users' home directories, or the network **at runtime**. The build obtains raylib if the source is uncached. Python's standard JSON parser derives the experiment's palette from the shared source at launch.

```sh
r=experiments/raylib/run.py; b=build-study/glazier-study
python3 "$r" --binary "$b" --mode capture --out artifacts/comparison/B
python3 "$r" --binary "$b" --mode bench --samples 128 --warmup 32 --out artifacts/comparison/B-bench
python3 "$r" --binary "$b" --mode record --rate 24 --size 1280x720 --out artifacts/comparison/B-frames
ffmpeg -framerate 24 -i artifacts/comparison/B-frames/frame-%04d.png -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart artifacts/comparison/greenhouse-B.mp4
```

Press Esc to exit the live preview. The 8 s stage is deterministic; only the interactive preview is wall-clock driven. All four PNGs and benchmark runs default to 1920×1080; clip size is independently selected. JPEG concepts, viewport mockups and images generated with a different renderer cannot stand in for these files.

## What's actually on screen

- An orthographic camera with 20 metres of horizontal view; static gallery, roof planes, modeled iris, glassblower's eight individual plates and jointed ruby mantis come from the same bytes as the other experiment. The distant stage moves at 62% of the camera's horizontal offset, foreground at 100%.
- Two offscreen color targets: restrained shaft/air field, then layered distant architecture; foreground samples the latter at an offset determined by mesh normals and authored thickness. Alpha-composited cast surfaces are depth-tested and sorted back-to-front after opaques. A metal band does not transmit the sampled background. Glass integrates the bulk color, a controlled normal ripple, narrow environment strips and sparse local bubbles. Lit iris petals, the fire inside the hero and right lip at the instant of welding provide local illumination, not fullscreen bloom.
- Actor poses rotate shoulders, wrists, head and segments about named pivots rather than translating a flat foreground picture. The torso lean precedes release; an early plate remains floating while a second leaves its body slot at 2.55 s and lights the right lip at 4 s. The foreclaw lifts before cutting; after the weld the second plate returns into the body. The fracture plume contains 64 *cosmetic* pieces, not 64 persistent player plates.
- FBO capture validates actual shader compilation and GPU-resource creation. Both tests and capture use the production timeline in this study. No simulated full-game collision system, hit damage, AI, controls, persistence or editor is claimed here.

## Quality review / authoring cost

Before the second material pass the iris read as a brown medallion and the cap looked like a uniform green strip. Direct illumination through tinted glass, separately lit petal materials, selectively brightened rounded lip, bead-scale bubbles, revised art profiles, supporting ribs and staircase produce the after frame. The silhouettes remain readable in thumbnail. We still **do not** attain the supplied illustration's fine photographic transmission, rich background depth or bounce lighting.

No raytracer or order-independent transparency is hidden in the budget. The foreground can refract the earlier depth cohort, not another foreground actor; crossing surfaces within a single coalesced material mesh can have incorrect internal ordering. Adjacent FBO samples are clamped at viewport borders. Fine subpixel ribs can shimmer, there is no temporal AA. The stage script demonstrates a prescribed anchor and recall path, not gameplay collision or a usable bridge. A game built on this study would need authorable colliders aligned with the glass.

| Requested change | Concrete edit / replay workflow |
| --- | --- |
| Move a load-bearing lip | Change the platform dimensions/translation in `assets/art/source/greenhouse.py`; regenerate the shared GGM/GLB; relaunch the native preview. The authored weld coordinate and any future gameplay colliders must follow separately. |
| Change material | Change the desired named swatch's material parameters in the authoring palette, regenerate then relaunch. Editing only `generated/materials.json` previews a color immediately on the next launch but will be overwritten by regeneration. |
| Retime foreclaw anticipation | Adjust time boundaries in `Frame::at`, rebuild the small executable, rerun preview/capture. Art need not be re-exported. No native keyframe inspector or scrub UI is provided. |

A campaign at this quality cannot cheaply use hardcoded room and boss transforms. The mandatory future cost over the experiment would be a proper authoring interface for room placements, colliders, camera, bindings and animation events, with readback from actual gameplay. Other strengths are precise pass ownership, a compact executable, low runtime dependency count and direct tuning of the glass.
