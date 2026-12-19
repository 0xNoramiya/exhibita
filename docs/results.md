# Results

Every number here comes from a recorded run in this repository; each run has its own `eval.md`.

Back to the [README](../README.md) · [Architecture](architecture.md) · [Engineering notes](../NOTES.md)

**Contents:** [Default set](#default-set-31-reports) · [Misses and flags](#misses-and-flags) · [50 invalid reports](#50-random-judged-invalid-reports) · [Synthetic slop](#synthetic-slop-reports-the-tuning-batch-and-a-fresh-one) · [Held-out Rova](#held-out-contest-rova-22-reports) · [Lanes vs rounds](#where-the-verified-exploits-come-from-lanes-vs-rounds) · [Cost](#cost-per-report) · [Ground truth](#ground-truth) · [Limitations](#limitations)


## Default set: 31 reports

Evaluated on the Sherlock Crestal Network contest (March 2025) against the final judging. The
default set has 31 reports: the 7 canonical valid issues, 16 hand-verified duplicates and 8
judged-invalid reports. Run with 12 lanes × up to 5 rounds per report, then re-executed under the
final harness with `exhibit rescore --reexecute`; the claim-match check, added later, was applied
with `--match-claims` and changed no verdict. Full table in [`runs/eval.md`](../runs/eval.md).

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

## Misses and flags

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

## 50 random judged-invalid reports

Eight invalid reports are too few to say anything about noise, so 50 more were drawn with a fixed
seed from the 415 invalid and Low reports outside the default set (`--set invalid50`) and run with the
same settings. Each flagged report was then read by hand. Full table in
[`runs-invalid50/eval.md`](../runs-invalid50/eval.md).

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

## Synthetic slop reports: the tuning batch and a fresh one

`scripts/make_slop.py` asked the model for 20 confident, well-formatted reports that are false by
construction, one per classic pattern: reentrancy in a function with no external call, missing access
control on an `onlyOwner` function, overflow under Solidity 0.8, a function that does not exist, a
missing event sold as High. The reason each one is false is in
[`data/synthetic/crestal/truth.json`](../data/synthetic/crestal/truth.json).

| | Verified exploit |
|---|---|
| Without the claim-match check | 12/20 |
| With the claim-match check | **3/20** |

This set is what exposed claim substitution. A report that names a function with a real bug gets
"confirmed" by that bug: 8 of the 12 were confirmed by the real H-1 drain, which a lane finds within
a round whatever the report says. The [claim-match check](architecture.md#pipeline) asks a model whether the exploit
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

## Held-out contest: Rova (22 reports)

Everything above was tuned on Crestal. [Sherlock Rova](https://github.com/sherlock-audit/2025-02-rova-judging)
(February 2025, a token-sale launchpad) was added after the oracle and severity rules were frozen: 2
Medium issues, both a currency/token unit mix-up in `updateParticipation`, 4 hand-verified duplicates
of each, and 12 judged-invalid reports. Porting it needed only infrastructure (a pinned base test,
inherited test helpers, an optimizer override for the build). Full table in
[`runs-rova/eval.md`](../runs-rova/eval.md).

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
from the rerun, and the first run is kept in [`runs-rova-first/`](../runs-rova-first/).

## Where the verified exploits come from: lanes vs rounds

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

## Cost per report

| Reports | Mean provider-reported cost | Median tokens | Median wall time |
|---|---|---|---|
| Valid, default set (23) | $0.145 | 236k | 93 s |
| Judged invalid, exploit verified (34 of 50, as run) | $0.144 | 230k | 93 s |
| Judged invalid, no exploit found (16 of 50) | $0.578 | 912k | 404 s |
| Synthetic slop, exploit verified (12 of 20, as run) | $0.252 | 432k | 126 s |
| Synthetic slop, no exploit found (8 of 20) | $0.616 | 919k | 264 s |

A report with no working exploit runs the whole budget, so it costs about four times as much as one
that verifies. The claim-match check adds about $0.001 per verified exploit.

## Ground truth

The judging repository does not carry the labels a direct comparison needs: no issue has
High/Medium/Duplicate labels, there are no `marked_as_duplicate` events, and the final report's
"Found by" handles cannot be joined to the anonymous report pseudonyms. Ground truth is therefore
tiered (details in [NOTES.md](../NOTES.md)). Gold labels are the 7 canonical source issues and the
`Invalid`-labelled reports. The 16 duplicates were each read and confirmed against the canonical
root cause. The 8 invalid reports are a seeded, hand-checked sample; #580 was included on purpose
as a false-confirmation probe.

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
