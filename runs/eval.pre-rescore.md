# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "default", "ids": ["96", "108", "112", "149", "185", "201", "205", "213", "225", "230", "256", "260", "268", "277", "278", "293", "391", "406", "420", "434", "442", "446", "456", "467", "485", "509", "526", "538", "576", "579", "580"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797529796.899728, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 1237.0}`

31 reports (23 valid: canonicals + duplicates, 8 judged invalid/low). Verdicts: CONFIRMED 5, DUPLICATE_BY_TRACE 19, SEVERITY_MISMATCH 3, UNCONFIRMED 4.

## Headline

| Metric | Value |
|---|---|
| Recall on valid issues (CONFIRMED or SEVERITY_MISMATCH) | 26% (6/23) |
| Recall, any fix-fail-verified exploit (incl. DUPLICATE_BY_TRACE) | 96% (22/23) |
| False confirmation rate on invalid reports | 62% (5/8) flagged: #293, #434, #538, #579, #580 |
| Severity agreement with final judging (verified exploits) | 82% (18/22) |
| Baseline: submitter-claimed severity vs final judging | 12/23 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | 1.00 / 1.00, ARI 1.00 (n=22) |
| Duplicate clustering, text TF-IDF on the same reports | 1.00 / 0.30, ARI 0.41 |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.92 / 0.30, ARI 0.43 |
| Median wall time to verdict per report | 88.5 s |
| Median wall time to a verified exploit | 87.2 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 414 / 786 / 1190 / 8653 |
| Total tokens (prompt + completion) | 5,868,009 + 2,827,091 in 558 calls |
| Provider-reported cost (calls that reported it) | $3.52 (428/558 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (506), glm-5p3 (52) |

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| H-1 | 5 | 5 | #260 CONFIRMED, #277 DUPLICATE_BY_TRACE, #406 DUPLICATE_BY_TRACE, #442 DUPLICATE_BY_TRACE, #526 DUPLICATE_BY_TRACE |
| M-1 | 1 | 0 | #205 UNCONFIRMED |
| M-2 | 1 | 1 | #225 SEVERITY_MISMATCH |
| M-3 | 5 | 5 | #112 CONFIRMED, #268 DUPLICATE_BY_TRACE, #391 DUPLICATE_BY_TRACE, #420 DUPLICATE_BY_TRACE, #456 DUPLICATE_BY_TRACE |
| M-4 | 1 | 1 | #467 CONFIRMED |
| M-5 | 5 | 5 | #108 SEVERITY_MISMATCH, #149 DUPLICATE_BY_TRACE, #213 DUPLICATE_BY_TRACE, #446 DUPLICATE_BY_TRACE, #509 DUPLICATE_BY_TRACE |
| M-6 | 5 | 5 | #96 SEVERITY_MISMATCH, #201 DUPLICATE_BY_TRACE, #278 DUPLICATE_BY_TRACE, #485 DUPLICATE_BY_TRACE, #576 DUPLICATE_BY_TRACE |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 96 | duplicate (verified) | M-6 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 16 | 223.69 | 346361 |  |
| 108 | duplicate (verified) | M-5 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 16 | 214.6 | 334861 |  |
| 112 | duplicate (verified) | M-3 | Medium | Medium | CONFIRMED | Medium |  | 1 | 16 | 132.03 | 394281 |  |
| 149 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 16 | 98.23 | 299847 |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 2 | 32 | 343.82 | 687651 |  |
| 201 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 16 | 251.3 | 339560 |  |
| 205 | canonical (gold) | M-1 | Medium | Medium | UNCONFIRMED |  |  | 3 | 36 | 250.03 | 649240 | blueprint.createProjectIDAndDeploymentRequest reverted: projectId already exists |
| 213 | duplicate (verified) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 87.18 | 212685 |  |
| 225 | canonical (gold) | M-2 | Medium | High | SEVERITY_MISMATCH | Low/Info |  | 1 | 12 | 356.5 | 311409 |  |
| 230 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED | High |  | 3 | 36 | 243.63 | 594506 | claim alignment: report is about ['initialize'], exploit touches ['approve', 'balanceof',  |
| 256 | invalid (gold) |  | Invalid | Invalid | UNCONFIRMED | Medium |  | 1 | 12 | 91.71 | 189532 | claim alignment: the report names no in-scope function, so a working exploit cannot be att |
| 260 | canonical (gold) | H-1 | High | High | CONFIRMED | High |  | 1 | 12 | 76.93 | 202822 |  |
| 268 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 87.15 | 195072 |  |
| 277 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 81.25 | 165041 |  |
| 278 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 210.06 | 199239 |  |
| 293 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 240.99 | 220730 |  |
| 391 | canonical (gold) | M-3 | Medium | High | DUPLICATE_BY_TRACE | High | 112 | 1 | 12 | 94.76 | 211993 |  |
| 406 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 79.88 | 199068 |  |
| 420 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 84.77 | 232170 |  |
| 434 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 83.09 | 228362 |  |
| 442 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 133.74 | 179109 |  |
| 446 | duplicate (verified) | M-5 | Medium | High | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 77.55 | 217593 |  |
| 456 | duplicate (verified) | M-3 | Medium | High | DUPLICATE_BY_TRACE | Medium | 112 | 1 | 12 | 88.13 | 241674 |  |
| 467 | canonical (gold) | M-4 | Medium | High | CONFIRMED | High |  | 1 | 12 | 73.1 | 248048 |  |
| 485 | duplicate (verified) | M-6 | Medium | Medium | DUPLICATE_BY_TRACE | Low/Info | 96 | 1 | 12 | 69.69 | 225406 |  |
| 509 | canonical (gold) | M-5 | Medium | Medium | DUPLICATE_BY_TRACE | Medium | 108 | 1 | 12 | 78.8 | 256854 |  |
| 526 | duplicate (verified) | H-1 | High | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 72.48 | 182285 |  |
| 538 | invalid (verified) |  | Invalid | Medium | CONFIRMED | Medium |  | 1 | 12 | 74.96 | 205122 |  |
| 576 | canonical (gold) | M-6 | Medium | High | DUPLICATE_BY_TRACE | Medium | 96 | 1 | 12 | 88.55 | 249396 |  |
| 579 | invalid (verified) |  | Invalid | Medium | DUPLICATE_BY_TRACE | Medium | 538 | 1 | 12 | 72.01 | 271746 |  |
| 580 | invalid (gold) |  | Invalid | High | DUPLICATE_BY_TRACE | High | 260 | 1 | 12 | 106.65 | 203437 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 31 | 859 | 1451 | 1.37 |
| fix | 36 | 861 | 1294 | 5.83 |
| lane | 460 | 783 | 1176 | 5.97 |
| plan | 31 | 711 | 1059 | 4.79 |

At a simulated 100 tok/s, the completion tokens alone would take 28,270.9 s of generation; the real recorded LLM time (sum over calls, which overlap) was 5,574.5 s.

## Clusters

Trace-based (canonical: members):

- 96: 96, 201, 278, 434, 485, 576
- 108: 108, 149, 213, 446, 509
- 112: 112, 268, 391, 420, 456
- 225: 225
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
