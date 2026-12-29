# The city as played

`world.json` is the editable and shipped content source, not a random level generator. Local coordinates in metres, +x right / +y up; positions named `at` are **feet on a surface**, not sprite centres. The cursor or mesh never determines collision. Space extends below the settled floor to catch missed jumps; the room's visible collector takes lost glass. The drawing is not a scale plan: `map` is a room badge coordinate. Hide undiscovered secret links and never draw the unrevealed network behind the map fog.

## Topology and stakes

- **Courts:** hearth → Ruta's bench → freightway → shutter lane → cut school → scale cup → collector → junction. First optional circuit: cut the old shutter latch from above to look back into the freightway. The basket seen from the bench becomes useful only from the *back* of the tide machine.
- **Garden:** threshold → nursery (weld) → seam bed → iris. The canopy route through the weaver and pollen falls back into the graft ward; the lower iris edge goes directly there. The herbarium pays off the nurse's earlier missing arm, with a shortcut if returning with draw.
- **Tide:** mouth → measure (draw) → moving trough → dry banks → anchor → lock. The laundry below is an optional loop, not a mandatory lore text. The counterweight unlocks the basket in the first region. Dew drain ↔ drip bridge joins the two middle routes without requiring the fork again.
- **Cathedral:** both branch bosses leave the two mechanisms of the confluence ready. Weld a step, draw to the dry lip. Obtain conduct; the lower floor route and high balcony route merge at the choir. A dusty register leads to the optional Restorer. Neither secret rooms nor that fight are prerequisites for the die.
- **White Crucible:** ash → safe wick training → tongs. The tongs retain a real *optional* upper flame socket; do not strip the player to one pane in three consecutive doors. Wick training and the homeward transfer remain compulsory. The return flue first appears to lead further into the works; it emerges *behind* Ruta's bellows. Opening this side and witnessing the original hearth is required before the measuring desk opens. Endgame: die → outer sill for consequences/credits → first hearth, all remaining secrets accessible.

## Runtime contract

Rooms are collision-first: `solids` are [left,bottom,width,height]; the first `floorCount` are full rectangles, subsequent rectangles are stable one-way tops. Use floor bottoms as written; some begin below zero. Door endpoints link bidirectionally with target room and exact opposite-side feet. Spawn with a short interact-release latch, not a free automatic bounce. For playability the two directions of a door can have different physical approaches. Enemy `at` is safe staging feet; hover offsets are an enemy's pose. Boss grants are kill/resolution events, **not buttons that award a win**. Checkpoints in boss rooms precede activation; retry a fresh arena from safe ground, not from under an active attack.

**IDs:** Content namespaces are explicit. For example, region `choir`, boss `choir`, and progression flag `choir` are distinct typed lookups (boss and flag intentionally match). Identifiers of placed stock, features, opponents, grants and links are stable and globally unique in their respective object sets. Never serialize an array index. The geometry scalar `floorCount` selects static collision surfaces; it is not content identity.

- `requires` is an AND of stable progression flags. Grants of kind `learn` need an authored learning interaction; `lever` a lever action; `witness` recognition in that room; `epilogue` the consequence scene. Permanent flags never consume a pane. A route joint is deliberately **not an F-to-unlock door because the ability was learned**. Its visible physical action opens a local latch. Cut a suspension in return flight; weld the lip and step on it; draw from a hook; conduct to embedded glass; transfer to a prepared pane; at a confluence weld, then draw. The B-side release affords retreat without committing new glass. Once a latch is set, dismantling the temporary support cannot permanently trap the player. Preserve joint state per save. Pure map filters never hit an opaque enemy.
- Assets and behavior look up `enemies[].id` or `bosses[].id`. Read, tell, counter and opening are different constraints, not four names for multiplying health. Paired singers count as a single authored encounter with two clearly separated bodies/targets. The hot spitter is first seen alone at the fork. Boss `answers` is at least two physically different responses, not a requirement to use a specific loadout.
- Every room has finite stock with immutable IDs. Donor voices and marks identify patterns; plate IDs, not matching visual marks, establish identity. Store the exact **first voluntarily offered ID** separately from the occupant of `ruta.bellows`. The two sides of the same fixture do not mint/clone a plate: replace/take/leave operate on one occupant. Mark (+ unique tint and voice) of the real occupant is presented on the moving cheek. Display the no-offer line for untouched, other-occupant line for a replacement, and an empty-fixture line if taken. Resolve NPC lines by current state (credits/boss/ability before initial). Talking never grants an ability by itself if its grant is elsewhere.
- Both finales use actions the player already knows. Only after the last-form opening does the committed weld at the hinge or transfer to a prepared lantern settle the outcome. At minimum mass provide the physical authored local stock; never require surrendering the last protection. Keep the final hinge reachable and don't require a particular unique item. Play the corresponding **in-engine** after-scene on the outer sill; credits lead back into the city, without rolling the world back before the encounter.

## Verification levels

Run from the root (Python 3, no dependencies):
```sh
python3 tools/validate_world.py
python3 tools/validate_world.py --route ferryman   # ordered targets, not a playthrough
```
The checker validates IDs and cross-references, physically supported authored points, material stock, challenge bindings, both branch orders, all main gates, optional/mandatory reachability, postcredits revisit and exhausted-stock **abstract** escape routes. Its graph treats a currently unlocked boss/action as possible; it cannot establish beatability, actual jump ranges, camera readability, accessibility, an honest 3–5 h duration, or that a rendered gate is bound to the right input. Those need the production controller and staged input recordings. In particular, do not report the graph's shortest route as a playthrough. Manual capture targets: greenhouse at full/one pane; first donation and the identical pane returned at full body; both branches in reverse orders; one boss at minimal mass; return from the Outer Sill.

### Production room checks (Godot 4.8, headless)

```sh
godot --headless --path . --script res://tests/world_parse.gd
godot --headless --path . --script res://tests/world_behavior.gd
godot --headless --path . --script res://tests/world_tactics.gd
godot --headless --path . --script res://tests/world_low_mass.gd
godot --headless --path . --script res://tests/world_combat_probe.gd
```

These cover 47 streamed rooms; 22 attack/recovery transitions; distinct two-phase bosses; closed, compound and reinstated joints; missed/committed return cuts; carrier drop, reflector side, grounded claw pin, siphon deflection and the actual reversed trough; an extra last-form route only when a recoverable player-owned pane is left behind. The low-clearance probe uses ordinary player motion on two actual optional apertures (1 pane fits, 8 panes must go up). They do not sample GPU time. The combat probe starts **independently at each authored arena checkpoint** with eight panes and the return cut. It compares rushing once then spamming the short hit in place against moving, throwing and retrieving. The first tuning allowed five stationary wins; bracing, finite exposes and actual post-action steps replaced that behavior without increasing HP. Require zero stationary wins and six mobile wins within the bounded probe; don't turn the bot's completion times into claimed human duration. `tests/campaign_runner.gd` is separate and runs the actual integrated session.

When integrating, keep `solids` and `one_ways` separate from `moving_platforms()`; include movable limbs and the die's material-derived second route as one-way supports, not extra decorative surfaces. Each authoritative plate carries a `voiceIndex` into the audio bank and a four-field `glyph` distinct across the entire baseline manifest. Region `audioKey` and boss ID are the audio-bank keys.
