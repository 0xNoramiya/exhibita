# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "smoke", "ids": ["260", "391", "467", "576", "185"], "lanes": 8, "rounds": 4, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797513883.2002723, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 7.6}`

5 reports (4 valid: canonicals + duplicates, 1 judged invalid/low). Verdicts: UNCONFIRMED 5.

## Headline

| Metric | Value |
|---|---|
| Recall on valid issues (CONFIRMED or SEVERITY_MISMATCH) | 0% (0/4) |
| Recall, any fix-fail-verified exploit (incl. DUPLICATE_BY_TRACE) | 0% (0/4) |
| False confirmation rate on invalid reports | 0% (0/1)  |
| Severity agreement with final judging (verified exploits) | n/a (0/0) |
| Baseline: submitter-claimed severity vs final judging | 1/4 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | n/a / n/a, ARI n/a (n=0) |
| Duplicate clustering, text TF-IDF on the same reports | n/a / n/a, ARI n/a |
| Text TF-IDF over all reports (invalid ones as singletons) | n/a / n/a, ARI 1.00 |
| Median wall time to verdict per report | 2.5 s |
| Median wall time to a verified exploit | n/a s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 155 / 771 / 876 / 876 |
| Total tokens (prompt + completion) | 5,465 + 1,543 in 5 calls |
| Models served by Nexus Auto | deepseek-v4p1-flash-1214-ultrafast (4), glm-5p3 (1) |

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|
| H-1 | 1 | 0 | #260 UNCONFIRMED |
| M-3 | 1 | 0 | #391 UNCONFIRMED |
| M-4 | 1 | 0 | #467 UNCONFIRMED |
| M-6 | 1 | 0 | #576 UNCONFIRMED |

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 260 | canonical (gold) | H-1 | High | High | UNCONFIRMED |  |  |  |  | 2.71 |  |  |
| 391 | canonical (gold) | M-3 | Medium | High | UNCONFIRMED |  |  |  |  | 2.84 |  |  |
| 467 | canonical (gold) | M-4 | Medium | High | UNCONFIRMED |  |  |  |  | 2.36 |  |  |
| 576 | canonical (gold) | M-6 | Medium | High | UNCONFIRMED |  |  |  |  | 2.5 |  |  |
| 185 | invalid (verified) |  | Invalid | Medium | UNCONFIRMED |  |  |  |  | 2.22 |  |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 5 | 771 | 876 | 1.87 |

At a simulated 100 tok/s, the completion tokens alone would take 15.4 s of generation; the real recorded LLM time (sum over calls, which overlap) was 12.6 s.

## Clusters

Trace-based (canonical: members):


Text TF-IDF over all reports (clusters with more than one member):


Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
