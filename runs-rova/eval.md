# Exhibit A evaluation: rova

Run: `{"contest": "rova", "set": "default", "ids": ["14", "31", "39", "128", "175", "184", "191", "212", "231", "252", "254", "259", "267", "278", "312", "378", "441", "455", "524", "530", "607", "666"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797607964.9695115, "commit": "53fb6d71d253676bfbd00926e8f217f40c62d8c5", "wall_s": 2583.7}`

22 reports (10 valid: canonicals + duplicates, 12 judged invalid/low). Verdicts: CONFIRMED 1, DUPLICATE_BY_TRACE 9, SEVERITY_MISMATCH 2, UNCONFIRMED 10.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | 80% (8/10) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 1; the other 7 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 4/12: #666, #254, #267, #378 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | 100% (8/8) |
| Baseline: submitter-claimed severity vs final judging | 3/10 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 0.43 / 1.00, ARI 0.00 (n=8) |
| Duplicate clustering, text TF-IDF on the same reports | 0.50 / 0.08, ARI 0.02 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.45 / 0.25, ARI 0.28 |
| Median wall time to verdict per report | 444.4 s |
| Median wall time to a verified exploit | 383.0 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 685 / 1073 / 1449 / 206204 |
| Total tokens (prompt + completion) | 7,875,783 + 5,622,752 in 766 calls |
| Provider-reported cost (calls that reported it) | $9.75 (766/766 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (698), glm-5p3 (67), kimi-k3p1-pro-ultrafast (1) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**valid-bug** (1): exercises a valid issue's bug (likely a judging or label miss)

- #666: describes the currency/token unit mix-up in updateParticipation (M-1/M-2) with the right fix; gold label Invalid, probably for the impact claim and missing PoC

**oracle-gap** (3): the claimed call path runs, but it needs a trusted party to act or the measured loss is not one (oracle error)

- #254: claimRefund does accept a cancel-request signature, but the measured loss is user1's own deposit refunded after the group completed, which a non-winner is owed anyway; the lane named the Launch contract as the victim
- #267: the report is about the Move contract; the exploit has the trusted withdrawal address call withdraw(), its normal job, and the oracle measured that as a High theft
- #378: cancelling someone else's participation needs the backend signer to sign a request naming the attacker for the victim's userId; R1 only knows trusted admins acting on-chain

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| valid | 10 | 267,142 | 124,848 | $0.324 | $3.24 | 383 |
| invalid | 12 | 852,486 | 340,306 | $0.543 | $6.51 | 496 |
| invalid, flagged | 4 | 460,462 | 182,738 | $0.362 | $1.45 | 421 |
| invalid, UNCONFIRMED | 8 | 924,274 | 365,186 | $0.633 | $5.07 | 549 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 6 |
| 2 | 5 |
| 4 | 1 |

Winning lane: L02 5, L04 2, L05 2, L01 1, L09b1 1, L00 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| M-1 | 5 | 4 | #128 DUPLICATE_BY_TRACE, #184 UNCONFIRMED, #191 DUPLICATE_BY_TRACE, #231 DUPLICATE_BY_TRACE, #259 DUPLICATE_BY_TRACE |
| M-2 | 5 | 4 | #39 SEVERITY_MISMATCH, #175 UNCONFIRMED, #212 DUPLICATE_BY_TRACE, #252 DUPLICATE_BY_TRACE, #312 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 14 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED | Medium |  | 3 | 36 | 954.12 | 828968 | claim alignment: the report names no in-scope function, so a working exploit cannot be att |
| 31 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 438.06 | 876003 |  |
| 39 | duplicate (verified) | M-2 | Medium | High | SEVERITY_MISMATCH | Medium |  | 2 | 24 | 387.41 | 530328 |  |
| 128 | duplicate (verified) | M-1 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 2 | 24 | 602.0 | 528010 |  |
| 175 | duplicate (verified) | M-2 | Medium | High | UNCONFIRMED |  |  | 4 | 48 | 500.23 | 951616 |  |
| 184 | duplicate (verified) | M-1 | Medium | High | UNCONFIRMED |  |  | 4 | 48 | 544.04 | 913413 |  |
| 191 | duplicate (verified) | M-1 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 270.94 | 244458 |  |
| 212 | duplicate (verified) | M-2 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 292.84 | 267585 |  |
| 231 | canonical (gold) | M-1 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 378.5 | 258129 |  |
| 252 | duplicate (verified) | M-2 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 346.36 | 266698 |  |
| 254 | invalid (silver) |  | Invalid | High | SEVERITY_MISMATCH | Medium |  | 2 | 24 | 417.72 | 470723 |  |
| 259 | duplicate (verified) | M-1 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 300.68 | 231942 |  |
| 267 | invalid (silver) |  | Invalid | High | CONFIRMED | High |  | 4 | 48 | 609.05 | 736487 |  |
| 278 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 5 | 60 | 764.87 | 987714 |  |
| 312 | canonical (gold) | M-2 | Medium | High | DUPLICATE_BY_TRACE | Medium | 39 | 2 | 24 | 450.64 | 236424 |  |
| 378 | invalid (silver) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 39 | 2 | 24 | 424.45 | 450202 |  |
| 441 | invalid (silver) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 1239.02 | 1131272 |  |
| 455 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 518.8 | 965187 |  |
| 524 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 473.33 | 912988 |  |
| 530 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED | Medium |  | 2 | 24 | 422.72 | 500091 | claim alignment: the report names no in-scope function, so a working exploit cannot be att |
| 607 | invalid (silver) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 578.27 | 935561 |  |
| 666 | invalid (gold) |  | Invalid | High | DUPLICATE_BY_TRACE | Medium | 39 | 1 | 12 | 304.63 | 274736 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 19 | 1253 | 120022 | 1.33 |
| fix | 36 | 1122 | 1437 | 4.19 |
| lane | 664 | 1077 | 1440 | 2.32 |
| match | 28 | 1033 | 1663 | 1.48 |
| plan | 19 | 916 | 1046 | 4.05 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 71 s | 483 s |
| Wall time to verdict per report | 444 s | 850 s |
| Wall time to a verified exploit | 383 s | 535 s |

Sum over all calls (they overlap): 8,086.4 s recorded vs 56,227.5 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 39: 39, 128, 191, 212, 231, 252, 259, 312, 378, 666
- 254: 254
- 267: 267

Text TF-IDF over all reports (clusters with more than one member):

- 128: 128, 184
- 175: 175, 191, 212, 259, 312

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
