# Body-of-glass conformance inputs

Run `python3 -B -m unittest discover -s experiments/core -v` from the repository root. Tests exercise an independent QA oracle, **not the production game**. The seed 40273 performs 1,000 full-body swaps and deliberately corrupts each resulting ledger. Snapshot comparisons use immutable identity keys, rather than a count of rows.

To audit a production debug capture, run `python3 -B experiments/core/audit.py trace.json`. A trace consists of an immutable `manifest` keyed by plate ID (each record has origin, mark, voice, glass), an `initial` post-commit state and a list of `steps`. A closed state has `tick,room,heat,abilities,plates`. Each plate has `tag,claim` and the payload from [the contract](../../design/core-contract.md). A step has `op, after`; observed operation types are tested in `test_audit.py`. `snapshot` checks the resulting invariants but does not check the action itself. Progression flags and other optional keys can be included and will be checked in whole-world rollback comparisons. This external capture format does not constrain the on-disk encoding or install Python on the player's machine.

`sweep-vectors.json` contains exact segment time-of-impact examples and ordering cases for the *shipping* swept-contact implementation. A passing verifier or synthetic fixture is not a playthrough, a persistence crash test, or a measurement on Vega 7.

`save-vectors.json` lists twelve distinct durability/recovery fixtures for fault injection against the real writer. The expected behavior of torn/incompatible saves is data; these cases are not reported as executed until the actual engine path has been exercised.
