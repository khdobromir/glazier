# Body and save ownership

`GlazierLedger` owns one mutable tagged location for every immutable manifest plate. The room runtime owns enemies, floor/platform geometry and the actual consequences of contact. The session owns player position, input, progression, checkpoints and invoking the ledger methods in a fixed order. The view and audio layers only receive committed events and copied presentation records.

- `enter_room()` selects the local simulation; `settle_room()` moves unresolved flight/return/cargo to the departing room's collector, then unload it.
- `step()` receives authoritative body/solid/actor boxes and optional moving-platform records (`rect,delta` in metres). Outbound and return passes sweep across geometry; returns cannot pass a nearer solid. A cut hits a known authored wire and each target at most once per pass.
- Explicit pickup/exchange, gift, support release or heat transactions require a current eligible ID; a body/weapon slot is never shared. Warm joined supports reference their parent pane (e.g. `join:body.08:1`); loss of the parent drops the physical dependent panes, not copies. Cold supports do not expire. Room runtime decides whether a foe's limb touches an actual seam before invoking `pin_embedded()`.
- `body_view()`, `view(room)`, `snapshot()` return copies (including authored immutable origin, glyph and voice in presentation views). The persistent fixture may have a second authored view of the same ID. The save records exactly one position, not two.
- The versioned save envelope stores a content revision, digest of the complete payload, generation, resume and death-safe snapshots. Linux publishes only a validated staging file, retains the last valid backup, and flushes through coreutils `sync` with argument arrays rather than a shell. Parent session may set `snapshot_validator` for the extra room memory/progression checks. Save failure never silently resets the slot. New game after explicit consent uses `archive_slot()`, preserving the old files for manual recovery.

## Run the actual production checks

From the repository root, with the selected Godot 4.8 binary:

```bash
godot --headless --path . --script tests/core_runtime_test.gd -- /tmp/glazier-production-trace.json
python3 -B experiments/core/audit.py /tmp/glazier-production-trace.json
python3 -B -m unittest discover -s experiments/core -v
```

The first command exercises this shipping GDScript implementation against the real world manifest; in particular 1,000 seeded explicit full-body swaps are also independently audited by the second command. It launches six separate headless Godot processes and terminates each abnormally at a named publication boundary (including deliberately torn staging data), then loads from the parent process. Temporary save files have a distinct `/tmp/glazier-core-...` directory; there is no access to the user's slot. Test hooks are not accessible from ordinary gameplay.

Verified in the cloud on Godot 4.8-stable: **2,104 production checks, zero failures**; real observed swap trace independently conforms; 12 independent oracle tests pass. Tests include mirrored early gift, explicit late recall, same-ID restoration, invalid slots and dependency cycles, thin-wall and moving-box sweep, one hit per return pass, tall authored wire cut, connected support release, blocked transfer, last protective plate, damage cooldown, pre-conduct combat pin, fallback from torn and structurally corrupt primary, protection of incompatible/future schemas, failed staging write and actual process interruption. They do not prove whole campaign completion, target GPU performance, power-loss behavior of every possible filesystem, artistic quality or complete balance. Actual user-machine save performance remains to be measured.

## Cross-module regression

```bash
godot --headless --path . --script tests/core_session_regression.gd
```

This separate test suite uses the actual session/controller/world and runs ordinary tick commands after deliberately positioning minimal test fixtures. It is not a continuous playthrough. **64 checks, zero failures** in the cloud. Exercises simultaneous plate arrival and blade retraction in the actual 1.27 m low passage (body stops at 3 panes rather than invalid tall geometry); finite-stock recovery by movement with one protective pane and no local recall; thin-solid manual pickup occlusion; lethal enemy contact on the same tick as a valid door and shot command; source-side collector on room transition and reload; coherent low-mass flame transfer and durable rollback; malformed checksummed room memory, invalid progression/ending IDs, inconsistent unlock and mixed temporal safe/resume fallback; reference release of the session, writer and ledger. The save slot is isolated under a unique temporary directory.

New save validations are deliberately strict about known stable content keys and the ordering of safe/resume generations. Canonical plate ordering is identical before the first tick and after loading. Calls to `step` and `retract_blade` accept the controller's actual clearance mass cap; a rejected blade retraction leaves the existing plate locally recoverable. The old standalone test count remains valid after these additions.
