# Building the sound bank

The shipped Ogg/WAV assets are the release inputs; a player's machine needs **none** of these tools. Each stage runs from any current working directory. Examples below assume the repository root, offline inputs only.

- `score.py` is the actual score: five distinct cyclic regional forms, their compatible encounter counter-voices, six two-layer bosses, and the introduction/conclusion. Fixed chord voicings, meter sequences, silence and phrasing are editable here. A full music cycle is rendered, not synthesized live.
- `instruments.py` contains the original instruments (damped and rubbed resonant bodies, pitched woodwind, detuned bow, choir-like formants, organ registries, struck strings, water skin), mono-safe stereo placement, looping reflections and encoding.
- `foley.py` contains material and gesture models, room-specific sonic environments and stable plate voices. Each impact has its own excitation and decay profile rather than transposing one bell indiscriminately.
- `bank.py` writes the small runtime bank. All filenames and levels in it are relative to `assets/audio/`.
- `check.py` decodes the final media rather than inspecting intermediate PCM. It checks bank coverage, sample rate, stereo format, duration against the actual score, equality of both stems down to one frame, true-peak estimate at 4× oversampling, mono energy, waveform continuity at all loop boundaries, and a dense 24-second combat fixture in stereo/mono with music enabled/disabled. The fixture is **not** an in-engine playthrough.
- `verification.json` contains the results, exact file lengths and SHA-256 of all shipped audio. It is not read at runtime.

## Re-render or change one piece

Tested with Python 3.12.16, NumPy 2.3.5, SciPy 1.17.0, FFmpeg and ffprobe 7.1.6. A libvorbis-enabled FFmpeg is required. Random articulation is seeded per cue, independently of render order. Vorbis serial and metadata are fixed; decoder comparisons are the portable check if the codec/CPU changes. Rebuilding serially is enough.

```sh
export OPENBLAS_NUM_THREADS=1
python3 tools/audio/score.py
python3 tools/audio/foley.py
python3 tools/audio/bank.py
python3 tools/audio/check.py --report tools/audio/verification.json

# After editing a garden phrase or its counter-voice:
python3 tools/audio/score.py garden garden_encounter gardener

# Render an example battle montage for human or device listening (outside the repo).
python3 tools/audio/check.py --audition /tmp/glazier-battle-audition.wav
ffplay -autoexit /tmp/glazier-battle-audition.wav
```

All score and room releases wrap into the start of the loop. Reverb is an offline filtered/wrapped tap field; no shader, reverb tail or musical timing callback needs to update simulation. Stereo effects can still be placed in the sound field by the game. Origin signatures should be indexed by authored origin metadata, not salted language-runtime hashes.

## What was and wasn't auditioned

The decoded 124-file bank, a dense illustrative mix of the garden encounter, folded mono and a music-off mix were measured. The test workstation has no physical audio output or active listening device; analysis is not a claim that someone heard a complete game on headphones. Final device QA should hear the three-note plate in the opening and its return, switch off music around a boss warning, move a crack across the screen in both directions, spend time in silence in White Foundry, pause/restore the game during a throw, switch regions and exit/reload a boss. Check together with visual cues, not as a substitute for them.
