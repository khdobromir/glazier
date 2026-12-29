# Runtime audio

`GlazierAudio` consumes committed event keys and the authored bank. Pairs use Godot's **AudioStreamSynchronized** instead of separate timers or independently seeking playback. The pressure track is instantiated at zero volume along with the base and faded in without restarting the pair. Two retiring/active decks each for music and ambience allow bounded crossfades. A room transition inside one region preserves playback. Quiet after a fracture/death is a ducked score, not a game timer. Application focus loss pauses both tracks (and clears stale effects); pause menus only attenuate music/air and permit UI feedback. Sixteen to eighteen simultaneous small effects are enough; voices prioritize telegraphs and critical events over decorative contacts.

The engine imports the Ogg/WAV assets and caches short PCM only when first used. There is also a raw loader for source-only testing before import. Export must include `design/world.json` and `assets/audio/bank.json` (non-resource files). Stable plate voices use world-origin `voiceIndex`. All runtime levels are separate Music / Effects / Ambience buses; five panning sends feed a controlled WorldFX reflection; UI and signatures bypass those spatial effects. The master has a safety limiter. Player settings are linear 0–1 with true bus mute at zero.

On orderly application shutdown call `reset_session()` and allow one or two mixer frames before quitting; the process-wide Godot audio thread may retain the final playback reference when forcibly stopped with `--quit-after` before the next audio mix. It is not a continuing resource leak across room changes.

Verification (in project root, after Godot editor import; use a temporary XDG if needed):

```sh
godot --headless --audio-driver Dummy --max-fps 100 --script tests/audio_runtime.gd
```

This checks stream identity, pair lengths/loops, real engine **AudioEffectCapture** of a live pressure change, repeat suppression, origin voices, room/boss transitions, pause/voice filtering, focus pause/resume, mute isolation, one-shot ending and cleanup. It does not claim subjective listening in a real output device or final gameplay combat.
