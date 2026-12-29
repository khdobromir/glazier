# Runtime UI

`GlazierUI` is a CanvasLayer with logical 1920×1080 presentation, scene-independent menus, settings, a rosette of body slots and active heat, room/hint, toast, map and credits. The current content is drawn with vector Godot primitives, label and panel themes; it is not embedded in background PNGs. Game rules and configuration persistence stay exclusively in the main runtime. The emitted `action(name,data)` routes decisions rather than applying gameplay side-effects. New game with a valid save and checkpoint recovery open explicit confirmations.

Public API follows `game/CONTRACT.md`, with `back()->bool` for cancel, settings keys music/effects/ambience/fullscreen/quality/shake/flashes/vsync, remap data `{action,device,...}` as passed to main. Keyboard, mouse and gamepad inputs can be remapped. D-pad and stick navigate the controls; A accepts, B backs out. The visible map uses only visited room locations; unvisited connected exits are shown with short dashed leads without naming the destination. Origin plates and installed supports can be marked over the explored graph. Mouse or D-pad selects explored room names; the map preserves +Y-up and only points towards adjacent unknown exits. Gameplay toasts do not overlay modal titles. Optional cue(name) connects UI feedback to GlazierAudio.event.

Tests (Godot Dummy backend; the true device output was unavailable in the test workspace):

```sh
godot --headless --audio-driver Dummy --resolution 1280x720 --script tests/audio_ui_runtime.gd
godot --headless --audio-driver Dummy --resolution 1920x1080 --script tests/audio_ui_runtime.gd
godot --headless --audio-driver Dummy --script tests/audio_ui_gamepad.gd
# This test instantiates actual game/main.tscn and writes test remaps/settings.
# Always give it an isolated data/config/cache directory.
tmp="$(mktemp -d)"
XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" \
  godot --headless --audio-driver Dummy --max-fps 100 --script tests/audio_ui_integration.gd
```

Tested panel bounds at both output sizes (project stretch retains 1920×1080 logical coordinates), actual gamepad input events, menu signals, body slot semantics, remap persistence in isolated root settings and music-bus mute routing. The real main scene was also rendered at native 1920×1080 via Wayland/lavapipe, verifying Russian menu labels, the HUD and corrected map/toast layout. Physical controller and audio device still require separate checks.
