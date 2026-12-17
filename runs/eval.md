# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "default", "ids": ["391", "185"], "lanes": 8, "rounds": 4, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797515682.741484, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 717.6}`

2 reports (1 valid: canonicals + duplicates, 1 judged invalid/low). Verdicts: SEVERITY_MISMATCH 1, UNCONFIRMED 1.

## Headline

| Metric | Value |
|---|---|
| Recall on valid issues (CONFIRMED or SEVERITY_MISMATCH) | 100% (1/1) |
| Recall, any fix-fail-verified exploit (incl. DUPLICATE_BY_TRACE) | 100% (1/1) |
| False confirmation rate on invalid reports | 0% (0/1)  |
| Severity agreement with final judging (verified exploits) | 100% (1/1) |
| Baseline: submitter-claimed severity vs final judging | 0/1 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | n/a / n/a, ARI n/a (n=1) |
| Duplicate clustering, text TF-IDF on the same reports | n/a / n/a, ARI n/a |
| Text TF-IDF over all reports (invalid ones as singletons) | n/a / n/a, ARI 1.00 |
| Median wall time to verdict per report | 483.4 s |
| Median wall time to a verified exploit | 249.6 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 108 / 892 / 1308 / 9842 |
| Total tokens (prompt + completion) | 540,396 + 305,700 in 46 calls |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (31), glm-5p3 (15) |

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| M-3 | 1 | 1 | #391 SEVERITY_MISMATCH |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 391 | canonical (gold) | M-3 | Medium | High | SEVERITY_MISMATCH | Medium |  | 1 | 8 | 249.63 | 488625 |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 32 | 717.14 | 844862 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 2 | 9842 | 9842 | 2.33 |
| fix | 1 | 947 | 947 | 5.15 |
| lane | 40 | 816 | 1190 | 7.90 |
| plan | 3 | 985 | 1458 | 3.98 |

At a simulated 100 tok/s, the completion tokens alone would take 3,057.0 s of generation; the real recorded LLM time (sum over calls, which overlap) was 1,302.8 s.

## Clusters

Trace-based (canonical: members):

- 391: 391

Text TF-IDF over all reports (clusters with more than one member):


Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
