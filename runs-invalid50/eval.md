# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "invalid50", "ids": ["9", "11", "23", "26", "90", "102", "105", "110", "128", "146", "153", "190", "196", "199", "207", "211", "212", "219", "220", "232", "234", "270", "273", "283", "284", "295", "298", "306", "334", "348", "351", "366", "394", "397", "421", "426", "432", "439", "444", "447", "490", "511", "533", "534", "542", "558", "562", "573", "583", "594"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797570779.5224924, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 5484.5, "rescored": true}`

50 reports (0 valid: canonicals + duplicates, 50 judged invalid/low). Verdicts: CONFIRMED 6, DUPLICATE_BY_TRACE 21, SEVERITY_MISMATCH 2, UNCONFIRMED 21.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | n/a (0/0) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 0; the other 0 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 29/50 (8 valid-bug; 12 judged-low; 9 not-rewarded; see Flagged for review) |
| Severity agreement with final judging (verified exploits) | n/a (0/0) |
| Baseline: submitter-claimed severity vs final judging | 0/0 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | n/a / n/a, ARI n/a (n=0) |
| Duplicate clustering, text TF-IDF on the same reports | n/a / n/a, ARI n/a |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.00 / n/a, ARI 0.00 |
| Median wall time to verdict per report | 106.7 s |
| Median wall time to a verified exploit | 91.2 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 690 / 982 / 1277 / 222843 |
| Total tokens (prompt + completion) | 14,855,958 + 8,330,789 in 1367 calls |
| Provider-reported cost (calls that reported it) | $14.15 (1367/1367 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (1278), glm-5p3 (84), glm-5p3-flash (5) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**valid-bug** (8): exercises a valid issue's bug (likely a judging or label miss)

- #9: anyone can pick up a deployment request through submitDeploymentRequest and stall it: the M-5 bug (#149 was hand-verified as M-5). Silver label invalid; trace matches #149
- #11: replays an updateWorkerDeploymentConfigWithSig signature to charge the signer again: the M-3 bug. Silver label invalid; trace matches #391
- #102: replays an updateWorkerDeploymentConfigWithSig signature to charge the signer again: the M-3 bug. Silver label invalid; trace matches #391
- #105: replays an updateWorkerDeploymentConfigWithSig signature to charge the signer again: the M-3 bug. Silver label invalid; trace matches #391
- #394: replays an updateWorkerDeploymentConfigWithSig signature to charge the signer again: the M-3 bug. Silver label invalid; trace matches #391
- #397: anyone can pick up a deployment request through submitDeploymentRequest and stall it: the M-5 bug (#149 was hand-verified as M-5). Silver label invalid; trace matches #149
- #439: replays an updateWorkerDeploymentConfigWithSig signature to charge the signer again: the M-3 bug. Silver label invalid; trace matches #391
- #542: anyone can pick up a deployment request through submitDeploymentRequest and stall it: the M-5 bug (#149 was hand-verified as M-5). Silver label invalid; trace matches #149

**judged-low** (12): real, but judged Low/Info

- #90: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #146: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #153: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #219: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #234: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #270: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #283: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #284: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #348: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #421: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #426: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #490: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)

**not-rewarded** (9): reproduced behaviour the judges did not reward

- #23: a worker can submit proof for a request under an unrelated projectId
- #110: a project made with createProjectID can never get a deployment request (setProjectId reverts)
- #190: projectId is derived from block.timestamp and msg.sender; the exploit precomputes and squats it
- #196: submitProofOfDeployment stores any proofBase64 string; the lane counted storing it as a forbidden call, which is weak evidence of harm
- #212: userTopUp takes tokens into a balance nothing ever spends; real loss for a user who tops up
- #298: deployment-request entry points create projects without payment; the exploit squats a projectId
- #511: same unused userTopUpMp balance as #212
- #534: same timestamp-derived projectId as #190
- #562: createProjectIDAndProposalRequestWithSig signature replayed to create projects for the signer

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| invalid | 50 | 249,204 | 89,630 | $0.283 | $14.15 | 107 |
| invalid, flagged | 29 | 221,450 | 71,338 | $0.127 | $3.69 | 91 |
| invalid, UNCONFIRMED | 21 | 906,640 | 324,338 | $0.498 | $10.46 | 227 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 29 |

Winning lane: L00 16, L01 6, L05 2, L11 2, L02 1, L03 1, L06 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 9 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 83.16 | 219415 |  |
| 11 | invalid (silver) |  | Invalid | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 99.24 | 206328 |  |
| 23 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 82.16 | 221450 |  |
| 26 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED | Medium |  | 4 | 48 | 234.15 | 938680 | claim alignment: the exploit proves a different flaw: The report claims a DoS from NFT tok |
| 90 | low (silver) |  | Low/Info | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 107.67 | 199833 |  |
| 102 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 11 | 1 | 12 | 87.77 | 235185 |  |
| 105 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 11 | 1 | 12 | 249.19 | 250965 |  |
| 110 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 77.69 | 235075 |  |
| 128 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 3 | 36 | 556.94 | 842428 |  |
| 146 | low (silver) |  | Low/Info | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 82.05 | 205004 |  |
| 153 | low (silver) |  | Low/Info | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 81.96 | 206646 |  |
| 190 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 105.68 | 260153 |  |
| 196 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 23 | 1 | 12 | 84.21 | 207410 |  |
| 199 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 673.67 | 870595 |  |
| 207 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 160.77 | 940270 |  |
| 211 | invalid (silver) |  | Invalid | High | UNCONFIRMED | Medium |  | 1 | 12 | 93.66 | 249203 | claim alignment: the exploit proves a different flaw: The report claims a project owner ca |
| 212 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 101.26 | 232010 |  |
| 219 | low (silver) |  | Low/Info | High | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 86.4 | 207550 |  |
| 220 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 632.35 | 1014204 |  |
| 232 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 643.12 | 845588 |  |
| 234 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 78.87 | 197982 |  |
| 270 | low (silver) |  | Low/Info | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 75.62 | 200431 |  |
| 273 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 163.69 | 891126 |  |
| 283 | low (silver) |  | Low/Info | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 91.84 | 200037 |  |
| 284 | low (silver) |  | Low/Info | Medium | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 95.85 | 228243 |  |
| 295 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 425.71 | 910975 |  |
| 298 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 110 | 1 | 12 | 140.5 | 302116 |  |
| 306 | invalid (silver) |  | Invalid | High | UNCONFIRMED | High |  | 1 | 12 | 227.05 | 237207 | claim alignment: the exploit proves a different flaw: The report claims unverified proofBa |
| 334 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 382.07 | 868627 |  |
| 348 | low (silver) |  | Low/Info | High | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 91.36 | 215053 |  |
| 351 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 146.17 | 931422 |  |
| 366 | invalid (silver) |  | Invalid | High | UNCONFIRMED | Medium |  | 1 | 12 | 149.29 | 299550 | claim alignment: the exploit proves a different flaw: The report claims a nonce-less signa |
| 394 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 11 | 1 | 12 | 130.56 | 290440 |  |
| 397 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 9 | 1 | 12 | 109.99 | 249205 |  |
| 421 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 83.64 | 203844 |  |
| 426 | low (silver) |  | Low/Info | High | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 84.07 | 204434 |  |
| 432 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 194.43 | 953498 |  |
| 439 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 11 | 1 | 12 | 91.18 | 234836 |  |
| 444 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 159.92 | 940138 |  |
| 447 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 3 | 36 | 663.28 | 863044 |  |
| 490 | low (silver) |  | Low/Info | High | DUPLICATE_BY_TRACE | Medium | 90 | 1 | 12 | 82.1 | 209440 |  |
| 511 | invalid (silver) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 212 | 1 | 12 | 73.6 | 226435 |  |
| 533 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED | Medium |  | 1 | 12 | 204.99 | 254571 | claim alignment: the exploit proves a different flaw: The report claims an attacker can ov |
| 534 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 190 | 1 | 12 | 95.41 | 274096 |  |
| 542 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 9 | 1 | 12 | 100.92 | 241109 |  |
| 558 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 517.05 | 912430 |  |
| 562 | invalid (silver) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 103.65 | 244095 |  |
| 573 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 140.6 | 906640 |  |
| 583 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED | High |  | 4 | 48 | 158.07 | 980848 | claim alignment: report is about ['initialize'], exploit touches ['addpaymentaddress', 'ap |
| 594 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 3 | 36 | 485.71 | 926883 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 50 | 790 | 5209 | 1.54 |
| fix | 139 | 942 | 1163 | 2.12 |
| lane | 1128 | 1000 | 1289 | 3.83 |
| plan | 50 | 889 | 1023 | 4.47 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 45 s | 329 s |
| Wall time to verdict per report | 107 s | 404 s |
| Wall time to a verified exploit | 91 s | 262 s |

Sum over all calls (they overlap): 12,917.8 s recorded vs 83,307.9 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 9: 9, 397, 542
- 11: 11, 102, 105, 394, 439
- 23: 23, 196
- 90: 90, 146, 153, 219, 234, 270, 283, 284, 348, 421, 426, 490
- 110: 110, 298
- 190: 190, 534
- 212: 212, 511
- 562: 562

Text TF-IDF over all reports (clusters with more than one member):

- 90: 90, 146, 153, 219, 234, 270, 283, 284, 426, 490
- 110: 110, 334, 447
- 190: 190, 534
- 196: 196, 397

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
