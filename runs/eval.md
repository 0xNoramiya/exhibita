# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "default", "ids": ["96", "108", "112", "149", "185", "201", "205", "213", "225", "230", "256", "260", "268", "277", "278", "293", "391", "406", "420", "434", "442", "446", "456", "467", "485", "509", "526", "538", "576", "579", "580"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797533156.1523566, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 565.2, "rescored": true}`

31 reports (23 valid: canonicals + duplicates, 8 judged invalid/low). Verdicts: CONFIRMED 3, DUPLICATE_BY_TRACE 19, SEVERITY_MISMATCH 3, UNCONFIRMED 6.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 91% (21/23) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 5; the other 16 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 4/8: #580 (most likely a judging miss), #538, #579, #434 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | 100% (21/21) |
| Baseline: submitter-claimed severity vs final judging | 12/23 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 1.00 / 1.00, ARI 1.00 (n=21) |
| Duplicate clustering, text TF-IDF on the same reports | 1.00 / 0.30, ARI 0.41 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.92 / 0.30, ARI 0.43 |
| Median wall time to verdict per report | 93.0 s |
| Median wall time to a verified exploit | 88.1 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 426 / 897 / 1273 / 1715 |
| Total tokens (prompt + completion) | 6,356,449 + 3,285,246 in 602 calls |
| Provider-reported cost (calls that reported it) | $4.54 (511/602 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (555), glm-5p3 (46), glm-5p3-flash (1) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**valid-bug** (1): exercises a valid issue's bug (likely a judging or label miss)

- #580: describes the H-1 bug (payWithERC20 drains approvals) and clusters with #260: most likely a judging miss

**judged-low** (2): real, but judged Low/Info

- #538: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #579: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)

**not-rewarded** (1): reproduced behaviour the judges did not reward

- #434: an NFT used once stays marked used after transfer, blocking the new owner; judged as design

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| valid | 23 | 236,496 | 85,834 | $0.145 | $3.33 | 93 |
| invalid | 8 | 254,613 | 104,634 | $0.152 | $1.22 | 99 |
| invalid, flagged | 4 | 221,301 | 72,206 | $0.132 | $0.53 | 78 |
| invalid, UNCONFIRMED | 4 | 537,258 | 175,510 | $0.172 | $0.69 | 176 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 24 |
| 2 | 1 |

Winning lane: L00 14, L01 4, L05 2, L03 2, L04 1, L02 1, L10 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| H-1 | 5 | 5 | #260 CONFIRMED, #277 DUPLICATE_BY_TRACE, #406 DUPLICATE_BY_TRACE, #442 DUPLICATE_BY_TRACE, #526 DUPLICATE_BY_TRACE |
| M-1 | 1 | 0 | #205 UNCONFIRMED |
| M-2 | 1 | 0 | #225 UNCONFIRMED |
| M-3 | 5 | 5 | #112 CONFIRMED, #268 DUPLICATE_BY_TRACE, #391 DUPLICATE_BY_TRACE, #420 DUPLICATE_BY_TRACE, #456 DUPLICATE_BY_TRACE |
| M-4 | 1 | 1 | #467 SEVERITY_MISMATCH |
| M-5 | 5 | 5 | #108 SEVERITY_MISMATCH, #149 DUPLICATE_BY_TRACE, #213 DUPLICATE_BY_TRACE, #446 DUPLICATE_BY_TRACE, #509 DUPLICATE_BY_TRACE |
| M-6 | 5 | 5 | #96 SEVERITY_MISMATCH, #201 DUPLICATE_BY_TRACE, #278 DUPLICATE_BY_TRACE, #485 DUPLICATE_BY_TRACE, #576 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 96 | duplicate (verified) | M-6 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 16 | 223.69 | 346361 |  |
| 108 | duplicate (verified) | M-5 | Medium | High | SEVERITY_MISMATCH | Medium |  | 2 | 24 | 334.93 | 534750 |  |
| 112 | duplicate (verified) | M-3 | Medium | Medium | CONFIRMED | Medium |  | 1 | 16 | 132.03 | 394281 |  |
| 149 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 77.02 | 200929 |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 2 | 32 | 343.82 | 687651 |  |
| 201 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 16 | 251.3 | 339560 |  |
| 205 | canonical (gold) | M-1 | Medium | Medium | UNCONFIRMED | Low/Info |  | 3 | 36 | 325.22 | 768564 | oracle: no harness-measured impact under the current oracle |
| 213 | duplicate (verified) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 208.05 | 247564 |  |
| 225 | canonical (gold) | M-2 | Medium | High | UNCONFIRMED |  |  | 2 | 24 | 405.85 | 642068 |  |
| 230 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED | Medium |  | 3 | 36 | 243.63 | 594506 | claim alignment: report is about ['initialize'], exploit touches ['approve', 'balanceof',  |
| 256 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED | Medium |  | 1 | 12 | 91.71 | 189532 | claim alignment: the report names no in-scope function, so a working exploit cannot be att |
| 260 | canonical (gold) | H-1 | High | High | CONFIRMED | High |  | 1 | 12 | 76.93 | 202822 |  |
| 268 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 87.15 | 195072 |  |
| 277 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 81.25 | 165041 |  |
| 278 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 210.06 | 199239 |  |
| 293 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED | Low/Info |  | 2 | 24 | 107.45 | 480009 | oracle: no harness-measured impact under the current oracle (updateConfig :blocked-even-wi |
| 391 | canonical (gold) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 94.76 | 211993 |  |
| 406 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 79.88 | 199068 |  |
| 420 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 84.77 | 232170 |  |
| 434 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 81.55 | 237480 |  |
| 442 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 133.74 | 179109 |  |
| 446 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 77.39 | 213563 |  |
| 456 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 88.13 | 241674 |  |
| 467 | canonical (gold) | M-4 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 73.1 | 248048 |  |
| 485 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 93.01 | 236496 |  |
| 509 | canonical (gold) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 122.25 | 342159 |  |
| 526 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 72.48 | 182285 |  |
| 538 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 74.96 | 205122 |  |
| 576 | canonical (gold) | M-6 | Medium | High | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 88.55 | 249396 |  |
| 579 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 538 | 1 | 12 | 72.01 | 271746 |  |
| 580 | invalid (gold) |  | Invalid | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 106.65 | 203437 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 31 | 772 | 1228 | 1.36 |
| fix | 52 | 927 | 1294 | 4.48 |
| lane | 488 | 904 | 1284 | 5.11 |
| plan | 31 | 796 | 1059 | 4.36 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 36 s | 226 s |
| Wall time to verdict per report | 93 s | 284 s |
| Wall time to a verified exploit | 88 s | 274 s |

Sum over all calls (they overlap): 5,756.9 s recorded vs 32,852.5 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 96: 96, 201, 278, 434, 485, 576
- 108: 108, 149, 213, 446, 509
- 112: 112, 268, 391, 420, 456
- 260: 260, 277, 406, 442, 526, 580
- 467: 467
- 538: 538, 579

Text TF-IDF over all reports (clusters with more than one member):

- 96: 96, 201
- 112: 112, 268, 391, 420
- 149: 149, 446
- 256: 256, 576
- 260: 260, 406, 442
- 278: 278, 485

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
