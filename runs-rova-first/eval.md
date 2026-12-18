# Exhibit A evaluation: rova

Run: `{"contest": "rova", "set": "default", "ids": ["14", "31", "39", "128", "175", "184", "191", "212", "231", "252", "254", "259", "267", "278", "312", "378", "441", "455", "524", "530", "607", "666"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797589803.4947062, "commit": "53fb6d71d253676bfbd00926e8f217f40c62d8c5", "wall_s": 2478.7}`

22 reports (10 valid: canonicals + duplicates, 12 judged invalid/low). Verdicts: CONFIRMED 1, DUPLICATE_BY_TRACE 6, UNCONFIRMED 15.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 60% (6/10) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 1; the other 5 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 1/12: #378 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | 83% (5/6) |
| Baseline: submitter-claimed severity vs final judging | 3/10 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 0.47 / 1.00, ARI 0.00 (n=6) |
| Duplicate clustering, text TF-IDF on the same reports | 0.40 / 0.57, ARI -0.17 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.45 / 0.25, ARI 0.28 |
| Median wall time to verdict per report | 266.5 s |
| Median wall time to a verified exploit | 276.7 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 848 / 1146 / 1715 / 15332 |
| Total tokens (prompt + completion) | 12,450,505 + 6,440,141 in 1161 calls |
| Provider-reported cost (calls that reported it) | $10.57 (1161/1161 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (1117), glm-5p3-flash (4), glm-5p3 (38), deepseek-v4p1-flash-1214 (2) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**not reviewed** (1): not reviewed yet

- #378

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| valid | 10 | 826,906 | 258,676 | $0.433 | $4.33 | 246 |
| invalid | 12 | 936,868 | 289,814 | $0.520 | $6.24 | 279 |
| invalid, flagged | 1 | 800,870 | 248,666 | $0.393 | $0.39 | 301 |
| invalid, UNCONFIRMED | 11 | 950,925 | 293,732 | $0.531 | $5.84 | 278 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 3 | 3 |
| 4 | 4 |

Winning lane: L03 2, L07 1, L06 1, L11b1b2 1, L02 1, L00 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| M-1 | 5 | 2 | #128 UNCONFIRMED, #184 UNCONFIRMED, #191 DUPLICATE_BY_TRACE, #231 UNCONFIRMED, #259 DUPLICATE_BY_TRACE |
| M-2 | 5 | 4 | #39 CONFIRMED, #175 DUPLICATE_BY_TRACE, #212 DUPLICATE_BY_TRACE, #252 DUPLICATE_BY_TRACE, #312 UNCONFIRMED |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 14 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 60 | 471.6 | 1002875 |  |
| 31 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 60 | 286.6 | 955124 |  |
| 39 | duplicate (verified) | M-2 | Medium | High | CONFIRMED | High |  | 4 | 48 | 404.82 | 824161 |  |
| 128 | duplicate (verified) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 5 | 60 | 323.51 | 1003313 |  |
| 175 | duplicate (verified) | M-2 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 3 | 36 | 232.54 | 593940 |  |
| 184 | duplicate (verified) | M-1 | Medium | High | UNCONFIRMED |  |  | 4 | 48 | 194.66 | 812675 |  |
| 191 | duplicate (verified) | M-1 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 4 | 48 | 330.9 | 829650 |  |
| 212 | duplicate (verified) | M-2 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 3 | 36 | 250.8 | 592545 |  |
| 231 | canonical (gold) | M-1 | Medium | High | UNCONFIRMED |  |  | 4 | 48 | 217.72 | 863557 |  |
| 252 | duplicate (verified) | M-2 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 4 | 48 | 276.67 | 918833 |  |
| 254 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 327.83 | 852611 |  |
| 259 | duplicate (verified) | M-1 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 3 | 36 | 241.41 | 539028 |  |
| 267 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 256.36 | 922812 |  |
| 278 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 60 | 305.53 | 950925 | ExhibitHarness.test_exhibit reverted: 0xeeaa9e6f |
| 312 | canonical (gold) | M-2 | Medium | High | UNCONFIRMED |  |  | 4 | 48 | 183.04 | 853977 |  |
| 378 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 4 | 48 | 301.09 | 800870 |  |
| 441 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 129.1 | 986626 | Launch.participate reverted: ReentrancyGuardReentrantCall |
| 455 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 228.14 | 817459 | Launch.withdraw reverted: AccessControlUnauthorizedAccount |
| 524 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 60 | 280.59 | 974712 |  |
| 530 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED |  |  | 4 | 48 | 237.04 | 867411 |  |
| 607 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 60 | 277.57 | 913912 |  |
| 666 | invalid (gold) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 236.35 | 1013630 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 22 | 1011 | 1563 | 1.50 |
| fix | 16 | 1174 | 1522 | 2.82 |
| lane | 1092 | 1156 | 1726 | 1.92 |
| match | 9 | 955 | 1121 | 1.48 |
| plan | 22 | 898 | 1077 | 4.75 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 69 s | 570 s |
| Wall time to verdict per report | 267 s | 733 s |
| Wall time to a verified exploit | 277 s | 739 s |

Sum over all calls (they overlap): 8,700.4 s recorded vs 64,401.4 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 39: 39, 175, 191, 212, 252, 259, 378

Text TF-IDF over all reports (clusters with more than one member):

- 128: 128, 184
- 175: 175, 191, 212, 259, 312

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
