# Build plan

Short and ordered; each step ends in a commit.

1. **Skeleton + config.** Package layout from SPEC.md, `exhibit` CLI entry point, config with env
   overrides (base URL, key, model, lanes, rounds, concurrency, token budget).
2. **Ground truth** (`groundtruth.py`). Pull every judging issue's labels via `gh api`, duplicate →
   canonical from `marked_as_duplicate` timeline events with comment fallback, cross-check group
   sizes against "Found by" in the final report. Write `cache/.../groundtruth.json` and mismatches
   into NOTES.md.
3. **Environment + sandbox** (`env.py`, `sandbox.py`). Pinned checkout, hardened `foundry.toml`,
   one sandboxed base build at the fixed path `/work/project` (forge's cache uses relative paths, so
   artifacts move between workspaces). bwrap: `--unshare-all` (no network), `env -i`, read-only
   project, writable `cache/` copy per lane, rlimits, timeout + process-group kill.
   Measured: a single new test file costs ~9 s of solc (it drags in the whole OZ graph), while
   executing against fresh artifacts costs ~1.2 s. So each round **batch-compiles all lanes' files in
   one solc job** (with per-file error attribution and a rebuild without the broken files), then
   runs every lane in its own sandbox.
4. **LLM client** (`llm.py`). Streaming OpenAI-compatible client against Fireworks `auto`; per-call
   metrics to the event bus; Pydantic-validated JSON with one repair retry; hard stop on auth errors.
5. **Ingest** (`ingest.py`). Deterministic header/section/PoC parse plus an LLM extraction to the
   Claim schema, with an explicit untrusted-input prompt.
6. **Oracles** (`oracles.py`). Impact log parsing, fix generation + fix-fail rerun, fake-PoC
   rejection, Sherlock severity rule table.
7. **Swarm** (`swarm.py`). Hypothesis seeding, round loop, distance-to-success scoring, selection
   and branching, early stop, token budget.
8. **Fingerprints** (`fingerprint.py`). Trace parsing (call path, SSTOREs via state diff), fix
   location, weighted Jaccard, threshold clustering; TF-IDF/embedding text baseline.
9. **Verdicts + evidence bundles** (`verdict.py`): everything to reproduce under `runs/<id>/`.
10. **Eval** (`eval.py`): metrics in `runs/eval.json` + `runs/eval.md`.
11. **Server + live board** (`server.py`, `ui/`): SSE event stream, replay mode, 100 tok/s simulation.
12. **Tests**: claim parsing (5 real reports), sandbox isolation, oracle (fake PoC rejected),
    fingerprint clustering toy example.
13. **Run the default set**, fix what breaks, write README with real numbers.
