# Runtime audio

`GlazierAudio` consumes committed event keys and the authored bank. Pairs use Godot's **AudioStreamSynchronized** instead of separate timers or independently seeking playback. The pressure track is instantiated at zero volume along with the base and faded in without restarting the pair. Two retiring/active decks each for music and ambience allow bounded crossfades. A room transition inside one region preserves playback. Quiet after a fracture/death is a ducked score, not a game timer. Application focus loss pauses both tracks (and clears stale effects); pause menus only attenuate music/air and permit UI feedback. Sixteen to eighteen simultaneous small effects are enough; voices prioritize telegraphs and critical events over decorative contacts.

The engine imports the Ogg/WAV assets and caches short PCM only when first used. There is also a raw loader for source-only testing before import. Export must include `design/world.json` and `assets/audio/bank.json` (non-resource files). Stable plate voices use world-origin `voiceIndex`. Optional `set_body_profile(body)` adjusts step and strike timbre subtly with the actual composition; persisted signature pitch remains invariant. Boss phase two raises the pressure stem and briefly ducks the score after the committed fracture event. All runtime levels are separate Music / Effects / Ambience buses; five panning sends feed a controlled WorldFX reflection; UI and signatures bypass those spatial effects. The master has a safety limiter. Player settings are linear 0–1 with true bus mute at zero.

On orderly application shutdown call `reset_session()` and allow one or two mixer frames before quitting; the process-wide Godot audio thread may retain the final playback reference when forcibly stopped with `--quit-after` before the next audio mix. It is not a continuing resource leak across room changes.

Verification (in project root, after Godot editor import; use a temporary XDG if needed):

```sh
godot --headless --audio-driver Dummy --max-fps 100 --script tests/audio_runtime.gd
```

This checks stream identity, pair lengths/loops, real engine **AudioEffectCapture** of a live pressure change, repeat suppression, origin voices, room/boss transitions, pause/voice filtering, focus pause/resume, mute isolation, one-shot ending and cleanup. It does not claim subjective listening in a real output device or final gameplay combat.

## First boss, real committed events

After generating a campaign report with `tools/run_campaign.sh`, replay the first boss portion:

```sh
tmp="$(mktemp -d)"
XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" \
  godot --headless --audio-driver Dummy --max-fps 120 --script tests/audio_gameplay_mix.gd -- \
  --trace=/path/to/campaign-report-containing-Collector-victory.json
```

This harness instantiates the actual main scene and replays its production session's ordinary movement/attack/interaction commands (one command per tick) through the real main event handler. It starts from a new game, not a loaded/injected boss state. Master PCM is captured by the engine's mix thread. The score is enabled for the first phase and muted after the phase change; effects and room ambience remain active. The recorded example defeated the Collector on tick 1891 with 5 warning cues, 11 enemy-hit edges, 5 player-hurt edges and all phases. The final mix has an estimated peak of −1 dBFS (the safety limiter was reached in dense bursts), −15.79 dBFS stereo RMS / −16.09 mono for phase one, and −17.19 dBFS stereo / −17.42 mono with music off. See `tools/audio/gameplay_mix.json`. This is a real simulation/audio-backend test, not a listening session, physical controller exercise or full export playtest.
