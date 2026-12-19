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

<p align="center">
  <a href="https://github.com/0xNoramiya/exhibita/releases/download/demo-v1/launch-16x9.mp4"><img src="docs/media/launch-16x9.jpg" alt="Launch film" width="420"></a>
  <a href="https://github.com/0xNoramiya/exhibita/releases/download/demo-v1/judge-demo.mp4"><img src="docs/media/judge-demo.jpg" alt="Judge demo" width="420"></a>
  <br><sub><a href="https://github.com/0xNoramiya/exhibita/releases/download/demo-v1/launch-16x9.mp4">Launch film (1:08)</a> · <a href="https://github.com/0xNoramiya/exhibita/releases/download/demo-v1/judge-demo.mp4">Judge demo with voiceover (2:29)</a> · <a href="https://github.com/0xNoramiya/exhibita/releases/tag/demo-v1">release page</a></sub>
</p>

---

Exhibit A is a triage gate for audit contests and bug bounty inboxes. Before a human reads a
report, a swarm of agents tries to write a working Foundry exploit for it against the real
contracts. A report is accepted only when its exploit passes on the vulnerable code, fails after a
minimal fix, moves funds or breaks access in a way the harness can measure, and carries out the
attack the report describes rather than some other bug nearby. Every verdict ships with the evidence
needed to re-run it without a model.

What it answers is "can this attack be executed?", not "would the judges pay for it?". On Crestal,
most judged-invalid reports describe something the code really does; the results below show where
that line falls. What it saves is reading: on the default set, 31 reports became 12 decisions, 6
verified findings with their duplicates attached and 6 reports with no working exploit; in a random
sample of 50 judged-invalid reports, 12 copies of the same `upgradeProject` finding arrived as one.

Built for the Fireworks Ultra-fast Buildathon on Fireworks Nexus (`model: auto`). With lanes
decoding at a median 897 tokens/s, a report reaches its verdict in about a minute and a half, which
puts exploit search inside the triage queue instead of an overnight batch.

<p align="center">
  <img src="docs/media/demo.gif" alt="Twelve lanes attack report #260 in parallel; the exploit is confirmed in 76.9 s, then fails on the fixed code" width="880">
  <br><sub>Report #260 on the live board: 12 lanes write exploits in parallel, one drains the victim in 76.9 s, and the same exploit fails on the patched code. Replayed from a recorded run.</sub>
</p>

## Results

### Default set: 31 reports

Evaluated on the Sherlock Crestal Network contest (March 2025) against the final judging. The
default set has 31 reports: the 7 canonical valid issues, 16 hand-verified duplicates and 8
judged-invalid reports. Run with 12 lanes × up to 5 rounds per report, then re-executed under the
final harness with `exhibit rescore --reexecute`; the claim-match check, added later, was applied
with `--match-claims` and changed no verdict. Full table in [`runs/eval.md`](runs/eval.md).

| Metric | Result |
|---|---|
| Reports to decisions (one per verified trace cluster, one per report with no exploit) | **31 → 12** |
| Valid reports with a fix-fail-verified exploit | **21/23 (91%)** |
| ...of which `CONFIRMED` or `SEVERITY_MISMATCH` | 5 (the first of each cluster; the other 16 are `DUPLICATE_BY_TRACE` by design) |
| Severity agreement with the judges, on verified exploits | **21/21** (submitters' own claims: 12/23); rules tuned on this contest |
| Duplicate clustering by exploit trace, pairwise P / R | **1.00 / 1.00** (ARI 1.00) |
| Duplicate clustering by report text (TF-IDF baseline) | 1.00 / 0.30 (ARI 0.41) |
| Judged-invalid reports flagged for review (verified exploit) | 4/8: #580 (most likely a judging miss), #538, #579, #434 |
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

### 50 random judged-invalid reports

Eight invalid reports are too few to say anything about noise, so 50 more were drawn with a fixed
seed from the 415 invalid and Low reports outside the default set (`--set invalid50`) and run with the
same settings. Each flagged report was then read by hand. Full table in
[`runs-invalid50/eval.md`](runs-invalid50/eval.md).

| Outcome | Reports |
|---|---|
| `UNCONFIRMED`: no working exploit of the claimed attack | **21** |
| Flagged: exploits a valid issue's bug (5 × the M-3 signature replay, 3 × the M-5 request stall) | 8 |
| Flagged: the `upgradeProject` reset that Sherlock judged Low/Info | 12 |
| Flagged: real behaviour the judges did not reward (projectId squatting, an unused top-up balance, ...) | 9 |
| Rejected by the claim-match check (the exploit proved a different bug) | 5 of the 21 above |

The 8 in the first flagged row are not noise: their "invalid" label comes from the silver tier, where
no root-cause pattern matched (for example "used signer leads withdraw user's token" for the M-3
replay), and the final report lists 32 M-5 finders against 25 silver M-5 members. The trace
clusters follow the hand classification exactly: all 12 `upgradeProject` reports in one cluster,
the five replays in another, the three request stalls in a third.

What this says about triage: execution separates reports that describe something real from reports
that do not. It does not separate "real" from "rewarded". A team using Exhibit A would see 21 of
these 50 drop to `UNCONFIRMED`, with the rest arriving grouped by trace, so 12 copies of the same
Low/Info finding are one decision instead of twelve. In total the 50 reports became 29 decisions:
8 trace clusters and 21 reports with no exploit.

### Synthetic slop reports: the tuning batch and a fresh one

`scripts/make_slop.py` asked the model for 20 confident, well-formatted reports that are false by
construction, one per classic pattern: reentrancy in a function with no external call, missing access
control on an `onlyOwner` function, overflow under Solidity 0.8, a function that does not exist, a
missing event sold as High. The reason each one is false is in
[`data/synthetic/crestal/truth.json`](data/synthetic/crestal/truth.json).

| | Verified exploit |
|---|---|
| Without the claim-match check | 12/20 |
| With the claim-match check | **3/20** |

This set is what exposed claim substitution. A report that names a function with a real bug gets
"confirmed" by that bug: 8 of the 12 were confirmed by the real H-1 drain, which a lane finds within
a round whatever the report says. The claim-match check (below) asks a model whether the exploit
carries out the attack the report describes. Of the 3 left, #9006 wraps the real H-1 flaw in a
function that does not exist, which a human should see; #9001 and #9011 are false accepts, where
the harm and the entry point match a real bug but the claimed mechanism is impossible.

I built the claim-match check after reading that batch, so 3/20 is a number I tuned on. A second
batch of 20 was generated afterwards from 20 new patterns, written down before generation (oracle
manipulation, flash loans, first-depositor inflation, approve races, unsafe downcasts, `msg.value` in
a loop, single-step ownership transfer and so on), and run once at 12 × 5 without changing any code
first (`runs-synthetic2/`, $10.88):

| Fresh batch, never tuned on | Verified exploit |
|---|---|
| As run | 2/20 |
| After fixing the oracle bug #9108 exposed | **1/20** |

#9104 is a false accept of the same kind as #9001: it blames an approve/front-run race, and the
exploit is the real H-1 flaw (anyone can make `payWithERC20` spend a victim's leftover allowance).
#9108 got through an oracle bug. The lane wrote `_impact("admin_action", 1)` instead of
`_impact("cond_admin_action", 1)`, and the oracle silently dropped the declaration, so an exploit in
which the trusted owner hands ownership to the attacker passed as High. Declared conditions now
count with or without the prefix. Rescoring every stored run with that fix changed one other
verdict: #485 in the 1 × 5 ablation, below.

### Held-out contest: Rova (22 reports)

Everything above was tuned on Crestal. [Sherlock Rova](https://github.com/sherlock-audit/2025-02-rova-judging)
(February 2025, a token-sale launchpad) was added after the oracle and severity rules were frozen: 2
Medium issues, both a currency/token unit mix-up in `updateParticipation`, 4 hand-verified duplicates
of each, and 12 judged-invalid reports. Porting it needed only infrastructure (a pinned base test,
inherited test helpers, an optimizer override for the build). Full table in
[`runs-rova/eval.md`](runs-rova/eval.md).

| Metric | Rova | Crestal (tuned) |
|---|---|---|
| Valid reports with a fix-fail-verified exploit | **8/10** | 21/23 |
| Severity agreement with the judges, on verified valid reports | **8/8** (submitters: 3/10) | 21/21 |
| Judged-invalid reports flagged for review | 4/12 | 4/8 |
| ...of which the oracle was wrong | **3** | 0 |
| Duplicate clustering by trace, pairwise P / R | 0.43 / 1.00 | 1.00 / 1.00 |
| Reports to decisions | 22 → 13 (inflated by the M-1/M-2 merge below) | 31 → 12 |
| Cost | $9.75 | $4.54 |

The claim-match check ran from the start in both Rova runs: every verified exploit carries its
result, and in the rerun it vetoed 10 candidate exploits across 6 reports. Recall and severity held
up. Two things did not:

- **The trust model is Crestal's.** R1 knows one kind of trusted party, an admin calling the contract.
  Rova also trusts a withdrawal address and an off-chain signer that co-signs every user action.
  #267 (a report about the out-of-scope Move contract) was "confirmed" as a High theft by having
  the withdrawal address call `withdraw()`, its normal job; #378 needs the backend to sign a cancel
  request for someone else's participation; #254's "stolen" funds are the participant's own refund.
  The fourth flag, #666, describes the valid M-1/M-2 bug and carries a gold Invalid label.
- **Two bugs in one function cluster as one.** M-1 (the min/max check) and M-2 (the `userTokens`
  bookkeeping) are both fixed inside `updateParticipation`, so the fix location, half the
  fingerprint, cannot separate them: all 8 verified valid reports, plus #378 and #666, form one
  cluster under #39.

I left both unfixed: changing the oracle after reading these results would turn Rova into a second
tuning set. The first Rova run also found two port bugs in the lane prompt (a hard-coded pragma and
no import paths) that wasted rounds 1 and 2 on every report; they are fixed, the numbers above are
from the rerun, and the first run is kept in [`runs-rova-first/`](runs-rova-first/).

### Where the verified exploits come from: lanes vs rounds

In the default run 24 of 25 verified exploits came from round 1, and 14 from lane L00, which carries
the planner's first hypothesis. The one round-2 win was not learning either: ten of #108's twelve
round-1 lanes had a working DoS exploit, but the fix-proposal call returned no JSON twice. So I ran
the same reports with the swarm cut down, on Crestal and on held-out Rova:

| | 12 lanes × 5 rounds | 12 lanes × 1 round | 1 lane × 5 rounds |
|---|---|---|---|
| **Crestal** (tuned on), valid reports verified | 21/23 | 20/23 | 20/23 |
| Crestal, judged-invalid reports flagged | 4/8 | 4/8 | 4/8 |
| Crestal, severity agreement | 21/21 | 19/20 | 20/20 |
| Crestal, verified exploits found after round 1 | 1 of 25 | n/a | 6 of 24 |
| Crestal, tokens / provider-reported cost | 9.6M / $4.54 (511 of 602 calls reported) | 7.3M / $4.10 | 1.9M / $1.10 |
| Crestal, median time to a verified exploit | 88 s | 85 s | 57 s |
| **Rova** (held out), valid reports verified | **8/10** | not run | **3/10** |
| Rova, judged-invalid reports flagged | 4/12 | not run | 0/12 |
| Rova, tokens / cost | 13.5M / $9.75 | not run | 2.0M / $1.19 |

On Crestal one lane with feedback came within one report of the full swarm with a fifth of the
tokens, and reached its exploits sooner: a round of one lane is one ~6 s generation and a one-file compile (median 11 s),
while a round of twelve waits for the slowest of twelve generations and an 11-file batch compile
(median 22 s). All 6 of its late wins started with a compile error in round 1; #112 and #467 then
needed the "no measured impact" feedback, and #278 was rejected once for relying on the trusted admin.

On Rova the same single lane verified 3 of 10. Rova is code the lane prompt was never written
against: 43% of round-1 lane files failed to compile there (22% on Crestal), and the single lane was
still producing compile errors in round 4 on 12 of the 19 reports it had not finished. Twelve lanes get past that because one
of them usually compiles. So the default stays 12 × 5. A single lane is the right setting for a
codebase the prompt already fits, and the cheap one; breadth is what a new codebase needs. Each
configuration ran once, so one-report differences (12 × 1 missing #278) are run-to-run variance.
The 1 × 5 column was rescored after the condition-prefix fix: its #485 exploit relied on the trusted
admin and declared so without the prefix.

### Cost per report

| Reports | Mean provider-reported cost | Median tokens | Median wall time |
|---|---|---|---|
| Valid, default set (23) | $0.145 | 236k | 93 s |
| Judged invalid, exploit verified (34 of 50, as run) | $0.144 | 230k | 93 s |
| Judged invalid, no exploit found (16 of 50) | $0.578 | 912k | 404 s |
| Synthetic slop, exploit verified (12 of 20, as run) | $0.252 | 432k | 126 s |
| Synthetic slop, no exploit found (8 of 20) | $0.616 | 919k | 264 s |

A report with no working exploit runs the whole budget, so it costs about four times as much as one
that verifies. The claim-match check adds about $0.001 per verified exploit.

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
  <img src="docs/media/board.png" alt="The Exhibit A dashboard on report #260: inbox, verdict, claim check and trace fingerprint" width="960">
</p>

`ui/` holds the landing page and the triage dashboard. `exhibit serve --results` serves it on port
8000 over the recorded runs; `cd ui && npm run dev` serves it on its own. Everything on it is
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
- **The severity rules were tuned on Crestal.** R1-R6, "High needs attacker profit", R3g and the
  rejection of admin-dependent PoCs were all written while running on this contest, so 21/21 is
  agreement on the tuning set. On held-out Rova it was 8/8 on valid reports, but 3 of 4 flagged
  invalid reports were oracle errors.
- **Only on-chain admins count as trusted.** A role holder acting in its role (Rova's withdrawal
  address) or an off-chain signer co-signing a request is not recognised as a limiting condition,
  and a refund of the user's own deposit can be measured as a loss. Each contest's trust model has
  to be written down; Exhibit A has one, Crestal's.
- **Bugs fixed in the same function look like duplicates.** The fingerprint compares changed
  functions, so two distinct bugs in one function (Rova M-1 and M-2) merge into one cluster.
- **Verified is not rewarded.** 29 of 50 random judged-invalid reports still produce an exploit of
  the claimed attack. Execution tells a reviewer the report describes real behaviour; whether that
  behaviour is in scope or worth paying for stays a human call.
- **Access-control severity is coarse.** R5b maps any successful forbidden call to Medium: right for
  M-6, wrong for the `upgradeProject` family Sherlock judged Low (12 reports in the invalid sample).
- **The claim-match check is a model call.** Its prompt was refined on Crestal (all three versions
  are in NOTES.md). It let 2 of 20 synthetic reports through in the batch it was tuned on and 1 of
  20 in a fresh batch, each time where the harm and entry point matched a real bug, and it is not
  fully deterministic. The lexical gate still runs first.
- **The contests may be in the models' training data.** Crestal (March 2025) and Rova (February
  2025) are public, with reports, judging and fixes on GitHub, and probably predate the training
  cutoff of the models Nexus Auto served. Rova answers the tuning question, not the memorisation
  one: a lane may recall a known bug rather than find it. The exploit still has to run, pass, fail
  on the fix and move funds, but the recall numbers would need a contest from after the cutoff.
- **Duplicate ground truth is partial.** GitHub has no duplicate mapping for this contest. The
  default set uses hand-verified labels; the silver regex families apply only to the optional
  full-594 run.
- **The fix is LLM-generated.** It must preserve the ABI and pass the project's own tests, but
  "minimal" is a prompt instruction, not a proof.
- **Throughput is per call.** Nexus Auto routes each call, and the reported tok/s is decode speed
  measured from the stream, not an end-to-end benchmark.
- **Reports with no exploit are expensive.** They run the full budget: about $0.58 and 900k tokens
  each against $0.14 for one that verifies.
- **Silver labels are noisy.** Outside the hand-verified default set, "invalid" means no root-cause
  pattern matched; 8 of the 50 sampled "invalid" reports are in fact valid-issue bugs.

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
ui/                 landing page and triage dashboard (vanilla JS and CSS); ui/data/ is exported from runs/
tests/              sandbox isolation, oracles, fingerprints, claim parsing, base-test detection
scripts/            make_slop.py (synthetic reports), nearest_issue.py, export_ui.py (ui/data/ from runs/)
data/synthetic/     the 40 generated slop reports (two batches) and why each is false
runs/               per-report evidence bundles, eval.md, events.jsonl (default set)
runs-invalid50/     the 50 random judged-invalid reports
runs-synthetic/     the first 20 synthetic reports
runs-synthetic2/    the fresh batch of 20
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
fingerprint clustering on a toy example, including the fix-on-path filter; claim alignment; and
base-test detection with a pinned test and inherited helpers.
