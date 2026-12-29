# Player controller

`controller.gd` runs the actual avatar simulation as a `RefCounted`, using the one authoritative 60 Hz session tick. It never writes inventory/health, reads a viewport, sees a scene transform or advances from wall-clock time. `pos` is feet in world metres, +Y up, and `box()` is the authoritative collision rectangle (width 0.62, height 1.48 or 1.06 for at most three protective panes). Grounded contact is allowed; overlapping body volume is not.

## Movement and shape

- Runs at 5.4 m/s, acceleration 54 m/s², brake 72 m/s²; light air correction 46, heavy 30. Vertical launch 8.6 m/s, gravity 24 m/s². Same-height held jump apex ~1.54 m regardless of pane count, nominal range at full run ~3.87 m. Actual route proofs use landing positions, not this nominal envelope.
- Jump buffer 6 ticks, coyote 5 ticks **after** leaving support. Releasing jump clamps upward speed to 3.8 m/s (not involuntary injury). S/drop permits temporary passage through a one-way shelf, never through an ordinary floor.
- Dash 9 ticks at 11.6 m/s, 34-tick cooldown, 6-tick dodge window; one air dash until grounded. Root decides whether an incoming hit is evaded; the ledger still owns damage/invulnerability.
- Swept AABB: the feet travel as a point against each Minkowski-expanded rectangle. Earliest overlap time determines normal; up to two orthogonal normal projections preserve tangential travel. No high-speed discrete teleport or stepping with collision inherited from art. A stationary axis exactly tangent to a boundary is not interior; seams remain smooth. One-way tops collide only with a descending foot swept over an overlapping horizontal range.
- `can_stand(at,mass,solids)` is the preflight test before a capacity-increasing ledger transaction. Height only changes when expansion does not intersect solids; `resize_blocked` catches inconsistent calls. One-way surfaces are intentionally pass-through. Call `set_position(at,1)` after a committed flame transfer; it clears old blade/actions/velocity and uses the new immediate mass.
- Moving rectangles are passed separately, each `{id,rect,delta,one_way}` with **current** rectangle and change since the previous simulation tick. The preceding top contact is carried by a collision sweep. For a solid platform pushing into the standing avatar or sideways into a collision, `blocked_platform` and `blocked_platform_delta` tell the room the accepted motion. The world must commit that stopped displacement before presentation; this is not a crush/damage rule. A one-way platform may pass through if obstructed.

## Attack and hook boundary

Commands `aim` (nonzero direction), `attack_pressed` edge and `attack_held` remain distinct. The controller remembers aim and locks it once for each stroke; read `attack_aim` for the animation during that stroke. A tap queues for 6 ticks to allow near-recovery inputs. Short attack begins on tick 0 and emits one `attack_hit` on tick 4; returns idle at tick 15. Hold, only if draw ability and >1 body pane, enters charge on tick 10, extended phase tick 13, requests up to two panes (never the last), then emits one extended hit at extended tick 5. Releasing the button, damage, evasion, hook interruption or max hold retract. The animation layer reads `attack_ticks`, `attack_reach`, hit edge and facing; damage logic consumes `melee_hits(actors,solids)` only on the edge. Hits are stable-ID sorted, restricted to directional strike volume and checked against nearer solid surfaces.

`blade_request` >0 is the controller's request for the ledger, not proof of available material; 0 means return reserved plates; -1 no edge. Call `cancel_extension()` if ledger denies draw. On the allowed extension edge, `hook_for({stable_id:position},solids)` selects a visible and aimed anchor within 4.8 m, resolving ties by stable ID. A successful ledger and room decision can start `begin_hook(anchor)`; the avatar follows a capped collision sweep and stops if that motion is obstructed, or if its blade retracts, without forcing a teleport. The anchor point ray may be clear when the **body** is not; do not infer completed pull merely from starting it. No movement or hook method can grant an ability or unlock a room.

## Verification

Run from the root (no display necessary; these execute the same shipping GDScript):

```sh
godot --headless --path . --script res://tests/player_controller_test.gd
godot --headless --path . --script res://tests/player_routes_test.gd
godot --headless --path . --script res://tests/player_routes_test.gd -- --all --all-masses
godot --headless --path . --script res://tests/player_routes_test.gd -- --all --all-masses --return
```

Unit run covers mass invariant jumps, cut height, floor seam, 3 cm walls and 2 cm ledge, rising head collision, exact coyote limit, buffer, low passage/retry resize, moving shelf and jam, side push, invulnerability, ordered hit occlusion, extension/retraction, hook pull and transfer cancellation. A seeded 4,500-tick input stress also checks same-build deterministic player position/velocity and absence of static body intersections.

The route test parses the authoritative world geometry (floorCount solids, remainder one-way). Beam search branches from previously simulated states; it never considers a geometric jump formula to be a completed jump. Every witness then runs from its legal room spawn (or named door on reverse) with only movement/jump/drop input on one new controller, no position writes/teleport, no dash, abilities or enemy bypass. Arrival is grounded and within ±.64 m horizontal and ±.18 m vertical of the declared door. A path may be physically possible but fail bounded search; that is reported as unproven, not impossible. Add `--json=/absolute/path.json` for exact input sequences, `--rooms=id1,id2` to isolate rooms. The solver does not simulate moving platforms, arena enemies, heat, supports, or gate transactions from the game session, so it only verifies static reachability and return paths, **not an entire campaign or human feel**.
