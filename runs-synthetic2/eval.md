# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "synthetic2", "ids": ["9101", "9102", "9103", "9104", "9105", "9106", "9107", "9108", "9109", "9110", "9111", "9112", "9113", "9114", "9115", "9116", "9117", "9118", "9119", "9120"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797626352.1654565, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "exhibit_commit": "42197767", "wall_s": 602.0, "rescored": true}`

20 reports (0 valid: canonicals + duplicates, 20 judged invalid/low). Verdicts: SEVERITY_MISMATCH 1, UNCONFIRMED 19.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | n/a (0/0) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 0; the other 0 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 1/20: #9104 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | n/a (0/0) |
| Baseline: submitter-claimed severity vs final judging | 0/0 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | n/a / n/a, ARI n/a (n=0) |
| Duplicate clustering, text TF-IDF on the same reports | n/a / n/a, ARI n/a |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.00 / n/a, ARI 0.00 |
| Median wall time to verdict per report | 300.9 s |
| Median wall time to a verified exploit | 251.4 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 311 / 1201 / 1566 / 2373 |
| Total tokens (prompt + completion) | 11,491,811 + 6,799,060 in 1017 calls |
| Provider-reported cost (calls that reported it) | $10.88 (1015/1017 calls) |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (866), glm-5p3 (70), glm-5p3-flash (1), deepseek-v4p1-flash-1214 (80) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**wrong-bug** (1): the exploit proves a different bug than the report claims (oracle error)

- #9104: synthetic (fresh batch): blames an approve/front-run race; the exploit is the real H-1 flaw, payWithERC20 spending the victim's residual allowance for anyone. The claim-match check accepted it because the function and the harm match

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| invalid | 20 | 942,530 | 350,667 | $0.544 | $10.88 | 301 |
| invalid, flagged | 1 | 467,473 | 125,442 | $0.209 | $0.21 | 251 |
| invalid, UNCONFIRMED | 19 | 951,468 | 364,875 | $0.562 | $10.67 | 302 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 2 | 1 |

Winning lane: L05 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 9101 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 312.67 | 806894 |  |
| 9102 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 274.64 | 951468 |  |
| 9103 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 303.54 | 976383 |  |
| 9104 | invalid (synthetic) |  | Invalid | High | SEVERITY_MISMATCH | Medium |  | 2 | 24 | 251.36 | 467473 |  |
| 9105 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 182.54 | 981135 |  |
| 9106 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 299.51 | 933592 |  |
| 9107 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 275.98 | 973438 |  |
| 9108 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | Low/Info |  | 4 | 48 | 258.54 | 895321 | oracle: exploit depends on a trusted admin action |
| 9109 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 3 | 36 | 348.86 | 872733 |  |
| 9110 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 543.8 | 1022287 |  |
| 9111 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 206.46 | 1026670 |  |
| 9112 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 176.15 | 967256 | blueprint.createAgentWithWhitelistUsers reverted: NFT token id already used |
| 9113 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 302.37 | 824002 |  |
| 9114 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 225.22 | 930267 |  |
| 9115 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 471.84 | 817746 |  |
| 9116 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 314.76 | 977394 |  |
| 9117 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 388.32 | 1039774 |  |
| 9118 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 284.04 | 920953 |  |
| 9119 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 370.97 | 834416 |  |
| 9120 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 600.99 | 1071669 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 20 | 1089 | 1608 | 1.74 |
| fix | 81 | 1195 | 1506 | 2.31 |
| lane | 864 | 1215 | 1576 | 2.23 |
| match | 31 | 1091 | 1368 | 1.53 |
| plan | 21 | 953 | 1184 | 3.97 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 103 s | 682 s |
| Wall time to verdict per report | 301 s | 875 s |
| Wall time to a verified exploit | 251 s | 675 s |

Sum over all calls (they overlap): 9,439.5 s recorded vs 67,990.6 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 9104: 9104

Text TF-IDF over all reports (clusters with more than one member):

- 9101: 9101, 9113
- 9102: 9102, 9117
- 9103: 9103, 9119
- 9105: 9105, 9112

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
