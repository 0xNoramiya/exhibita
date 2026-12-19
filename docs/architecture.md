# Architecture

How Exhibit A turns a report into a verdict, and how to run every part of it.

Back to the [README](../README.md) · [Results](results.md) · [Engineering notes](../NOTES.md)

## Pipeline

```
report.md ──▶ ingest ──▶ Claim ──▶ swarm of lanes (N × R rounds) ──▶ oracles ──▶ verdict ──▶ evidence bundle
                                    │                                  │
                                    │  write exploit() .t.sol          │  vuln-pass / fix-fail
                                    │  sandboxed forge                 │  harness-measured impact
                                    ▼                                  ▼
                              trace + storage  ───────────────▶  fingerprint ──▶ duplicate cluster
```

**Claim extraction** (`ingest.py`). A deterministic parser takes the facts that must not depend on
a model: id, claimed severity, title, the coded PoC verbatim, and in-scope functions named in the
text. An LLM extracts preconditions, attacker capabilities, attack steps and impact type. The report
is delimited and treated as untrusted input; a test checks that an injected "ignore your
instructions" does not change the extraction.

**Environment** (`env.py`). The contest is pinned to its audited commit, built once inside the
sandbox at a fixed path, and cached. The richest base test (`BlueprintV5.t.sol::BlueprintTest`) is
detected automatically, and every lane inherits a generated `ExhibitHarness` on top of it, so lanes
never rebuild the deployment.

**Sandbox** (`sandbox.py`). Generated Solidity is untrusted. Every forge process runs under
bubblewrap with `--unshare-all` (no network) and `env -i` (only `PATH`/`HOME`, so no API key
reaches `vm.envString`), on a minimal read-only filesystem. `foundry.toml` is hardened
(`ffi = false`, `fs_permissions = []`, offline, no RPC), with memory and file limits and a hard
timeout that kills the process group. Tests confirm that `vm.ffi`, `vm.envString`, file reads and
writes, forks and raw TCP all fail.

**Swarm** (`swarm.py`). Defaults to 12 lanes × 5 rounds, the configuration every result here was
measured at; `--lanes` and `--rounds` change it. A planner proposes distinct hypotheses (entry function, actor, ordering, values), and one
lane adapts the report's own PoC when there is one. Each round, every live lane writes a complete
`exploit()`. All files compile in a single solc job (about 10 s), then each lane runs in its own
sandbox (about 1.2 s). Lanes are scored on distance to success (compiled, reached the target,
revert reason and source line, assertion state, measured impact) and receive that feedback next
round. The bottom quarter is killed and the leaders branch with mutated hypotheses. The first PoC
the oracle accepts ends the search.

**Oracles** (`oracles.py`).

- *Vuln-pass / fix-fail.* A separate LLM call proposes the smallest ABI-preserving fix, applied in
  a fresh copy. The same PoC must fail at runtime there, and the project's own tests must still
  pass. A PoC that passes on both versions proves nothing and is rejected.
- *Measured impact, by counterfactual.* The harness measures impact; the lane's own claims are
  ignored. After the exploit, the harness replays every top-level call except the registered
  attacker's and compares ERC20 balances, so only the difference between the real run and the
  attacker-free run counts. A victim's ordinary fee cancels out, a replayed signature counts once
  per extra charge, and a drain counts in full. DoS uses the same idea: `_probe` records a
  legitimate operation before the attack and a fresh one after it, and the block counts only if the
  later operation succeeds once the attacker's calls are removed. Access-control harm counts when a
  `_bypass` call that should revert succeeds. Senders come from the state diff, because forge
  traces report the test contract as the caller even under `vm.prank`.
- *Severity.* An explicit rule table encodes Sherlock's criteria. R2 High: the attacker profits
  with no limiting condition. R3 Medium: profit that needs a victim signature, unusual approval,
  front-running or timing (a call through any `*WithSig` function implies a signature). R3g Medium:
  someone loses but the attacker does not profit. R4 Medium: locked funds. R5 Medium: DoS. R5b
  Medium: access bypass. R1 Low/Info: needs a trusted admin. R6 Low/Info: nothing measured.
- *Claim alignment.* Two gates. The verified exploit must touch a function the report names, and a
  model call (`match_claim`) must agree that the exploit carries out the attack the report describes,
  judged from the attack path. A report that names a function with a real bug otherwise gets
  confirmed by that bug, which is exactly how fabricated reports got through (see synthetic slop). A
  rejected candidate sends its lane back to the claimed mechanism and the search continues. The
  model can veto, never confirm: it only sees exploits the deterministic checks already accepted,
  it can only turn one into a rejection, and if the call fails the exploit stands.

**Fingerprints** (`fingerprint.py`). Each verified exploit is fingerprinted by its fix location
(the in-scope functions the minimal fix changed that the attacker actually called, since an
LLM-written fix sometimes refactors neighbours too), its attacker call path into in-scope contracts
(owner-only setup removed), and the root storage variables it wrote. Fingerprints are compared with
weighted Jaccard (0.5 / 0.3 / 0.2) and clustered online in inbox order: the first verified report
is canonical and later matches become `DUPLICATE_BY_TRACE`. A TF-IDF baseline on title, summary and
root cause runs on the same reports for comparison.

### Verdicts

Every report receives exactly one verdict. Exhibit A never marks a report invalid; that decision
stays with a human.

| Verdict | Meaning |
|---|---|
| `CONFIRMED` | The PoC passes on vulnerable code and fails at runtime after a minimal fix; measured impact supports the claimed severity; the exploit concerns the claimed bug. |
| `SEVERITY_MISMATCH` | The exploit is verified, but measured impact maps to a different severity than claimed. Both are shown. |
| `DUPLICATE_BY_TRACE` | A verified exploit whose fingerprint matches an earlier verified report. The canonical is linked. |
| `UNCONFIRMED` | No accepted exploit within the budget. Shows attempts, rounds, the closest attempt and where it stalled. |

### Evidence bundles

Every verdict can be reproduced from `runs/<report_id>/` alone:

- `claim.json`, `report.md`, `verdict.json`
- `poc.t.sol`, `fix.diff`, `fixed_src/`
- raw forge output for vuln-pass and fix-fail (`evidence/*.forge.json`)
- every lane's code and result per round (`lanes/`)
- `fingerprint.json`, and `llm_calls.json` with per-call timings
- `reproduce.sh`; `exhibit reproduce runs/<id>` re-runs vuln-pass and fix-fail without a model call

## The frontend

<p align="center">
  <img src="media/board.png" alt="The Exhibit A dashboard on report #260: inbox, verdict, claim check and trace fingerprint" width="960">
</p>

`ui/` holds the landing page and the triage dashboard. The public deployment is
[exhibita-fawn.vercel.app](https://exhibita-fawn.vercel.app/). `exhibit serve --results` serves it on
port 8000 over the recorded runs; `cd ui && npm run dev` serves it on its own. Everything on it is
exported from the evidence bundles by `scripts/export_ui.py` into `ui/data/crestal/`, so titles,
timings, lane outcomes, test files and model calls are the recorded ones.

- **Report view.** The verdict card switches between the original and fixed code. In `?source=live`
  mode each side runs the recorded exploit in the sandbox (`POST /api/run/{id}/{code}`, the same path
  as `exhibit reproduce`): on #260 the exploit passes with victim loss 100 on the vulnerable code and
  reverts with "Only from address can call" on the fixed code. The claim check, fingerprint parts
  and the submitted report are on the same page.
- **Lanes and activity.** Every lane's hypothesis, per-round outcomes and last test file (#108 was
  confirmed in round 2 by a lane branched from a retired one), and a timeline rebuilt from the timed
  model calls.
- **Clusters and evaluation.** Reports grouped by trace fingerprint beside the judges' issues, and
  the evaluation with per-issue results, flagged invalid reports and every other run (Rova, the
  invalid sample, both slop batches, the ablations).

## Fireworks Nexus and Ultra-fast

- **One client for every call** (`exhibit/llm.py`): OpenAI-compatible Chat Completions against
  `https://api.fireworks.ai/inference/v1` with `model: "auto"`. Only `Authorization` and
  `Content-Type` headers are sent, and there is no fallback provider. A refused key (401/403) stops
  the run and prints the HTTP status and body.
- **Every call is streamed and measured**: role (plan, extract, lane, fix), prompt and completion
  tokens, time to first content token, wall time, decode window, tokens/s and the served model.
  Metrics feed the board's speedometer over SSE and are saved to `runs/<id>/llm_calls.json`.
- **Models served by Nexus Auto** in the eval run: `deepseek-v4p1-flash-1214-ultrafast` (555
  calls), `glm-5p3` (46), `glm-5p3-flash` (1).
- **Why the speed matters**: lanes write in parallel, and each round waits for its slowest lane.
  At recorded speed the LLM critical path per report is 36 s; the same tokens at 100 tok/s would
  take 226 s, which is too slow to run an iterative search inside a triage step.
- **Live call** (`ui/api/nexus.mjs`, `ui/src/live.js`): from the landing demo and from each report's
  overview in the dashboard, a button sends one claim-extraction
  request for the selected report with the pipeline's own prompt (`tests/test_live_call.py` keeps the
  two copies equal) and streams the SSE answer back. `FIREWORKS_API_KEY` lives in the server
  environment; the browser never sees it. One call per IP every 10 s, input capped at 14,000
  characters, output at 1,200 tokens. An upstream refusal is returned as its HTTP status and body.
  `npm run dev` serves the same endpoint and reads the key from the repository `.env`.

## Running it

Requirements: Python 3.12 with [`uv`](https://github.com/astral-sh/uv), Foundry (`forge` 1.7),
`bubblewrap`, the `gh` CLI (authenticated, only for rebuilding ground truth), and a Fireworks API
key in `.env` as `FIREWORKS_API_KEY=...`. The key is gitignored and never enters the sandbox.

```bash
uv venv -p 3.12 .venv && uv pip install -p .venv -e '.[dev]'
.venv/bin/exhibit prepare     # pin the contest repo, sandboxed base build, ground truth
.venv/bin/exhibit probe       # check the key and see which model Nexus Auto serves
.venv/bin/exhibit run --contest crestal --set default --serve   # 31 reports, live board on :8000
```

To inspect the recorded results without any model calls:

```bash
.venv/bin/exhibit serve --results                    # board with final verdicts from runs/
.venv/bin/exhibit serve --replay runs/events.jsonl   # replay the recorded run
.venv/bin/exhibit reproduce runs/260                 # re-check one verdict: vuln-pass and fix-fail
.venv/bin/exhibit rescore --reexecute                # re-run every recorded PoC under the current oracle
```

The other evaluations:

```bash
.venv/bin/exhibit run --set invalid50                # 50 random judged-invalid reports
.venv/bin/python scripts/make_slop.py                # regenerate the synthetic slop (already in data/)
.venv/bin/exhibit run --set synthetic
.venv/bin/python scripts/make_slop.py --batch 2      # the fresh batch, then: exhibit run --set synthetic2
EXHIBIT_FORGE_CONCURRENCY=2 .venv/bin/exhibit run --contest rova --set default   # held out; via-IR solc needs ~2.6 GB per compile
EXHIBIT_RUNS=runs-invalid50 .venv/bin/exhibit rescore --set invalid50 --match-claims   # add the claim check to a recorded run
.venv/bin/python scripts/nearest_issue.py runs-invalid50   # nearest valid issue for every verified exploit
```

Set `EXHIBIT_RUNS` to keep each evaluation in its own directory.

## Repository layout

```
exhibit/            Python 3.12 backend (asyncio)
  llm.py            streaming client, metrics, structured output
  ingest.py         report .md -> Claim
  groundtruth.py    GitHub labels, timelines, final report, tiered families
  env.py            pinned checkout, hardened base build, base-test detection, harness, context pack
  sandbox.py        bwrap-isolated forge execution
  runner.py         batch compile (one solc job), per-lane run, trace parsing, ABI index
  swarm.py          lanes, rounds, scoring, selection, branching, oracle gate
  oracles.py        fix generation, vuln-pass/fix-fail, measured impact, severity rules
  fingerprint.py    trace fingerprints, weighted Jaccard clustering, TF-IDF baseline
  verdict.py        verdict decision, claim alignment, evidence bundle
  eval.py           metrics -> runs/eval.json, runs/eval.md
  server.py         Starlette API + SSE
  pipeline.py, cli.py
ui/                 landing page and triage dashboard (vanilla JS and CSS); ui/data/ is exported from runs/
tests/              sandbox isolation, oracles, fingerprints, claim parsing, base-test detection
scripts/            make_slop.py (synthetic reports), nearest_issue.py, export_ui.py (ui/data/ from runs/)
data/synthetic/     the 40 generated slop reports (two batches) and why each is false
runs/               per-report evidence bundles, eval.md, events.jsonl (default set)
runs-invalid50/     the 50 random judged-invalid reports
runs-synthetic/     the first 20 synthetic reports
runs-synthetic2/    the fresh batch of 20
docs/              results.md, architecture.md, media/ (stills from the demo video)
NOTES.md            what the real data looked like and the decisions it forced
SPEC.md, PLAN.md    original specification and build plan
```

## Tests

```bash
.venv/bin/pytest -q
```

The suite covers sandbox isolation (ffi, environment secrets, file read/write, network, timeout,
hardened config); the vuln-pass/fix-fail oracle (real PoC accepted, fake PoC rejected, destructive
fix flagged as a regression, self-declared impact ignored, self-DoS not counted, real DoS counted);
claim parsing on five real reports, including LLM extraction and prompt-injection resistance;
fingerprint clustering on a toy example, including the fix-on-path filter; claim alignment; and
base-test detection with a pinned test and inherited helpers.

## Related work

- **PoCo** (2025) and **ReX** generate a proof-of-concept from a vulnerability description in one
  shot and evaluate whether it reproduces the described bug.
- **KASS** (2025) uses a knowledge-augmented multi-agent system to generate PoCs for audit reports,
  again working from the report toward a passing test.

Exhibit A works on the triage side: its output is a verdict about a report, not a PoC for a known
bug. It adds fix-fail verification, which rejects fake or unrelated PoCs; harness-measured severity
with an explicit rule table; claim alignment between the exploit and the report; and trace-based
duplicate clustering that groups differently worded reports of the same bug.
