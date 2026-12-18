# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "default", "ids": ["96", "108", "112", "149", "185", "201", "205", "213", "225", "230", "256", "260", "268", "277", "278", "293", "391", "406", "420", "434", "442", "446", "456", "467", "485", "509", "526", "538", "576", "579", "580"], "lanes": 12, "rounds": 1, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797592252.003242, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 433.2}`

31 reports (23 valid: canonicals + duplicates, 8 judged invalid/low). Verdicts: CONFIRMED 4, DUPLICATE_BY_TRACE 17, SEVERITY_MISMATCH 3, UNCONFIRMED 7.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 87% (20/23) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 5; the other 15 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 4/8: #580 (most likely a judging miss), #538, #579, #293 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | 95% (19/20) |
| Baseline: submitter-claimed severity vs final judging | 12/23 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 1.00 / 1.00, ARI 1.00 (n=20) |
| Duplicate clustering, text TF-IDF on the same reports | 1.00 / 0.33, ARI 0.45 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.92 / 0.30, ARI 0.43 |
| Median wall time to verdict per report | 84.9 s |
| Median wall time to a verified exploit | 84.9 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 760 / 1011 / 1251 / 150000 |
| Total tokens (prompt + completion) | 4,814,760 + 2,444,249 in 502 calls |
| Provider-reported cost (calls that reported it) | $4.10 (502/502 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (478), glm-5p3 (24) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**valid-bug** (1): exercises a valid issue's bug (likely a judging or label miss)

- #580: describes the H-1 bug (payWithERC20 drains approvals) and clusters with #260: most likely a judging miss

**judged-low** (2): real, but judged Low/Info

- #538: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)
- #579: upgradeProject lets anyone reset another user's project fields; judged Low/Info (#620)

**not reviewed** (1): not reviewed yet

- #293

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| valid | 23 | 233,755 | 78,540 | $0.136 | $3.13 | 85 |
| invalid | 8 | 214,919 | 69,157 | $0.121 | $0.97 | 82 |
| invalid, flagged | 4 | 222,372 | 71,790 | $0.116 | $0.46 | 85 |
| invalid, UNCONFIRMED | 4 | 198,154 | 57,540 | $0.127 | $0.51 | 47 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 24 |

Winning lane: L00 16, L01 4, L02 1, L05 1, L11 1, L04 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| H-1 | 5 | 5 | #260 CONFIRMED, #277 DUPLICATE_BY_TRACE, #406 DUPLICATE_BY_TRACE, #442 DUPLICATE_BY_TRACE, #526 DUPLICATE_BY_TRACE |
| M-1 | 1 | 0 | #205 UNCONFIRMED |
| M-2 | 1 | 0 | #225 UNCONFIRMED |
| M-3 | 5 | 5 | #112 CONFIRMED, #268 DUPLICATE_BY_TRACE, #391 DUPLICATE_BY_TRACE, #420 DUPLICATE_BY_TRACE, #456 DUPLICATE_BY_TRACE |
| M-4 | 1 | 1 | #467 SEVERITY_MISMATCH |
| M-5 | 5 | 5 | #108 SEVERITY_MISMATCH, #149 DUPLICATE_BY_TRACE, #213 DUPLICATE_BY_TRACE, #446 DUPLICATE_BY_TRACE, #509 DUPLICATE_BY_TRACE |
| M-6 | 5 | 4 | #96 SEVERITY_MISMATCH, #201 DUPLICATE_BY_TRACE, #278 UNCONFIRMED, #485 DUPLICATE_BY_TRACE, #576 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 96 | duplicate (verified) | M-6 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 84.17 | 235698 |  |
| 108 | duplicate (verified) | M-5 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 97.27 | 233755 |  |
| 112 | duplicate (verified) | M-3 | Medium | Medium | CONFIRMED | Medium |  | 1 | 12 | 84.76 | 270073 |  |
| 149 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 77.0 | 212445 |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 1 | 12 | 51.76 | 213450 |  |
| 201 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 207.84 | 223647 |  |
| 205 | canonical (gold) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 1 | 12 | 49.36 | 240233 | blueprint.createAgentWithToken reverted: projectId already exists |
| 213 | duplicate (verified) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 87.94 | 235734 |  |
| 225 | canonical (gold) | M-2 | Medium | High | UNCONFIRMED |  |  | 1 | 12 | 178.55 | 335189 |  |
| 230 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 1 | 12 | 40.15 | 180074 | blueprint.initialize reverted: InvalidInitialization |
| 256 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED |  |  | 1 | 12 | 42.32 | 182859 |  |
| 260 | canonical (gold) | H-1 | High | High | CONFIRMED | High |  | 1 | 12 | 83.92 | 202853 |  |
| 268 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 84.87 | 209722 |  |
| 277 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 84.97 | 195822 |  |
| 278 | duplicate (verified) | M-6 | Medium | Medium | UNCONFIRMED |  |  | 1 | 12 | 164.15 | 207861 |  |
| 293 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 81.15 | 242669 |  |
| 391 | canonical (gold) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 81.95 | 250602 |  |
| 406 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 83.38 | 202705 |  |
| 420 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 85.12 | 244852 |  |
| 434 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 1 | 12 | 362.09 | 383233 |  |
| 442 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | Medium | 260 | 1 | 12 | 74.69 | 179998 |  |
| 446 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 80.56 | 215823 |  |
| 456 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 85.97 | 253023 |  |
| 467 | canonical (gold) | M-4 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 12 | 253.78 | 317506 |  |
| 485 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 245.61 | 227346 |  |
| 509 | canonical (gold) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 93.23 | 290234 |  |
| 526 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 88.43 | 182543 |  |
| 538 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 82.01 | 216388 |  |
| 576 | canonical (gold) | M-6 | Medium | High | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 81.29 | 246986 |  |
| 579 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 538 | 1 | 12 | 89.6 | 228355 |  |
| 580 | invalid (gold) |  | Invalid | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 87.44 | 197331 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 31 | 956 | 1503 | 1.46 |
| fix | 42 | 1132 | 1336 | 4.62 |
| lane | 372 | 1013 | 1211 | 5.17 |
| match | 26 | 979 | 1465 | 1.42 |
| plan | 31 | 916 | 1082 | 4.21 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 28 s | 209 s |
| Wall time to verdict per report | 85 s | 267 s |
| Wall time to a verified exploit | 85 s | 268 s |

Sum over all calls (they overlap): 3,484.6 s recorded vs 24,442.5 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 96: 96, 201, 485, 576
- 108: 108, 149, 213, 446, 509
- 112: 112, 268, 391, 420, 456
- 260: 260, 277, 406, 442, 526, 580
- 293: 293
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
