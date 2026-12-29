# Continuous campaign QA

Run `tools/run_campaign.sh` from the repository. Reports go to a new isolated directory under `artifacts/campaign`; the normal save slot is never used. Godot 4.8 headless. These tests invoke the production session's normal 60 Hz commands, not a graph flag injector. Only a separate movement-controller clone is searched for navigation candidates. All accepted navigation input is actually executed through the real campaign controller, collisions, ledger and room combat.

## Verified source run

- Garden first, both middle branches, optional Restorer, window ending, early/late signature and actual save-and-resume: **PASS** — 13,556 (225.93 simulated seconds), 36 distinct rooms, 52 entries, 0 deaths, 6 defeated bosses, 12 opened joints. Original gift ID `body.08` found unchanged at the late fixture.
- Tide first, both middle branches in the other order, no initial gift, lamp ending, no intermediate reload: **PASS** — 11,556 (192.60 simulated seconds), 34 distinct rooms, 47 entries, 0 deaths, 5 defeated bosses, 10 opened joints. Late alternate line about Ruta's own repair was actually emitted; no offered flag or signature event fabricated.
- Independent replay of tide-first action trace: **PASS**, exact equality of input frames, significant events, event counts, flags, ending, gift, room and postcredits state.
- Both completed all five actual abilities, each mandatory boss in two phases, performed the real mechanics for the encountered route challenges, then took the ordinary door back to the original hearth and saved at its furnace. Garden route additionally defeated Restorer in its two-phase encounter.

The simulated bot times are not estimates of a first human playthrough. This does not claim visitation or physical action coverage for all secret paths, nor rendering, GUI input, export or Vega 7 performance. A separate QA release can run the exact same controller/ledger with a test-only SceneTree main-loop; use `GLAZIER_QA_BINARY=/path/to/qa-binary tools/run_campaign.sh`. That is not equivalent to testing every normal game menu or keyboard event in the player-facing executable.

## Observed and corrected regressions during QA

- Postcredits arrival opened two door interactions over the initial furnace. The furnace is now a nearest-distance interaction candidate (with consistent presentation/dispatch). Both routes saved there through F without any scripted relocation.
- Lamp socket clearance under the old shelf was 1.02 m, narrower than the 1.06 m minimum collider. The socket now sits beyond the shelf, and the final G transfer succeeds physically.
- Planner itself was corrected to approach ledges, leap from the near side of a pit, remain on real one-way shelf bridges, aim shots from unobstructed shelf tops, and conserve/recover actual glass during ordinary corridor traversal/fights. No changes were made to the game to assist planner shortcuts.

## Source identity

SHA256 at the verified run:

- `design/world.json`: `76226cc72ca3c14a54a5c0cf6d71e3edf008db29dbecead0a4cc6db59e377594`
- `tests/campaign_runner.gd`: `9cd76d54b958c29c89b4e147422a3477cc2c076b6bfcc8d175b6c7757282f215`
- `game/session.gd`: `1a700d56757fe424214b4c17f9c22cf79fc0a048cb7a9cdf0615850b09c57455`
- `game/player/controller.gd`: `f68d757dc302003a5c297f968e801478c19cb983f42034cbbfd5a9130add29ad`
- `game/core/ledger.gd`: `f6a34e6749d12a3dafdd4a7b5c5a776ec455b1a656a22f765ea36f581bcc9cf5`
- `game/world/runtime.gd`: `b1a82e7f873e49e583ce4ba2550ae6ebbde6cb2f62100b6cd41850bde181e341`
- `game/world/encounters.gd`: `0148a14b4757b9e894f3d2f496932194b33ea730afa85e46a837710ccd4599f0`

## Pre-final exported QA release

At committed checkpoint `25f8602`, the official Linux release template exported the complete source from a clean Git archive with a **separate QA-only main loop**. The resulting standalone executable (no editor, no Godot SDK) ran both branch sessions and independent replay with exit 0. All three reports matched the source-run inputs, events, counts, flags, ending, gift, room and postcredits state exactly. This is a genuine release-template check of the game simulation, not a claim that the ordinary UI-driven executable was played end-to-end. One QA teardown warning was observed in the garden run (save/load instantiated a second session); test-only teardown was subsequently made explicit, pending release rerun.

## Optional mastery paths (52-room campaign)

`godot --headless --path . --script res://tests/campaign_mastery.gd -- --branch=tide --ending=lamp --continuous --no-gift --mastery=white.lantern,court.streetpress,garden.growth,tide.breakwater,choir.archive`

All five new optional rooms were subsequently exercised in one uninterrupted fresh-game route through the tide-first lamp ending. With the optional `--mastery-rewards` mode, each of the five upper unique `stock2` reward IDs was physically collected or explicitly exchanged and confirmed in the body view. The runner also visited each witness position, obtained the authored flags, opened each different actual return gate, returned via the existing lower Choir circuit and the normal hearth door, and saved at its furnace. **PASS**: 23,107 ticks (385.12 simulated seconds), 45 distinct rooms, 107 room entries, 24 actual joints, 0 deaths. This verifies the paths used, not every possible action in all 52 rooms.

## Final production checkpoint and exported QA

Production code/data revision: `45581ca720c408c2eb4f35beb0c6419878dc2e98`. The QA export of this exact revision completed both branch routes and independent replay with exit 0. Frames, significant events, input commands, progression flags, counts, ending and final hearth state exactly matched the earlier source/checkpoint traces.

The verbose QA release teardown identified the temporary warning as the normal main scene's intro music and menu-move sound starting immediately before the scripted SceneTree termination. No player, ledger, or chamber was among the leaked objects. A QA-only blank startup scene separates this test entry point from the normal scene/audio initialization; the actual game still uses its ordinary main scene.
