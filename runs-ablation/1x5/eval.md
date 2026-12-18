# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "default", "ids": ["96", "108", "112", "149", "185", "201", "205", "213", "225", "230", "256", "260", "268", "277", "278", "293", "391", "406", "420", "434", "442", "446", "456", "467", "485", "509", "526", "538", "576", "579", "580"], "lanes": 1, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797592687.1197214, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 1061.6, "rescored": true}`

31 reports (23 valid: canonicals + duplicates, 8 judged invalid/low). Verdicts: CONFIRMED 3, DUPLICATE_BY_TRACE 18, SEVERITY_MISMATCH 3, UNCONFIRMED 7.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 87% (20/23) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 5; the other 15 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 4/8: #580 (most likely a judging miss), #538, #579, #434 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | 100% (20/20) |
| Baseline: submitter-claimed severity vs final judging | 12/23 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 1.00 / 1.00, ARI 1.00 (n=20) |
| Duplicate clustering, text TF-IDF on the same reports | 1.00 / 0.33, ARI 0.45 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.92 / 0.30, ARI 0.43 |
| Median wall time to verdict per report | 58.7 s |
| Median wall time to a verified exploit | 56.6 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 648 / 1096 / 1489 / 89000 |
| Total tokens (prompt + completion) | 1,307,473 + 640,406 in 192 calls |
| Provider-reported cost (calls that reported it) | $1.10 (192/192 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (183), glm-5p3 (9) |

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
| valid | 23 | 40,346 | 13,314 | $0.035 | $0.81 | 59 |
| invalid | 8 | 69,517 | 19,056 | $0.036 | $0.29 | 59 |
| invalid, flagged | 4 | 38,655 | 13,354 | $0.020 | $0.08 | 55 |
| invalid, UNCONFIRMED | 4 | 94,845 | 32,521 | $0.052 | $0.21 | 64 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 18 |
| 2 | 3 |
| 3 | 1 |
| 4 | 2 |

Winning lane: L00 24. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| H-1 | 5 | 5 | #260 CONFIRMED, #277 DUPLICATE_BY_TRACE, #406 DUPLICATE_BY_TRACE, #442 DUPLICATE_BY_TRACE, #526 DUPLICATE_BY_TRACE |
| M-1 | 1 | 0 | #205 UNCONFIRMED |
| M-2 | 1 | 0 | #225 UNCONFIRMED |
| M-3 | 5 | 5 | #112 CONFIRMED, #268 DUPLICATE_BY_TRACE, #391 DUPLICATE_BY_TRACE, #420 DUPLICATE_BY_TRACE, #456 DUPLICATE_BY_TRACE |
| M-4 | 1 | 1 | #467 SEVERITY_MISMATCH |
| M-5 | 5 | 5 | #108 SEVERITY_MISMATCH, #149 DUPLICATE_BY_TRACE, #213 DUPLICATE_BY_TRACE, #446 DUPLICATE_BY_TRACE, #509 DUPLICATE_BY_TRACE |
| M-6 | 5 | 4 | #96 SEVERITY_MISMATCH, #201 DUPLICATE_BY_TRACE, #278 DUPLICATE_BY_TRACE, #485 UNCONFIRMED, #576 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 96 | duplicate (verified) | M-6 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 1 | 56.06 | 38978 |  |
| 108 | duplicate (verified) | M-5 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 1 | 63.37 | 44371 |  |
| 112 | duplicate (verified) | M-3 | Medium | Medium | CONFIRMED | Medium |  | 4 | 4 | 107.4 | 83391 |  |
| 149 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 1 | 48.98 | 33211 |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 63.87 | 109074 | src/BlueprintCore.sol:154: require(projects[projectId].id == 0, "projectId already exists" |
| 201 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 1 | 49.33 | 34434 |  |
| 205 | canonical (gold) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 5 | 5 | 71.79 | 95284 | blueprint.createProjectIDAndDeploymentRequest reverted: projectId already exists |
| 213 | duplicate (verified) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 2 | 2 | 61.67 | 54867 |  |
| 225 | canonical (gold) | M-2 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 441.67 | 351741 |  |
| 230 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 64.86 | 88473 | blueprint.initialize reverted: InvalidInitialization |
| 256 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED |  |  | 5 | 5 | 53.31 | 84712 |  |
| 260 | canonical (gold) | H-1 | High | High | CONFIRMED | High |  | 1 | 1 | 48.93 | 30667 |  |
| 268 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 1 | 49.04 | 32670 |  |
| 277 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 1 | 65.32 | 28686 |  |
| 278 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 4 | 4 | 99.35 | 88587 |  |
| 293 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 74.66 | 101217 |  |
| 391 | canonical (gold) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 1 | 55.01 | 42253 |  |
| 406 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 1 | 48.48 | 30649 |  |
| 420 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 1 | 55.39 | 39186 |  |
| 434 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 2 | 2 | 61.04 | 54322 |  |
| 442 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 1 | 71.08 | 31544 |  |
| 446 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 1 | 53.53 | 34861 |  |
| 456 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 1 | 53.34 | 40346 |  |
| 467 | canonical (gold) | M-4 | Medium | High | SEVERITY_MISMATCH | Medium |  | 3 | 3 | 77.7 | 74459 |  |
| 485 | duplicate (verified) | M-6 | Medium | Medium | UNCONFIRMED | Low/Info |  | 2 | 2 | 55.79 | 48148 | oracle: exploit depends on a trusted admin action |
| 509 | canonical (gold) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 1 | 96.18 | 62754 |  |
| 526 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 1 | 58.69 | 28517 |  |
| 538 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 1 | 53.26 | 36448 |  |
| 576 | canonical (gold) | M-6 | Medium | High | DUPLICATE_BY_TRACE | Medium | 96 | 2 | 2 | 60.3 | 52584 |  |
| 579 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 538 | 1 | 1 | 57.18 | 40862 |  |
| 580 | invalid (gold) |  | Invalid | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 1 | 48.32 | 30583 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 31 | 912 | 1464 | 1.34 |
| fix | 38 | 1181 | 1417 | 5.45 |
| lane | 67 | 1212 | 1590 | 2.49 |
| match | 25 | 1070 | 2015 | 1.37 |
| plan | 31 | 848 | 990 | 1.72 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 23 s | 166 s |
| Wall time to verdict per report | 59 s | 202 s |
| Wall time to a verified exploit | 57 s | 176 s |

Sum over all calls (they overlap): 900.7 s recorded vs 6,404.1 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 96: 96, 201, 278, 434, 576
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
