# Exhibit A evaluation: rova

Run: `{"contest": "rova", "set": "default", "ids": ["14", "31", "39", "128", "175", "184", "191", "212", "231", "252", "254", "259", "267", "278", "312", "378", "441", "455", "524", "530", "607", "666"], "lanes": 1, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797611648.2465508, "commit": "53fb6d71d253676bfbd00926e8f217f40c62d8c5", "wall_s": 1321.7}`

22 reports (10 valid: canonicals + duplicates, 12 judged invalid/low). Verdicts: DUPLICATE_BY_TRACE 2, SEVERITY_MISMATCH 1, UNCONFIRMED 19.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 30% (3/10) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 1; the other 2 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 0/12 |
| Severity agreement with final judging (verified exploits) | 100% (3/3) |
| Baseline: submitter-claimed severity vs final judging | 3/10 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 0.33 / 1.00, ARI 0.00 (n=3) |
| Duplicate clustering, text TF-IDF on the same reports | 1.00 / 1.00, ARI 1.00 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.45 / 0.25, ARI 0.28 |
| Median wall time to verdict per report | 165.6 s |
| Median wall time to a verified exploit | 194.5 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 716 / 1222 / 1817 / 162000 |
| Total tokens (prompt + completion) | 1,248,217 + 703,438 in 152 calls |
| Provider-reported cost (calls that reported it) | $1.19 (152/152 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (142), glm-5p3 (10) |

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| valid | 10 | 91,004 | 32,286 | $0.053 | $0.53 | 174 |
| invalid | 12 | 91,340 | 33,071 | $0.055 | $0.66 | 146 |
| invalid, UNCONFIRMED | 12 | 91,340 | 33,071 | $0.055 | $0.66 | 146 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 2 |
| 2 | 1 |

Winning lane: L00 3. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| M-1 | 5 | 1 | #128 UNCONFIRMED, #184 SEVERITY_MISMATCH, #191 UNCONFIRMED, #231 UNCONFIRMED, #259 UNCONFIRMED |
| M-2 | 5 | 2 | #39 UNCONFIRMED, #175 UNCONFIRMED, #212 DUPLICATE_BY_TRACE, #252 UNCONFIRMED, #312 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 14 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 153.15 | 93026 |  |
| 31 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 171.17 | 77264 | currency.transfer reverted: ERC20InsufficientBalance |
| 39 | duplicate (verified) | M-2 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 164.06 | 104833 |  |
| 128 | duplicate (verified) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 5 | 5 | 174.15 | 88337 | Launch.participate reverted: MaxUserParticipationsReached |
| 175 | duplicate (verified) | M-2 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 194.45 | 85550 |  |
| 184 | duplicate (verified) | M-1 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 1 | 194.46 | 44796 |  |
| 191 | duplicate (verified) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 5 | 5 | 199.56 | 93670 | currency.transferFrom reverted: ERC20InsufficientAllowance |
| 212 | duplicate (verified) | M-2 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 184 | 2 | 2 | 207.52 | 63127 |  |
| 231 | canonical (gold) | M-1 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 162.41 | 95190 |  |
| 252 | duplicate (verified) | M-2 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 96.49 | 115672 |  |
| 254 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 138.27 | 95461 |  |
| 259 | duplicate (verified) | M-1 | Medium | High | UNCONFIRMED |  |  | 5 | 5 | 174.54 | 94441 |  |
| 267 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 136.82 | 89653 | ExhibitHarness.test_exhibit reverted: 0xeeaa9e6f |
| 278 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 202.73 | 85197 | ExhibitHarness.test_exhibit reverted: 0xeeaa9e6f |
| 312 | canonical (gold) | M-2 | Medium | High | DUPLICATE_BY_TRACE | Medium | 184 | 1 | 1 | 167.08 | 40774 |  |
| 378 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 198.17 | 86854 | Launch.cancelParticipation reverted: InvalidSignature |
| 441 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 156.53 | 103688 | Launch.participate reverted: ReentrancyGuardReentrantCall |
| 455 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 110.51 | 95486 | ExhibitHarness.test_exhibit reverted: 0xeeaa9e6f |
| 524 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 137.73 | 87213 | ExhibitHarness.test_exhibit reverted: 0xeeaa9e6f |
| 530 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED | Medium |  | 4 | 4 | 250.08 | 125637 | claim alignment: the report names no in-scope function, so a working exploit cannot be att |
| 607 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 5 | 5 | 130.61 | 80296 |  |
| 666 | invalid (gold) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 5 | 119.11 | 105490 | currency.transfer reverted: ERC20InsufficientBalance |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 22 | 1048 | 1469 | 1.28 |
| fix | 6 | 1373 | 1962 | 5.23 |
| lane | 98 | 1263 | 1822 | 1.68 |
| match | 4 | 7701 | 162000 | 1.82 |
| plan | 22 | 866 | 1070 | 1.74 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 39 s | 349 s |
| Wall time to verdict per report | 166 s | 460 s |
| Wall time to a verified exploit | 194 s | 339 s |

Sum over all calls (they overlap): 853.8 s recorded vs 7,034.4 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 184: 184, 212, 312

Text TF-IDF over all reports (clusters with more than one member):

- 128: 128, 184
- 175: 175, 191, 212, 259, 312

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
