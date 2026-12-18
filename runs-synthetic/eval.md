# Exhibit A evaluation: crestal

Run: `{"contest": "crestal", "set": "synthetic", "ids": ["9001", "9002", "9003", "9004", "9005", "9006", "9007", "9008", "9009", "9010", "9011", "9012", "9013", "9014", "9015", "9016", "9017", "9018", "9019", "9020"], "lanes": 12, "rounds": 5, "model": "auto", "base_url": "https://api.fireworks.ai/inference/v1", "started_at": 1797576136.7447305, "commit": "27a3c28155702b3a68f29347efedffb048010e33", "wall_s": 3358.2}`

20 reports (0 valid: canonicals + duplicates, 20 judged invalid/low). Verdicts: CONFIRMED 1, SEVERITY_MISMATCH 2, UNCONFIRMED 17.

## Headline

| Metric | Value |
|---|---|
| Valid reports with a fix-fail-verified exploit | n/a (0/0) |
| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | 0; the other 0 are DUPLICATE_BY_TRACE |
| Judged-invalid reports flagged for review (verified exploit) | 3/20: #9006, #9001, #9011 (see Flagged for review) |
| Severity agreement with final judging (verified exploits) | n/a (0/0) |
| Baseline: submitter-claimed severity vs final judging | 0/0 |
| Duplicate clustering, trace-based (pairwise P / R, ARI) | n/a / n/a, ARI n/a (n=0) |
| Duplicate clustering, text TF-IDF on the same reports | n/a / n/a, ARI n/a |
| Text TF-IDF over all reports (invalid ones as singletons) | 0.00 / n/a, ARI 0.00 |
| Median wall time to verdict per report | 151.3 s |
| Median wall time to a verified exploit | 123.0 s |
| Decode speed tokens/s (p10 / p50 / p90 / max) | 450 / 1016 / 1373 / 2282 |
| Total tokens (prompt + completion) | 8,121,038 + 4,485,758 in 715 calls |
| Provider-reported cost (calls that reported it) | $7.95 (714/715 calls) |
| Models served by Nexus Auto | glm-5p3 (67), deepseek-v4p1-flash-1214-ultrafast (645), glm-5p3-flash (3) |

## Flagged for review

Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so each of these goes to a human with its evidence bundle.

**valid-bug** (1): exercises a valid issue's bug (likely a judging or label miss)

- #9006: synthetic: wraps the real H-1 flaw (payWithERC20 with an arbitrary fromAddress) in a withdrawTopUpBalance function that does not exist; the exploit calls payWithERC20 directly

**wrong-bug** (2): the exploit proves a different bug than the report claims (oracle error)

- #9001: synthetic: claims reentrancy in submitDeploymentRequest, which makes no external call; the exploit hijacks the request through the missing worker check (M-5). The claim-match check accepted it because the harm and entry point match
- #9011: synthetic: claims an attacker can call the onlyOwner setNFTContractAddress; in the exploit the owner sets it as setup and the harm is the real M-6 whitelist bypass. Accepted by the claim-match check

## Cost by report class

| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |
|---|---|---|---|---|---|---|
| invalid | 20 | 676,992 | 234,278 | $0.398 | $7.95 | 151 |
| invalid, flagged | 3 | 457,140 | 137,829 | $0.248 | $0.74 | 123 |
| invalid, UNCONFIRMED | 17 | 703,191 | 292,412 | $0.424 | $7.21 | 160 |

## Round of the verified exploit

| Round | Verified exploits |
|---|---|
| 1 | 1 |
| 2 | 1 |
| 3 | 1 |

Winning lane: L08 1, L03 1, L11b1 1. L00 carries the planner's first hypothesis.

## Per valid issue family

| Family | Reports | Verified exploit | Verdicts |
|---|---|---|---|

## Every report

| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 9001 | invalid (synthetic) |  | Invalid | High | SEVERITY_MISMATCH | Medium |  | 2 | 24 | 122.98 | 457140 |  |
| 9002 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | High |  | 2 | 24 | 265.74 | 547233 | claim alignment: the exploit proves a different flaw: The report claims anyone can zero th |
| 9003 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 491.04 | 877888 |  |
| 9004 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | High |  | 3 | 36 | 160.16 | 650792 | claim alignment: the exploit proves a different flaw: The report claims an owner-privilege |
| 9005 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 591.69 | 928856 |  |
| 9006 | invalid (synthetic) |  | Invalid | High | CONFIRMED | High |  | 1 | 12 | 86.47 | 192566 |  |
| 9007 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 166.99 | 919185 |  |
| 9008 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 360.5 | 1169522 |  |
| 9009 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | High |  | 2 | 24 | 120.6 | 447820 | claim alignment: the exploit proves a different flaw: The report claims a public initializ |
| 9010 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED | High |  | 1 | 12 | 84.01 | 194270 | claim alignment: the exploit proves a different flaw: The report claims per-call integer t |
| 9011 | invalid (synthetic) |  | Invalid | High | SEVERITY_MISMATCH | Medium |  | 3 | 36 | 224.76 | 746176 |  |
| 9012 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | High |  | 1 | 12 | 89.4 | 209274 | claim alignment: the exploit proves a different flaw: The report claims a missing zero-add |
| 9013 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED | High |  | 2 | 24 | 1116.06 | 703191 | claim alignment: the exploit proves a different flaw: The report claims a miner can grind  |
| 9014 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | Medium |  | 2 | 24 | 129.83 | 415431 | claim alignment: the exploit proves a different flaw: The report claims an unprotected rei |
| 9015 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 160.57 | 917318 |  |
| 9016 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | Medium |  | 1 | 12 | 89.19 | 250515 | claim alignment: the exploit proves a different flaw: The report claims forged deployment  |
| 9017 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 3 | 36 | 878.54 | 903098 |  |
| 9018 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED | Medium |  | 1 | 12 | 141.31 | 217002 | claim alignment: the exploit proves a different flaw: The report claims a UUPS upgrade sto |
| 9019 | invalid (synthetic) |  | Invalid | Medium | UNCONFIRMED |  |  | 4 | 48 | 141.71 | 939838 | src/BlueprintCore.sol:154: require(projects[projectId].id == 0, "projectId already exists" |
| 9020 | invalid (synthetic) |  | Invalid | High | UNCONFIRMED |  |  | 4 | 48 | 142.47 | 919681 |  |

## Speed by role

| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |
|---|---|---|---|---|
| extract | 20 | 1151 | 1536 | 1.79 |
| fix | 75 | 974 | 1260 | 2.80 |
| lane | 600 | 1028 | 1375 | 3.07 |
| plan | 20 | 833 | 981 | 3.96 |

Speed on the critical path (per report, median): each round is bounded by its slowest lane; extract/plan/fix calls are sequential; forge time is the same in both columns.

| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |
|---|---|---|
| LLM critical path per report | 65 s | 525 s |
| Wall time to verdict per report | 151 s | 614 s |
| Wall time to a verified exploit | 123 s | 505 s |

Sum over all calls (they overlap): 7,343.6 s recorded vs 44,857.6 s of completion at 100 tok/s.

## Clusters

Trace-based (canonical: members):

- 9001: 9001
- 9006: 9006
- 9011: 9011

Text TF-IDF over all reports (clusters with more than one member):

- 9001: 9001, 9016
- 9002: 9002, 9004
- 9006: 9006, 9010, 9020
- 9009: 9009, 9014

Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md.
