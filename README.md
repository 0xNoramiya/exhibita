# Exhibit A

Exhibit A is a triage gate for smart contract audit contests and bug bounty inboxes. Before a
human reads a vulnerability report, a swarm of agents tries to write a working exploit for it. Each
report ends with a verdict card backed by a Foundry test that passes on the vulnerable code, fails
after a minimal fix, and logs the impact it measured.

Built for the Fireworks Ultra-fast Buildathon. Exploit search used to be something you ran
overnight. With the model streaming at a median 897 tokens/s, a report gets its verdict in about
a minute and a half, which is fast enough to sit in the triage queue itself.

```
exhibit prepare                                   # pin repo, sandboxed base build, ground truth
exhibit probe                                     # check key, see which model Nexus Auto serves
exhibit run --contest crestal --set default      # 31 reports -> runs/<id>/ + runs/eval.md
exhibit run --contest crestal --set default --serve   # same, with the live board on :8000
exhibit serve --replay runs/events.jsonl          # replay a recorded run
exhibit reproduce runs/260                        # re-check a verdict from its bundle, no model calls
exhibit rescore --reexecute                       # re-run every recorded PoC + fix-fail under the current oracle
```

## The problem

Audit contests and bounty programs get far more reports than anyone can read carefully. The
Crestal Network contest on Sherlock (March 2025) received **594 reports**. The final judging found
**7 valid issues** (H-1, M-1..M-6); 152 reports were one of those 7 or a duplicate of one, and the
other 442 were invalid or low. Most claimed High (304) or Medium (286), many were written with
LLMs, and the valid ones describe the same handful of bugs in different words. Triagers spend their
time reading prose to answer three questions that running code can answer:

1. Is there a working exploit at all?
2. What does it actually do when executed (measured impact, not claimed impact)?
3. Is this the same bug as an earlier report, even though the wording is completely different?

Exhibit A runs the code and hands the human a verdict card.

## How Exhibit A works

```
report.md ──▶ ingest ──▶ Claim ──▶ swarm of lanes (N x R rounds) ──▶ oracles ──▶ verdict ──▶ evidence bundle
                                    │                                  │
                                    │  write exploit() .t.sol          │  vuln-pass / fix-fail
                                    │  sandboxed forge                 │  harness-measured impact
                                    ▼                                  ▼
                              trace + storage  ───────────────▶  fingerprint ──▶ duplicate cluster
```

- **Claim extraction** (`ingest.py`): a deterministic parser for facts that must not depend on a
  model (id, claimed severity, title, coded PoC verbatim, in-scope functions named in the text) plus
  an LLM extraction of preconditions, attacker capabilities, attack steps, impact type. The report is
  delimited and explicitly treated as untrusted data; an injected "ignore your instructions" in a
  report does not change the extraction (tested).
- **Environment** (`env.py`): the contest is pinned to its audited commit, built once inside the
  sandbox at a fixed path, and cached. The richest base test (`BlueprintV5.t.sol::BlueprintTest`) is
  detected automatically and every lane inherits a generated harness (`ExhibitHarness`) on top of it,
  so lanes never rebuild deployment.
- **Sandbox** (`sandbox.py`): generated Solidity is untrusted. Every forge process runs under
  bubblewrap with `--unshare-all` (no network), `env -i` (only PATH/HOME; no API keys reach
  `vm.envString`), a minimal read-only filesystem, hardened `foundry.toml` (`ffi = false`,
  `fs_permissions = []`, offline, no RPC), memory/file limits and a hard timeout that kills the
  process group. The sandbox tests prove `vm.ffi`, `vm.envString`, file reads/writes, forks and raw
  TCP all fail.
- **Swarm** (`swarm.py`): default 16 lanes × 8 rounds (configurable up to 64 lanes; the eval run used 12 × 5). A planner proposes
  diverse hypotheses (entry function, actor, ordering, values); one lane adapts the report's coded
  PoC when there is one. Each round every live lane writes a complete `exploit()`; all files are
  compiled together in one solc job (≈10 s) and each lane runs in its own sandbox (≈1.2 s).
  Lanes are scored by distance to success from execution signals (compiled, reached target, revert
  reason + source line, assertion state, measured impact) and get that feedback next round. The
  bottom quarter is killed and leaders are branched with mutated hypotheses. The first PoC accepted
  by the oracle stops the search.
- **Oracles** (`oracles.py`):
  - *vuln-pass / fix-fail*: a separate LLM call proposes the smallest ABI-preserving fix; it is
    applied in a fresh copy; the same PoC must **fail at runtime** there and the project's own tests
    must still pass. PoCs that pass on both are rejected as proving nothing.
  - *measured impact, by counterfactual*: impact is measured by the harness, never taken from the
    lane. The harness snapshots state when the first party is registered. After the exploit it
    replays every top-level call **except the registered attacker's** and compares ERC20 balances:
    only the difference between the real run and the attacker-free run counts. A victim's ordinary
    fee therefore cancels out, a replayed signature counts once per extra charge, and a drain counts
    in full. DoS uses the same idea: `_probe` records a legitimate operation before the attack and a
    fresh one after it. The block counts only if the after-operation succeeds when the attacker's
    calls are removed from a replay that starts at the first probe. A repeat of the same call by the
    same sender never counts. Access-control harm counts when a `_bypass` call that should revert
    succeeds. Senders come from the state diff, because forge traces report the test contract as
    caller even under `vm.prank`.
  - *severity*: an explicit rule table encodes Sherlock's criteria. R2 High: the attacker profits,
    with no limiting condition. R3 Medium: profit that needs a victim signature, unusual approval,
    front-running or timing; signatures are inferred whenever the exploit goes through a `*WithSig`
    function. R3g Medium: someone loses but the attacker does not profit (griefing, overcharge).
    R4 Medium: locked funds. R5 Medium: DoS. R5b Medium: access bypass. R1 Low/Info: needs a trusted
    admin. R6 Low/Info: nothing measured. PoCs that need the trusted owner to misbehave are rejected
    as candidates. Measured severity is compared with the claimed one → `SEVERITY_MISMATCH`.
  - *claim alignment*: the verified exploit must touch a function the report names; otherwise a lane
    that wandered off and found some other real bug cannot "confirm" the report.
- **Fingerprints** (`fingerprint.py`): fix location (the in-scope functions the minimal fix changed)
  + attacker call path into in-scope contracts (owner-only setup calls removed) + root storage
  variables written. Weighted Jaccard (0.5 / 0.3 / 0.2), online clustering in inbox order → the first
  verified report is canonical, later matches are `DUPLICATE_BY_TRACE`. A TF-IDF cosine baseline on
  title + summary + root cause is computed on the same reports for comparison.
- **Verdicts** (`verdict.py`): exactly one of `CONFIRMED`, `SEVERITY_MISMATCH`,
  `DUPLICATE_BY_TRACE`, `UNCONFIRMED` (with attempts, rounds and the closest attempt's stall point).
  Never "invalid": a human decides.

### Verdicts

| Verdict | Meaning |
|---|---|
| `CONFIRMED` | PoC passes on vulnerable code, fails at runtime after a minimal fix, measured impact supports the claimed severity, exploit is about the claimed bug |
| `SEVERITY_MISMATCH` | the exploit is verified, but measured impact maps to a different severity than claimed (claimed vs measured shown) |
| `DUPLICATE_BY_TRACE` | verified exploit whose fingerprint matches an earlier verified report's fingerprint (canonical linked) |
| `UNCONFIRMED` | no accepted exploit within the budget; shows attempts, rounds, closest attempt and where it stalled |

### Evidence bundles

Every verdict is reproducible from `runs/<report_id>/` alone: `claim.json`, `report.md`,
`verdict.json`, `poc.t.sol`, `fix.diff`, `fixed_src/`, raw forge outputs for vuln-pass and fix-fail
(`evidence/*.forge.json`), every lane's code and result per round (`lanes/`), `fingerprint.json`,
`llm_calls.json` with per-call timings, and `reproduce.sh` (`exhibit reproduce runs/<id>` re-runs
vuln-pass and fix-fail without any model call).

## Evaluation against the real Sherlock judging

Ground truth is tiered because the judging repo does not carry the labels the spec expected: no
issue has High/Medium/Duplicate/Reward labels, there are zero `marked_as_duplicate` events, and the
final report's "Found by" handles cannot be joined to the anonymous report pseudonyms (details in
NOTES.md). Gold labels are the 7 canonical source issues, the `Invalid`-labelled / `invalid/` reports,
and any GitHub duplicate link (none exist here). The default eval set is the 7 canonicals, 16
hand-verified duplicates (4 each of H-1, M-3, M-5, M-6, each read and confirmed against the
canonical root cause), and 8 invalid reports (a seeded sample, hand-checked; one of them, #580,
describes the H-1 bug while judged invalid, as a deliberate false-confirmation probe).

### Results (default set, 31 reports)

Run with 12 lanes × up to 5 rounds per report, `reasoning_effort=low` for lanes, then
`exhibit rescore --reexecute`: every recorded PoC and its fix-fail check was re-executed under the
final harness (no model calls), so all verdicts rest on the same oracle. Full table: `runs/eval.md`.

| Metric | Result |
|---|---|
| Valid reports with a fix-fail-verified exploit (any verified verdict) | **21/23 (91%)** |
| Valid reports that are CONFIRMED or SEVERITY_MISMATCH (first of their cluster) | 5/23; the other 16 verified ones are DUPLICATE_BY_TRACE by design |
| Severity agreement with the final judging (verified exploits) | **21/21**; submitters' own claims agreed 12/23 |
| Duplicate clustering, trace fingerprints (pairwise P / R, ARI) | **1.00 / 1.00, ARI 1.00** on 21 verified reports |
| Duplicate clustering, TF-IDF text baseline on the same reports | 1.00 / 0.30, ARI 0.41 |
| Judged-invalid reports with a verified exploit (flagged for review) | 4/8: #434, #538, #579, #580 (see below) |
| Median wall time to verdict / to a verified exploit | 93 s / 88 s |
| Same tokens at a simulated 100 tok/s (critical path) | 284 s / 274 s |
| LLM critical path per report, recorded vs 100 tok/s | 36 s vs 226 s |
| Decode speed per call (p10 / p50 / p90 / max) | 426 / 897 / 1273 / 1715 tok/s |
| Tokens | 6,356,449 prompt (4,859,097 cache reads) + 3,285,246 completion in 602 calls |
| Provider-reported cost | $4.54 (511/602 calls reported a cost) |
| Models served by Nexus Auto | `deepseek-v4p1-flash-1214-ultrafast` (555), `glm-5p3` (46), `glm-5p3-flash` (1) |

Per family: H-1 5/5, M-3 5/5, M-4 1/1, M-5 5/5, M-6 5/5 verified with fix-fail evidence;
M-1 (#205) and M-2 (#225) ended UNCONFIRMED.

Trace clusters (among valid reports every cluster is exactly one Sherlock family; the flagged invalid
reports join the cluster of the code they exercise):
- canonical #96: #96, #201, #278, #434, #485, #576
- canonical #108: #108, #149, #213, #446, #509
- canonical #112: #112, #268, #391, #420, #456
- canonical #260: #260, #277, #406, #442, #526, #580
- canonical #467: #467
- canonical #538: #538, #579

**What the misses and flags are:**

- **#205 (M-1, missed)**: hard-coded index 0 makes a user's second request overwrite the first. There
  is no attacker; the user harms themselves by using the protocol. The oracle attributes impact only
  to a registered attacker's calls (that is what stops normal fees from counting as losses), so this
  logic bug ends UNCONFIRMED. A PoC exists in the bundle; it just isn't an attack.
- **#225 (M-2, missed)**: the only "verified" PoCs relied on the trusted owner whitelisting a malicious
  token, which the oracle rejects. The real attack (front-running a signed agent creation with
  unsigned parameters) was not found within the budget.
- **#580 (judged invalid, flagged)** describes exactly the H-1 bug (`payWithERC20` drains approvals)
  and clusters with #260. I read this as a judging miss, not an oracle error.
- **#538, #579 (judged Low/Info, flagged)**: `upgradeProject` really lets anyone reset another
  user's project fields; the exploit and fix-fail are genuine, but Sherlock judged the impact Low.
  The rule table maps any access-control bypass to Medium (it has to, to get M-6 right) and cannot
  tell the two apart without measuring downstream harm.
- **#434 (judged invalid, flagged)**: an NFT used once stays marked "used" after transfer, blocking the
  new owner. Real, reproducible behaviour; Sherlock treated it as design. It clustered with the
  whitelist family (#96) because the fix lands in the same function.

## Limitations

- **UNCONFIRMED is not "invalid".** No working exploit after the budget means exactly that.
  Economic, oracle-dependent and gas-related bugs often end UNCONFIRMED, and so do logic bugs with
  no attacker: impact is attributed only to a registered attacker's calls, which is what keeps
  ordinary fees from counting as losses, but it also means M-1 (a user's own second request
  overwrites the first) is missed. "No exploit found" is not proof of safety.
- **The oracle is only as strong as its measurements.** Fund impact is the difference in ERC20
  balances of registered addresses between the real run and an attacker-free replay; DoS is a fresh
  legitimate operation that succeeds without the attacker's calls and fails with them; access harm
  is a forbidden call that succeeds. Harm outside those three (non-ERC20 value, off-chain effects,
  "the protocol earns less") is invisible. The replay skips calls made by contracts the attacker
  deployed only when those calls are nested; an exploit that routes attacker actions through a
  helper contract called by the test itself would be under-attributed.
- **Severity of access-control bypasses is coarse.** R5b maps any forbidden call that succeeds to
  Medium. That is right for M-6 and wrong for the `upgradeProject` family Sherlock judged Low.
- **Claim alignment is lexical.** It checks that the exploit touches a function the report names. A
  report naming many functions can still be confirmed by an exploit that hits a different one of them.
- **Ground truth for duplicates is partial.** GitHub provides no duplicate mapping for this contest;
  the default set uses hand-verified labels, and the silver regex families are only used for the
  optional full-594 run. Recall numbers on the default set are therefore "on hand-verified labels".
- **The fix is LLM-generated.** It must keep the ABI and the project's own tests must still pass, but
  "minimal" is a prompt instruction, not a proof.
- **Nexus Auto routes per call.** The served model is recorded on every call; it was almost always
  `deepseek-v4p1-flash-1214-ultrafast` with occasional `glm-5p3`. Throughput figures are per-call
  decode speed from the stream, not an end-to-end benchmark.
- **Cost.** Invalid reports burn their full search budget. In the default run that is the bulk of
  the tokens.

## Prior work and how Exhibit A differs

- **PoCo** (2025) and **ReX** generate a proof-of-concept exploit from a vulnerability description,
  as a one-shot generation task, and evaluate whether the generated PoC reproduces the described bug.
- **KASS** (2025) builds a knowledge-augmented multi-agent system that generates PoCs for audit
  reports, again from the report toward a passing test.
- **Exhibit A sits on the triage side.** Its unit is a verdict about a report, not a PoC for a
  known bug. It adds: fix-fail verification (a PoC that also passes after the root cause is fixed is
  rejected, which is what kills fake or unrelated PoCs), harness-measured severity with an explicit
  rule table, claim-alignment between the verified exploit and the report, and trace-fingerprint
  duplicate clustering that collapses differently-worded reports of the same bug. The speed goes
  into a parallel, iterative search with selection inside a triage step, not into generating one
  file.

## How Fireworks Nexus and Ultra-fast are used

- One client (`exhibit/llm.py`) for every model call: OpenAI-compatible Chat Completions against
  `https://api.fireworks.ai/inference/v1` with `model: "auto"` (Nexus Auto) and
  `FIREWORKS_API_KEY`. Only `Authorization` and `Content-Type` are sent; there are no Anthropic or
  OpenAI provider headers and no fallback provider. A refused key (401/403) stops the run and prints
  the HTTP status and body.
- Every call is streamed and measured: role (plan / extract / lane / fix), prompt and completion
  tokens, time to first content token, wall time, decode window, tokens/sec (reasoning + content),
  served model. These go to the SSE event stream (the board's speedometer and per-lane counters)
  and to `runs/<id>/llm_calls.json`.
- Ultra-fast is why the swarm fits inside a triage step. Lanes write in parallel and each call
  decodes at 426 to 1,273 tokens/s (p10 to p90) on `deepseek-v4p1-flash-1214-ultrafast`. The LLM
  critical path per report is 36 s recorded, against 226 s for the same tokens at 100 tok/s. The board's
  speed panel replays a recorded PoC generation at the real recorded timing next to a clearly
  labelled "simulated replay at 100 tok/s" with the same tokens, and the eval reports both the
  measured decode speed and the equivalent time at 100 tok/s.

## Repository layout

```
exhibit/            Python 3.12 backend (asyncio)
  llm.py            single streaming client, metrics, structured output
  ingest.py         report .md -> Claim
  groundtruth.py    GitHub labels + timelines + final report + tiered families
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
ui/                 live board (vanilla JS + CSS, no build step)
tests/              sandbox isolation, oracles, fingerprints, claim parsing
runs/               per-report evidence bundles + eval.md + events.jsonl
NOTES.md            what the real data looked like and every decision it forced
SPEC.md, PLAN.md
```

## Tests

```
.venv/bin/pytest -q
```

Covers: sandbox isolation (ffi, env secrets, file read/write, network, timeout, hardened config),
the vuln-pass/fix-fail oracle (real PoC accepted; fake PoC rejected; destructive fix flagged as
regression; self-declared impact not trusted; self-DoS not counted; real DoS counted), claim
parsing on five real reports plus LLM extraction and prompt-injection resistance, fingerprint
clustering on a toy example, and claim alignment.

## Reproducing

Requirements: Python 3.12 (`uv`), Foundry (`forge` 1.7), `bubblewrap`, `gh` (authenticated, only to
rebuild ground truth), a Fireworks API key in `.env` as `FIREWORKS_API_KEY=...` (gitignored, never
passed into the sandbox).

```
uv venv -p 3.12 .venv && uv pip install -p .venv -e '.[dev]'
.venv/bin/exhibit prepare
.venv/bin/exhibit run --set default --serve
```
