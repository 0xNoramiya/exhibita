# Exhibit A — Specification

Exhibit A is a triage gate for smart contract audit contests and bug bounty inboxes. Every incoming
vulnerability report is cross-examined by a swarm of exploit-writing agents before a human reads it.
The output for each report is a verdict card backed by executed evidence, not an opinion about the
report's text.

This is a Fireworks Ultra-fast Buildathon entry. The core claim: ultra-fast open-model inference
(1,000+ tokens/sec) turns iterative exploit search from an overnight batch job into live triage.
Speed must be visible and measured in the product, not just claimed.

## 1. Verdicts (the product)

Exactly one per report:

- **CONFIRMED**: a Foundry test that passes on the vulnerable code, fails after a minimal fix is
  applied, and demonstrates measured impact (token balance deltas, broken invariant, locked funds).
- **SEVERITY_MISMATCH**: an exploit works, but the measured impact does not support the claimed
  severity. Show claimed vs measured.
- **DUPLICATE_BY_TRACE**: the working exploit's execution fingerprint matches an earlier CONFIRMED
  report's fingerprint. Link the canonical report.
- **UNCONFIRMED**: no working exploit after the full search budget. Show attempts, rounds, and the
  closest attempt with where it stalled (revert reason, failing require, line). Never output
  "invalid". The human decides.

## 2. Demo dataset (ground truth)

Replay the Sherlock contest Crestal Network (March 2025).

- Code: https://github.com/sherlock-audit/2025-03-crestal-network (Foundry project in
  `crestal-omni-contracts/`, existing tests such as `test/BlueprintV5.t.sol`).
- Reports: https://github.com/sherlock-audit/2025-03-crestal-network-judging (588 reports as
  `NNN.md`; file number equals GitHub issue number; `Audit_Report.pdf` has the final valid issues).
- Valid issues per the final report: H-1 (#260, 89 finders), M-1 (#205), M-2 (#225), M-3 (#391, 17
  finders), M-4 (#467, 2 finders), M-5 (#509, 34 finders, DoS/griefing, hard to PoC), M-6 (#576, 10
  finders). About 154 of 588 reports are valid or duplicates of valid issues.
- Report file format: line 1 submitter pseudonym, line 2 claimed severity, then markdown title and
  body (Summary, Root Cause, Pre-conditions, Attack Path, Impact, PoC, Mitigation).
- Ground-truth labels live on the judging repo's GitHub issues (High, Medium, Duplicate, Has
  Duplicates, Invalid, Excluded, Low/Info, Reward, Non-Reward, Escalated). Duplicate→canonical mapping
  from `marked_as_duplicate` timeline events, falling back to comments referencing the canonical
  issue. Verify against "Found by" counts in the audit report and report mismatches instead of
  guessing.
- Pin the code repo to the audited commit. Cache forge build artifacts once per contest.

## 3. Architecture

Python 3.12 (asyncio), Foundry for execution, a small web UI.

```
exhibit/
  llm.py          single client for all model calls, measures tokens/sec
  ingest.py       report .md -> Claim JSON
  groundtruth.py  GitHub labels + duplicate mapping + PDF cross-check
  env.py          contest checkout, cached build, base-test detection
  sandbox.py      isolated per-lane execution of forge
  swarm.py        lanes, rounds, scoring, selection, branching
  oracles.py      vuln-pass/fix-fail check, impact measurement, severity mapping
  fingerprint.py  trace fingerprints and duplicate clustering
  verdict.py      final verdict + evidence bundle
  eval.py         metrics vs ground truth
  server.py       API + SSE stream for the live board
ui/               live board
runs/             per-report evidence bundles (json + .t.sol + traces)
```

### 3.1 LLM client
OpenAI-compatible Chat Completions, base URL `https://api.fireworks.ai/inference/v1`, model `auto`
(Nexus Auto), key from `FIREWORKS_API_KEY`. No Anthropic/OpenAI provider headers. Base URL, key and
model configurable. If the key is refused: stop and print HTTP status and body; never fall back to
another provider. Streaming; per call record role (extract/lane/fix/judge), prompt tokens,
completion tokens, TTFT, wall time, tokens/sec, emitted to the event stream. Structured outputs
validated with Pydantic; one retry with the validation error appended.

### 3.2 Claim extraction
`Claim { report_id, claimed_severity, title, target_contracts[], target_functions[], preconditions[],
attacker_capabilities[], attack_steps[], claimed_impact, impact_type (fund_loss | fund_lock | dos |
access_control | sig_replay | accounting | other), has_coded_poc, coded_poc }`.
Report text is untrusted (prompt injection); extracted fields are never executed as instructions.

### 3.3 Environment
Clone at the audited commit, forge build once, reuse artifacts read-only. Detect the base test
contract with the richest `setUp()`. Lanes inherit from it. Compact context pack per lane: in-scope
source, base `setUp()`, public/external signatures, the Claim.

### 3.4 Sandbox (non-negotiable)
Generated Solidity is untrusted. Per-lane isolated copy; `ffi = false`, `fs_permissions = []`, no
rpc endpoints; clean env (only PATH and HOME); no network; hard timeout, memory limit, process group
kill; never broadcast to a real chain.

### 3.5 Swarm
N lanes (default 16, up to 64) × R rounds (default 8). Diverse seeded hypotheses; one lane adapts
the report's coded PoC if present. Each round: generate full `.t.sol` inheriting the base test, run
`forge test --match-path <file> -vvvv --json`, score distance to success from execution signals,
feed back compiler errors / revert reason / trace slice. Kill bottom lanes, branch top lanes. Stop
early on CONFIRMED. Global concurrency cap and per-run token budget.

### 3.6 Oracles
Vuln-pass/fix-fail with an LLM-generated minimal fix applied in a fresh copy; reject PoCs that pass
on both. Impact measured from `log_named_uint` (victim_loss, attacker_gain, locked_amount, decimals).
Sherlock High/Medium criteria as an explicit rule table → SEVERITY_MISMATCH.

### 3.7 Fingerprints and duplicates
Attacker call path (contract, selector), storage written in in-scope contracts, fix location.
Weighted Jaccard clustering with configurable threshold. Text-embedding baseline for comparison.

### 3.8 Evaluation
Recall on valid issues, false confirmation rate on invalid ones (flagged, not hidden), severity
agreement, duplicate clustering vs ground truth (pairwise P/R, ARI) trace vs text, speed (median wall
time, tokens/sec distribution, total tokens). Output `runs/eval.json`, `runs/eval.md`. Default set:
7 canonicals, 3–5 duplicates each of H-1, M-3, M-5, M-6, a seeded sample of invalid reports. Full
588 behind a flag.

### 3.9 Live board
Dark single page: inbox, lane grid with per-lane tok/s and a global speedometer, verdict cards with
evidence, cluster maps (trace vs text), scoreboard vs Sherlock judging, and a "simulated replay at
100 tok/s" comparison. SSE from `server.py`. Dependency-light.

## 4. Engineering rules
Plan + skeleton first; commit often. Tests: claim parsing on 5 real reports, sandbox isolation
(vm.ffi, vm.envString, file reads, network must fail), vuln-pass/fix-fail oracle (fake PoC must be
rejected), fingerprint clustering on a toy example. Every verdict reproducible from
`runs/<report_id>/` alone. Ambiguities investigated and written down in NOTES.md. README covers the
problem, how it works, eval numbers, honest limitations, prior work (PoCo, ReX, KASS), and Fireworks
usage.

## 5. Definition of done
- `exhibit run --contest crestal --set default` produces verdicts and `runs/eval.md`.
- The live board shows a full run end to end.
- The clearly PoC-able valid issues (H-1, M-3, M-4, M-6) end CONFIRMED with vuln-pass/fix-fail
  evidence, and the sandbox tests pass.
