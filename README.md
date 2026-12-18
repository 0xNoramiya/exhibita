<p align="center">
  <img src="docs/media/banner.png" alt="Exhibit A: reports are claims, we make them prove it" width="100%">
</p>

<p align="center">
  Executed-evidence triage for smart contract vulnerability reports.<br>
  <a href="#results">Results</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#limitations">Limitations</a> ·
  <a href="NOTES.md">Engineering notes</a>
</p>

---

Exhibit A is a triage gate for audit contests and bug bounty inboxes. Before a human reads a
report, a swarm of agents tries to write a working Foundry exploit for it against the real
contracts. A report is accepted only when its exploit passes on the vulnerable code, fails after a
minimal fix, and moves funds or breaks access in a way the harness can measure. Every verdict ships
with the evidence needed to re-run it without a model.

Built for the Fireworks Ultra-fast Buildathon on Fireworks Nexus (`model: auto`). With lanes
decoding at a median 897 tokens/s, a report reaches its verdict in about a minute and a half, which
puts exploit search inside the triage queue instead of an overnight batch.

<p align="center">
  <img src="docs/media/demo.gif" alt="Twelve lanes attack report #260 in parallel; the exploit is confirmed in 76.9 s, then fails on the fixed code" width="880">
  <br><sub>Report #260 on the live board: 12 lanes write exploits in parallel, one drains the victim in 76.9 s, and the same exploit fails on the patched code. Replayed from a recorded run.</sub>
</p>

## Results

Evaluated on the Sherlock Crestal Network contest (March 2025) against the final judging. The
default set has 31 reports: the 7 canonical valid issues, 16 hand-verified duplicates and 8
judged-invalid reports. Run with 12 lanes × up to 5 rounds per report, then re-executed under the
final harness with `exhibit rescore --reexecute`. Full table in [`runs/eval.md`](runs/eval.md).

| Metric | Result |
|---|---|
| Valid reports with a fix-fail-verified exploit | **21/23 (91%)** |
| ...of which `CONFIRMED` or `SEVERITY_MISMATCH` | 5 (the first of each cluster; the other 16 are `DUPLICATE_BY_TRACE` by design) |
| Severity agreement with the judges, on verified exploits | **21/21** (submitters' own claims: 12/23) |
| Duplicate clustering by exploit trace, pairwise P / R | **1.00 / 1.00** (ARI 1.00) |
| Duplicate clustering by report text (TF-IDF baseline) | 1.00 / 0.30 (ARI 0.41) |
| Judged-invalid reports with a verified exploit, flagged for review | 4/8 |
| Median time to verdict / to a verified exploit | 93 s / 88 s |
| LLM critical path per report, recorded vs. same tokens at 100 tok/s | 36 s vs. 226 s |
| Decode speed per call, p10 / p50 / p90 | 426 / 897 / 1,273 tok/s |
| Calls / provider-reported cost | 602 / $4.54 |

<p align="center">
  <img src="docs/media/clusters.png" alt="Trace clusters match the judges' issues: M-6, H-1, M-5, M-3, M-4, plus one flagged cluster of judged-invalid reports" width="760">
</p>

Per family, H-1 (5/5), M-3 (5/5), M-4 (1/1), M-5 (5/5) and M-6 (5/5) were verified with
fix-fail evidence. M-1 (#205) and M-2 (#225) ended `UNCONFIRMED`. Among valid reports, each trace
cluster is exactly one Sherlock issue; flagged invalid reports join the cluster of the code they
exercise.

| Canonical | Members |
|---|---|
| #96 | #96, #201, #278, #434, #485, #576 |
| #108 | #108, #149, #213, #446, #509 |
| #112 | #112, #268, #391, #420, #456 |
| #260 | #260, #277, #406, #442, #526, #580 |
| #467 | #467 |
| #538 | #538, #579 |

### Misses and flags

- **#205 (M-1, missed).** A hard-coded index 0 makes a user's second request overwrite the first.
  There is no attacker: the user harms themselves. The oracle only attributes impact to a
  registered attacker's calls (that is what stops ordinary fees from counting as losses), so this
  logic bug ends `UNCONFIRMED`. The bundle contains a PoC; it is not an attack.
- **#225 (M-2, missed).** The only passing PoCs relied on the trusted owner whitelisting a
  malicious token, which the oracle rejects. The real attack, front-running a signed agent creation
  with unsigned parameters, was not found within the budget.
- **#580 (judged invalid, flagged).** Describes the H-1 bug (`payWithERC20` drains approvals) and
  clusters with #260. Most likely a judging miss, not an oracle error.
- **#538, #579 (judged Low/Info, flagged).** `upgradeProject` lets anyone reset another user's
  project fields. The exploit and fix-fail are genuine, but Sherlock judged the impact Low. The rule
  table maps any access-control bypass to Medium, which M-6 requires, and cannot separate the two
  without measuring downstream harm.
- **#434 (judged invalid, flagged).** An NFT used once stays marked "used" after transfer, blocking
  the new owner. Reproducible, but Sherlock treated it as design. It clusters with #96 because the
  fix lands in the same function.

### Ground truth

The judging repository does not carry the labels a direct comparison needs: no issue has
High/Medium/Duplicate labels, there are no `marked_as_duplicate` events, and the final report's
"Found by" handles cannot be joined to the anonymous report pseudonyms. Ground truth is therefore
tiered (details in [NOTES.md](NOTES.md)). Gold labels are the 7 canonical source issues and the
`Invalid`-labelled reports. The 16 duplicates were each read and confirmed against the canonical
root cause. The 8 invalid reports are a seeded, hand-checked sample; #580 was included on purpose
as a false-confirmation probe.

## Quick start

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

## How it works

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

**Swarm** (`swarm.py`). Defaults to 16 lanes × 8 rounds, configurable up to 64 lanes; the eval used
12 × 5. A planner proposes distinct hypotheses (entry function, actor, ordering, values), and one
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
- *Claim alignment.* The verified exploit must touch a function the report names, so a lane that
  found some other real bug cannot confirm an unrelated report.

**Fingerprints** (`fingerprint.py`). Each verified exploit is fingerprinted by its fix location
(the in-scope functions the minimal fix changed), its attacker call path into in-scope contracts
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

## Fireworks Nexus and Ultra-fast

<p align="center">
  <img src="docs/media/speed.gif" alt="The recorded exploit stream finishes in 4.4 s; the same tokens at 100 tok/s take 24 s" width="760">
  <br><sub>The exploit for #260 as recorded (4.4 s) next to the same 2,017 tokens replayed at 100 tok/s.</sub>
</p>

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

## Limitations

- **`UNCONFIRMED` is not proof of safety.** It means no working exploit was found within the
  budget. Economic, oracle-dependent and gas-related bugs often end there, as do logic bugs with no
  attacker, such as M-1.
- **The oracle sees only what it measures.** Fund impact is the ERC20 balance difference between
  the real run and an attacker-free replay; DoS is a legitimate operation that fails only with the
  attacker's calls; access harm is a forbidden call that succeeds. Non-ERC20 value, off-chain
  effects and lost protocol revenue are invisible. Calls from attacker-deployed contracts are
  skipped in the replay only when nested, so an exploit that routes through a helper contract
  called by the test itself would be under-attributed.
- **Access-control severity is coarse.** R5b maps any successful forbidden call to Medium: right for
  M-6, wrong for the `upgradeProject` family Sherlock judged Low.
- **Claim alignment is lexical.** It checks that the exploit touches a function the report names. A
  report that names many functions can be confirmed by an exploit that hits a different one.
- **Duplicate ground truth is partial.** GitHub has no duplicate mapping for this contest. The
  default set uses hand-verified labels; the silver regex families apply only to the optional
  full-594 run.
- **The fix is LLM-generated.** It must preserve the ABI and pass the project's own tests, but
  "minimal" is a prompt instruction, not a proof.
- **Throughput is per call.** Nexus Auto routes each call, and the reported tok/s is decode speed
  measured from the stream, not an end-to-end benchmark.
- **Invalid reports are expensive.** They exhaust their full search budget and account for most of
  the tokens in the default run.

## Related work

- **PoCo** (2025) and **ReX** generate a proof-of-concept from a vulnerability description in one
  shot and evaluate whether it reproduces the described bug.
- **KASS** (2025) uses a knowledge-augmented multi-agent system to generate PoCs for audit reports,
  again working from the report toward a passing test.

Exhibit A works on the triage side: its output is a verdict about a report, not a PoC for a known
bug. It adds fix-fail verification, which rejects fake or unrelated PoCs; harness-measured severity
with an explicit rule table; claim alignment between the exploit and the report; and trace-based
duplicate clustering that groups differently worded reports of the same bug.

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
ui/                 live board (vanilla JS and CSS, no build step)
tests/              sandbox isolation, oracles, fingerprints, claim parsing
runs/               per-report evidence bundles, eval.md, events.jsonl
docs/media/         README images, cut from the launch film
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
fingerprint clustering on a toy example; and claim alignment.
