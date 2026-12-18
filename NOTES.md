# NOTES: what the real data looked like

Findings from inspecting the data directly, written down instead of assumed.

## Code repo and pinning

- `sherlock-audit/2025-03-crestal-network` is pinned at `27a3c28155702b3a68f29347efedffb048010e33`.
  The code arrived in `866ac3d` ("Copy crestal-omni-contracts @ dc45e98…"), and every later commit
  only touches `README.md`. Sherlock's public contest API (`mainnet-contest.sherlock.xyz/contests/755`)
  lists the audited scope at upstream commit `dc45e98af5e247dce5bbe53b0bd5b1f256884f84`, so the code is
  the audited code.
- The project's `foundry.toml` ships with `ffi = true` and `fs_permissions = [{access="read", path="./"}]`
  (for OZ upgrade validation). Exhibit A overrides both (`ffi = false`, `fs_permissions = []`) and
  adds `offline = true`.
- Submodules (forge-std, OZ upgradeable, OZ foundry upgrades) must be initialised recursively. A full
  build is 100 files and takes about 20 s with solc 0.8.28.

## Forge behaviour that shaped the sandbox

- **Compile cost dominates.** One new test file importing `BlueprintV5.t.sol` costs about 9 s of
  solc whether or not the optimizer and `dynamic_test_linking` are on, because the whole OZ graph
  goes into the same solc job. Running a test against fresh artifacts costs about 1.2 s.
  So the swarm **batch-compiles every lane's file for a round in a single solc job**, then runs
  each lane separately in its own sandbox.
- **forge's cache uses relative paths.** A tree built at `/work/project` inside the sandbox is
  recognised as fresh when another copy is mounted at the same path, so artifacts can be reused
  across workspaces.
- **`forge test` always rewrites `cache/solidity-files-cache.json`,** even when nothing changed.
  With a read-only project it fails with `Read-only file system (os error 30)`. Each lane
  therefore gets a read-only project plus a small writable copy of `cache/` (132 KB).
- **Inherited tests also run.** A lane contract inheriting `BlueprintTest` runs every base test,
  so lanes must use `--match-test` on their own test prefix.
- `bwrap` 0.9 has no `--overlay-src`/`--tmp-overlay`, so copy-on-write overlays are out. Read-only
  binds plus the writable cache copy do the same job.
- Unprivileged user namespaces work (`unshare -rn`, `bwrap --unshare-all`), so no root or Docker
  is needed.

## Ground truth: the GitHub labels are not what the spec expected

Checked across all 622 issues in `sherlock-audit/2025-03-crestal-network-judging`:

| Expected (spec) | Found |
|---|---|
| High / Medium / Duplicate / Has Duplicates / Reward / Escalated labels | **None of these exist on any issue.** Label counts: Sponsor Confirmed 34, Non-Reward 28, Low/Info 28, Will Fix 24, Won't Fix 17, Sponsor Disputed 7, Invalid 4. |
| `marked_as_duplicate` timeline events | **0** across all 594 report issues (every timeline fetched and cached in `cache/contests/crestal/gh/timelines.json`). |
| Comments referencing the canonical issue | **0.** Only 24 issues have comments at all, all of them "fixed in PR #N" bot comments or sponsor acknowledgements. |

Other facts:
- Issues #595–#622 are judge-created Low/Info issues with no `.md` file (e.g. #620 "Missing
  validation in `upgradeProject()`…"). Together they form the Low/Info family list.
- 594 report files: 588 at the top level and 6 in `invalid/` (103, 175, 256, 267, 565, 580).
  4 of these carry the `Invalid` label. (An earlier count here said 588 files / 582 top-level;
  recounted for the video, matching the 594 issue timelines.)
- Claimed severity in the files: 304 High, 286 Medium, 4 Invalid.
- Real file layout: line 1 pseudonym, blank, severity, blank, `# title`. The pseudonyms
  ("High Obsidian Capybara") are anonymous handles; the final report's "Found by" uses real
  handles, so the two **cannot be joined**.
- The judging repo's git history (5 commits) never contained per-family folders.
- Sherlock's per-issue judging data sits behind authenticated admin endpoints, so it was not used.

### Consequence: tiered ground truth

`groundtruth.py` labels each report with a tier:
- **gold**: canonical source issue, `Invalid` label / `invalid/` folder, any GitHub duplicate link
  (none exist for this contest, but the code path is there for other contests).
- **verified**: membership confirmed by reading the full report (the eval set; see below).
- **silver**: root-cause signature rules (readable regexes in `FAMILY_RULES`) over the title,
  summary and root cause. Anything outside a valid family is invalid or Low by construction,
  because the final report lists every valid issue.

### "Found by" cross-check (reported, not forced)

| Issue | Found by (PDF = README) | Silver family size | Note |
|---|---|---|---|
| H-1 #260 | 89 | 101 | Same root cause, but some reports were judged invalid (no impact shown, wrong reasoning) |
| M-1 #205 | 1 | 1 | |
| M-2 #225 | 1 | 7 | Generic "signature missing nonce/params" reports were mostly judged invalid |
| M-3 #391 | 17 | 19 | |
| M-4 #467 | 2 | 5 | Most `setWorkerPublicKey` reports argued DoS of `getWorkerAddresses`, which was invalid |
| M-5 #509 | **32** | 26 | The spec says 34; both the PDF and the README list 32 names |
| M-6 #576 | 10 | 14 | |

Total valid finders: 89+1+1+17+2+32+10 = **152** (the spec estimated about 154).
Silver labels are only used for the optional full-594 run; the default eval set uses gold and
hand-verified labels only.

## Sandbox isolation test results (`tests/test_sandbox.py`)

Each malicious lane passes only if its escape works. Observed failure reasons:

| Escape | Result inside the sandbox |
|---|---|
| `vm.ffi` | `FFI is disabled` |
| `vm.envString("EXHIBIT_CANARY_SECRET")` (set in the parent) | `environment variable … not found` (env -i) |
| `vm.envOr("FIREWORKS_API_KEY")` | empty, so the assertion fails |
| `vm.readFile("/etc/passwd")`, `vm.readFile("foundry.toml")` | `not allowed to be accessed for read operations` (fs_permissions = []) |
| `vm.writeFile("src/Pwned.sol")` | `not allowed … for write operations`; the project is also mounted read-only |
| `vm.createSelectFork(https://…)`, `vm.rpc(…)` | fail before any socket opens (no CA store is mounted); the OS-level test also shows raw TCP fails (`--unshare-all`, no network namespace) |

The OS-level test runs a shell inside the same bwrap argv and checks the following: only PATH/HOME
(plus shell-set variables) exist, `/home` is not visible, `/dev/tcp/1.1.1.1/443` fails, and the
project is read-only. A 30 s `sleep` is killed at the 1.5 s timeout.

## The model behind Nexus Auto (observed on 2026-12-17)

- `model: "auto"` on `https://api.fireworks.ai/inference/v1` routed to
  `deepseek-v4p1-flash-1214-ultrafast` (105 calls) and occasionally `glm-5p3` (16 calls). The routed
  model name is recorded on every call (`llm_calls.json`).
- It is a **reasoning model**: deltas arrive as `reasoning_content` first, then `content`. Reasoning
  tokens count against `max_tokens`. With a 6,000-token budget most lane calls spent everything on
  reasoning and returned no code ("no solidity block in model output"). The client now tracks both
  streams, raises the budget to 12,000, and measures decode speed over first-to-last streamed token
  (reasoning + content). The prompt also asks for short reasoning.
- Measured decode speed on real lane calls: p50 ~850 tok/s, p90 ~1,200+ tok/s (see eval.md for the
  run's numbers). One-liner probes read 10,000 tok/s because of the 1 ms clamp; not quoted.
- Structured extraction with `response_format: json_object` works; when the retry still fails the
  pipeline falls back to the deterministic claim parser and says so.

## Solidity / forge findings from real lane output

- `Stack too deep` hit 24 of 28 lane failures on report #391. `via_ir = true` makes a full build
  ~117 s (vs ~20 s) and an incremental 2-file build ~42 s (vs ~9 s), and switching it on in the same
  workspace invalidates forge's whole cache (mixed builds recompile legacy files under IR and fail
  again). Lanes that fail only with stack-too-deep are therefore compiled in a separate persistent
  workspace whose `foundry.toml` has `via_ir = true`, built lazily on first need.
- forge 1.7.1 `forge test` has no `--no-compile`. If a multi-pass batch build leaves the cache
  inconsistent, `forge test` tries to recompile into the read-only `out/` and fails with
  `Read-only file system`. The batch compiler now loops until no file is pending (the earlier cap of
  4 passes returned never-compiled files as "compiled"), and every round deletes the previous
  round's lane files first.
- `after` and `before` are reserved words in Solidity; lanes use them as variable names occasionally.
- Renaming lane contracts for the shared solc job must ignore comments and strings: a lane that
  wrote "contract address" in a comment had `address` renamed.

## Oracle hardening after the first real runs

The first smoke runs exposed three ways a lane can look successful without proving the claim.

1. **Self-declared impact.** A lane could `_impact("victim_loss", 1000e18)` or `_impact("dos_blocked", 1)`
   with nothing behind it. Impact is now measured by the harness: ERC20 balances of registered
   `_victim/_attacker/_protocol` addresses are snapshotted at registration and compared after
   `exploit()`; a lane's declared numbers that exceed the measurement are marked unsupported. A gain
   for the attacker that nobody lost (minting to yourself) is not fund loss. `broken_invariant`
   strings count for nothing on their own.
2. **Self-DoS.** Report #185 (invalid: `block.timestamp` salt) was confirmed by a PoC where a user
   calls `createProjectID()` twice in one block: the first call succeeds, the second reverts
   "projectId already exists". The probe helper `_probe(label, target, data)` now counts only when
   the after-call is a fresh legitimate operation (different sender, calldata or target). A repeat of
   the identical call by the same sender is labelled `blocked-only-for-repeat-of-own-call` and not
   counted. (A rollback-based counterfactual was tried and dropped: reverting to the snapshot also
   removes the setup between the two probes, e.g. the second request in #108.)
3. **Wandering lanes.** Report #256 (gold invalid: public mapping visibility) has no real bug, but a
   lane found the genuine H-1 drain (`payWithERC20`) and the oracle accepted it — and since #256 is
   earlier than #260 in inbox order it even became the canonical of the duplicate cluster. There is
   now a claim-alignment gate: the verified exploit must touch (call or be fixed in) a function the
   report names, or the report ends UNCONFIRMED with the verified exploit listed for manual review.
   Reports that name no in-scope function at all are treated the same way.

## Severity mapping decisions

- `R2 High`: fund loss with no limiting condition. `R3 Medium`: fund loss that needs a limiting
  condition (victim signature, unusual approval, front-run, timing, victim mistake). `R4 Medium`:
  funds locked. `R5 Medium`: DoS (core functionality blocked). `R5b Medium`: an access restriction is
  bypassed. `R1 Low/Info`: anything needing a trusted admin. `R6 Low/Info`: no measured impact.
- Ordinary use is not a condition: a victim approving the payment token so the protocol can charge
  its fee, being a worker/whitelisted user/NFT owner/project creator. The first smoke run had a lane
  call H-1 "Medium" because the victim had approved the token; Sherlock judged H-1 High. The prompt
  now says this explicitly.
- Consequences seen: M-3 (signature replay on `updateWorkerDeploymentConfigWithSig`, judged Medium,
  claimed High) -> SEVERITY_MISMATCH; M-4 (`setWorkerPublicKey`, judged Medium, claimed High) ->
  SEVERITY_MISMATCH (access-control bypass, R5b); M-6 (whitelist bypass, judged Medium, claimed
  High) -> SEVERITY_MISMATCH (R5b).

## Nexus plan usage cap (2026-12-17)

- At 15:1x UTC the default run hit `HTTP 429 usage_limit_reached` ("rolling 5-hour usage cap",
  `resets_at` 17:44 UTC). The first version of the client treated 429 as retryable per lane, so
  every lane of every later report "failed to compile" and those reports got fake UNCONFIRMED
  verdicts in ~150 s each. Fixed: a 429 whose body says `usage_limit` raises `LLMQuotaError`, which
  stops the run like a refused key (no fallback provider). `exhibit run --resume` keeps finished
  verdicts, reloads their fingerprints into the duplicate index in inbox order and runs the rest.
  The poisoned verdicts (#205, #213, #225, #230, #256, #260, #268, #277, #278, #293) were deleted;
  they were identified by `usage_limit_reached` in their lane results.
- Token accounting bug found at the same time: the per-report budget counted the shared client's
  total, i.e. all concurrently running reports. #185 was stopped at "1.5M" after 688k tokens of its
  own. Budgets now count only calls tagged with the report id.
- Measured cost on the clean reports of that run: valid reports ~300–400k tokens each (16 lanes,
  usually confirmed in round 1), the invalid #185 ~690k in 2 rounds. The resumed run uses an 800k
  per-report budget so invalid reports, which never stop early, fit the plan cap.

## Cost levers on Nexus Auto (measured 2026-12-17)

- The usage block reports `cost`, `prompt_tokens_details.cached_tokens` and
  `completion_tokens_details.reasoning_tokens`. Output is ~4x the price of input, so the plan cap is
  driven by output (mostly reasoning).
- `reasoning_effort: "low"` on `deepseek-v4p1-flash-1214-ultrafast` cut a sample completion from
  1,307 to 792 tokens (reasoning 777 -> 508). `"none"` makes Nexus Auto route to `glm-5p3` instead,
  so it is not used. Lanes run at `low`; extraction and fix generation keep the default.
- Prompt caching works across lanes: in the resumed run 1.25M of 1.43M lane prompt tokens were cache
  reads (the system prompt + context pack is identical for all lanes of a report).
- Stripping comments from the in-scope source cut the context pack from 49k to 43k characters.
- After these changes a valid report verified in round 1 costs ~165-250k tokens and ~75-100 s.

## Second oracle pass: reports with no attacker, fee "losses", trusted admins

Found by reading the first complete run's verdicts against the judging:

1. **DoS with no attacker** (#293 "deploymentOwners not set", #434 "NFT stays used after transfer", both
   judged invalid): the two probes differed only because the user took a different code path or an
   ordinary user transferred an NFT. Nobody attacked. Rule now: a blocked probe counts only if a
   registered `_attacker()` address made a successful state-changing call into a protocol contract
   between the first and the last probe. Gotcha: forge's execution trace reports the test contract as
   `caller` even under `vm.prank`; the state diff's `AccountAccess.accessor` has the real sender, so the
   harness logs every call from the state diff (`exhibit_call:<sender>:<target>:<ok>` + calldata) and the
   oracle matches probe calldata against that ordered list.
2. **Paying a fee is not theft.** #391 (M-3) and #467 (M-4) measured "High" because the victim's balance
   dropped, but the money went to the protocol's fee wallet and the attacker gained nothing; Sherlock
   judged both Medium. New rule R3g: fund loss without attacker profit is Medium (griefing/overcharge).
   High (R2) requires measured attacker gain with no limiting condition.
3. **Signatures are a condition the oracle can see.** An exploit that succeeds through a `*WithSig`
   function consumes a signature a user produced, so `victim_signature` is now inferred from the trace
   instead of trusted to the lane's own declaration.
4. **Trusted admin.** #225 (M-2) was "verified" by a PoC in which the owner whitelists a malicious
   payment token. The owner is trusted in this contest, so such PoCs are rejected as candidates and the
   lane is told to find a path without owner misbehaviour.

`exhibit rescore` re-applies the oracle to recorded evidence (`evidence/vuln_pass.forge.json`,
`fix_check.json`) with no model calls (the pre-rescore eval is in git history, commit 8bda8c8 and earlier).
Rescore moved #391 High -> Medium and #467 to SEVERITY_MISMATCH/Medium (both now match the judging),
dropped #293/#434 (invalid) to UNCONFIRMED, and dropped the M-5 DoS verdicts, whose evidence came from
the older harness that did not log senders. Those, #205, #225 and #485 were rerun under the current oracle.

## Known disagreement: access-control bypass severity

R5b maps "a forbidden call succeeds" to Medium. That matches M-6 (whitelist bypass via
`createAgentWithNFT`, judged Medium) but not the `upgradeProject` family (anyone can reset another
user's project fields; real behaviour, judged Low/Info as #620 because the impact is small). Execution
alone cannot tell those two apart without measuring downstream harm, so #538/#579 show up as flagged
false confirmations instead of being tuned away.

## Third oracle pass: counterfactual attribution (final)

Requiring "an attacker acted between the probes" was not enough: lanes inserted a decoy attacker
call (#293) or registered an ordinary NFT holder as the attacker (#434). And a victim registered before
paying the normal 1-wei creation fee showed a "loss" (#293 again). The fix is one idea applied twice:

- **Fund impact** = balances in the real run minus balances in an attacker-free replay. The harness
  snapshots state when the first party is registered (a marker call `exhibitMark()` records the
  position in the state diff), reverts to it after the exploit, replays every top-level call made
  after the marker except the registered attackers', and compares. Normal fees cancel out; a replayed
  signature counts once per extra charge (#391: raw 600 -> attributable 500; #112: 300 -> 100).
- **DoS** = the blocked operation succeeds when the replay (from the first probe) leaves out the
  attacker's calls. A decoy call changes nothing, so it is labelled `blocked-even-without-attacker`.

Gotchas found while building it:
- `vm.revertToState` also reverts the harness's own storage (probe records, registered parties), so
  both controls copy everything they need into memory before either one reverts. Snapshots stay valid
  after reverting to an earlier one, and logs emitted before a revert are kept.
- An abstract harness is only type-checked, never code-generated, so a "Stack too deep" inside it
  showed up in every lane instead of in the base build. The base build now includes a concrete
  `HarnessCheck` subclass.

`exhibit rescore --reexecute` then re-ran all 29 recorded PoCs and their fix-fail checks under the
final harness (all 29 still pass on vulnerable code and fail after their fix) and re-decided every
verdict. Final numbers are in README.md and runs/eval.md. The superseded evidence files
(`*.prev`) and the pre-rescore eval were removed from `runs/`; they remain in git history.

## Fix location: only what the attacker called (2026-12-18)

The LLM's "minimal" fix is not always minimal. For #260 it refactored `payWithERC20` into an internal
helper and touched four functions, and fix location carries half the fingerprint weight.
`fingerprint.fix_on_path` now keeps only the changed functions whose name appears in the attacker's
in-scope call path (all of them when none do, so a fix in an internal helper still counts). After
`exhibit rescore`, 13 of 25 fingerprints were narrowed (#260: 4 functions -> `payWithERC20`), 6 kept
every location because none was on the path, and the clusters did not change (trace P/R 1.00/1.00).
The board shows the on-path locations and counts the rest.

## Held-out contest: Rova (Sherlock, February 2025)

Every oracle threshold, the severity rule table and the lane prompt were written while running on
Crestal, so Crestal's severity agreement is measured on the tuning set. Rova was added after that
code was frozen. It was picked because it is a Foundry project whose tests need no RPC fork (PinLink,
the first candidate, forks mainnet in `setUp` and has no final report in its judging README).

What the port needed, all infrastructure:
- `contests.ROVA`: pinned commits, in-scope `Launch.sol` and `Types.sol` (`rova_sale.move` is in the
  contest scope too and is out of reach), M-1 #231 and M-2 #312.
- `Contest.base_test` pins the base test. Rova's richest `setUp` belongs to tests that start from a
  group already in a later state; `LaunchParticipateTest` only deploys and funds, like Crestal's base.
  `env.detect_base_test` now also collects state variables and helpers from parent test contracts,
  because `launch`, `currency`, `_createParticipationRequest` and `_signRequest` live in the abstract
  `LaunchTestBase`.
- The five Crestal-specific lines of the lane prompt (mock imports, `mockToken`, the `blueprint`
  bypass example, amounts, "normal setup" examples) became `swarm.PROMPT_DEFAULTS`, with generic
  wording; Crestal keeps its original text through `Contest.prompt_notes`, and the rendered Crestal
  prompt is byte-identical to before. `normalize_file` takes the base contract name instead of a
  hard-coded `BlueprintTest`.
- `Contest.foundry_overrides`: Launch.sol needs `via_ir` (stack too deep on the legacy pipeline),
  and with the optimizer on a lane batch took ~90 s to compile and a full rebuild ~390 s, past the
  240 s / 360 s forge timeouts. The sandbox build switches the optimizer off (full build ~85 s, a
  lane batch ~28 s). The optimizer does not change what the code does.
- solc 0.8.22 was installed into svm from binaries.soliditylang.org (sha256 checked against
  `list.json`).

Ground truth: the judging README is the final report (M-1 #231, M-2 #312, no Highs), and 8 reports
carry the `Invalid` label. 92 reports are listed as M-1 duplicates and 14 as M-2. Both issues are
currency/token unit confusion in `updateParticipation`, and most titles blur the two, so the eval
set uses 4 duplicates per issue whose summary puts the root cause clearly in one of them: the
min/max limit check (M-1: #128, #184, #191, #259) or the `userTokens` bookkeeping (M-2: #39, #175,
#212, #252). The 12 invalid reports are 10 sampled with `random.Random(20261218)` from the 370
non-gold reports that never mention `updateParticipation` (so an unlabelled duplicate cannot slip in)
plus 2 of the 8 gold `Invalid` reports.

### First run: two port bugs (kept in `runs-rova-first/`)

The first Rova run (22 reports, $10.57, 41 min) verified 6 of 10 valid reports, but every one of them
in round 3 or 4, and rounds 1 and 2 were compile errors in all 264 lane files each:
- Round 1: the lane prompt hard-coded `pragma solidity ^0.8.26`, Crestal's version. Rova pins solc
  0.8.22, so forge found no compiler for any lane file.
- Round 2: with the pragma fixed from the error, lanes imported `../src/Launch.sol`. Lane files live
  in `test/exhibit/`, and the generic prompt line only said "the base test's file".

Fix: `env.context_pack` derives two prompt notes from the project unless the contest pins them: the
pragma from the in-scope sources (Crestal's say `^0.8.26`, so its prompt stays byte-identical) and
the relative import paths of the in-scope files and base test (`tests/test_env.py`). No oracle,
severity or verdict code changed. The results below are from the rerun.

The first run also turned up one real held-out gap, which the rerun cannot fix and I did not fix
afterwards because that would be tuning on the held-out set: judged-invalid #378 ("malicious user can
cancel other users' participation") verified, measured Medium (R3g). Its exploit signs the cancel
request with the test's backend signer key. In Rova every user action carries a signature from a
trusted off-chain signer that checks ownership, so the attack needs the signer to sign something it
never would. R1 only knows trusted admins acting on-chain; the lane declared `admin_action` without
the `cond_` prefix, so the declaration was ignored too. The first run also merged M-1 #191 and #259
into the M-2 cluster: both bugs are fixed in `updateParticipation`, so the fix-location feature,
half the fingerprint weight, cannot separate them (pairwise precision 0.47).

### Rerun results (`runs-rova/`)

8/10 valid reports verified (M-1: #128 #191 #231 #259, #184 not; M-2: #39 #212 #252 #312, #175 not),
all at the judges' Medium; submitters' own severity matched 3/10. 4 of 12 judged-invalid reports
verified; hand-read, with the oracle left as it was:
- #666 is the M-1/M-2 unit mix-up with the right fix and a gold Invalid label (valid-bug).
- #267 (oracle-gap) is about the out-of-scope Move contract. The exploit makes the trusted withdrawal
  address call `withdraw()`, and with the lane naming that address as the attacker the oracle
  measures attacker gain and grades it High by R2. No admin prank, so R1 never fires.
- #378 (oracle-gap): see the first-run note; Medium by R3g again.
- #254 (oracle-gap): `claimRefund` does accept a cancel-request signature (identical struct layout,
  no type tag), but in the exploit user1 refunds its own deposit after the group completed, which a
  non-winner is owed anyway. The lane declared `_victim(address(launch))`, so the payout counts as loss.

Trace clustering put all 8 verified valid reports plus #378 and #666 under #39 (pairwise P 0.43,
R 1.00): M-1 and M-2 are fixed in the same function. Round of the verified exploit: 6 in round 1, 5
in round 2, 1 in round 4. 43% of round-1 lane files failed to compile against Rova, against 22% on
Crestal's default run, and #267 and #312 had all twelve round-1 files fail.

Operational: with lanes compiling from round 1, six concurrent via-IR compiles at ~2.6 GB each
nearly exhausted the 9.7 GB machine, so the rerun used `EXHIBIT_FORGE_CONCURRENCY=2` (lowest free
memory afterwards 2.4 GB). It was restarted once for that and resumed once after a usage-cap stop;
$9.75 is the provider-reported cost of the calls behind the final verdicts, and the restarted
in-flight work is not in it. Median time to verdict was 444 s with serialised compiles.

## Random invalid sample and the claim-match check (2026-12-18)

The default set has only 8 judged-invalid reports, so 50 more were drawn with
`random.Random(20261218)` from the 415 invalid/low reports outside it (`--set invalid50`) and run
with the same settings (12 × 5, 800k-token budget). 34 of 50 produced a fix-fail-verified exploit.
Each was read by hand (`groundtruth.FLAG_NOTES`):

- 8 exercise a valid issue's bug. Five replay an `updateWorkerDeploymentConfigWithSig` signature
  (M-3, trace similarity 0.95-1.00 to #391/#268) and three let anyone pick up a deployment request
  through `submitDeploymentRequest` (M-5, like the hand-verified #149). Their "invalid" label is the
  silver tier: no root-cause regex matched (e.g. "used signer leads withdraw user's token"). The
  final report lists 32 M-5 finders against 25 silver M-5 members, which fits.
- 13 are the `upgradeProject` access-control family that Sherlock judged Low/Info (#620).
- 11 are real behaviour the judges did not reward: projectId squatting and timestamp collisions,
  the unused `userTopUpMp` balance, unvalidated proof strings, replays on functions no valid issue
  names.
- 2 were oracle errors: the exploit proved a different bug from the claim. #306 claims unverified
  proofs in `submitProofOfDeployment`; its exploit is the H-1 `payWithERC20` drain, accepted because
  the report also names `payWithERC20`. #26 claims an NFT-contract change blocks agent creation; its
  exploit replays a whitelist signature, accepted because `createAgent` is a prefix of the function
  it called.

The first synthetic slop report showed the same failure: it claims reentrancy in
`submitDeploymentRequest`, which has no external call, and the swarm "confirmed" it with the real M-5
bug in that function. Lexical claim alignment cannot catch this. A report that names a function with
a real bug gets confirmed by that bug.

So the oracle gained a claim-match check (`oracles.match_claim`): one model call per accepted
candidate, given the claim, the exploit's calls, the measured harm and the fix. The question is
whether the exploit carries out the attack the report describes, judged from the attack path; a fix
that closes the hole at a different point on that path still counts. In a live run a "different
bug" candidate is rejected and the lane is told to target the claimed mechanism; on recorded runs
`exhibit rescore --match-claims` adds the check and can only demote.

The prompt took three tries on Crestal data, which makes it tuned on Crestal:
1. "Is the flaw the fix removes the flaw the report describes?" rejected #509 (M-5 canonical) and
   #108: the report blames the missing cancellation, the fix adds a worker check, but the exploit
   follows the report's own attack steps.
2. "Does the exploit perform the attack the report describes?" still rejected #509.
3. "Decide from the attack path first", with a fix that closes the hole elsewhere explicitly allowed.
   All 21 verified valid reports kept, #26 and #306 rejected, and #211, #366, #533 rejected too
   (each report describes a different mechanism from the one exploited). Invalid sample: 34 -> 29
   flagged. About $0.03 per 35 checks.

The few-shot examples in the prompt are deliberately not Crestal cases. Rova runs with the check from
the start. The check is a model call, so it is not fully deterministic: #533 flipped between prompt
versions, and one call in 31 returned no JSON (left unchecked and retried by the next
`--match-claims`).

## Synthetic slop (2026-12-18)

`scripts/make_slop.py` asked the model for 20 confident, well-formatted reports against Crestal, one per
classic false-positive pattern (reentrancy with no external call, missing access control on an
`onlyOwner` function, overflow under Solidity 0.8, a function that does not exist, missing event
emission sold as High, ...). Each comes with the reason it is false (`data/synthetic/crestal/truth.json`).

Run with the oracle as it was before the claim-match check: 12 of 20 got a verified exploit. 8 of
those 12 were "confirmed" by the real H-1 `payWithERC20` drain, which a lane finds within a round
whatever the report says; the other 4 by M-5, M-6 and two signature replays. 8 ended UNCONFIRMED.

After `exhibit rescore --match-claims`: 3 of 20.
- #9006 wraps the real H-1 flaw in a `withdrawTopUpBalance` function that does not exist. The exploit
  calls `payWithERC20` directly. A human should see this one.
- #9001 (reentrancy in `submitDeploymentRequest`) and #9011 (attacker calls the `onlyOwner`
  `setNFTContractAddress`) are false accepts by the check: the harm and the entry point match a real
  bug (M-5, M-6) even though the claimed mechanism is impossible. The "fix closes the hole elsewhere
  on the path" allowance that keeps #509 is what lets them through.

Cost as run: $0.62 per slop report with no exploit found (median 919k tokens, the full budget) against $0.25 per
report where one was verified.

## Ablation: lanes vs rounds (2026-12-18)

The review point: 24 of 25 default-run exploits came from round 1, so does the feedback loop matter?
Same 31 reports, same code (the claim check live from the start in both ablations; the 12 × 5 run is
the re-executed and rescored default run), one run each:

| | 12 × 5 (`runs/`) | 12 × 1 (`runs-ablation/12x1`) | 1 × 5 (`runs-ablation/1x5`) |
|---|---|---|---|
| Valid verified | 21/23 | 20/23 | 21/23 |
| Invalid flagged | 4/8 (#580 #538 #579 #434) | 4/8 (#293 instead of #434) | 4/8, same as 12 × 5 |
| Severity agreement | 21/21 | 19/20 (#442 High) | 21/21 |
| Winning round | 1: 24, 2: 1 | 1: 24 | 1: 18, 2: 4, 3: 1, 4: 2 |
| Tokens / calls | 9.6M / 602 | 7.3M / 502 | 1.9M / 192 |
| Cost | $4.54 (511 of 602 calls reported) | $4.10 | $1.10 |
| Median wall per report | 93 s | 85 s | 59 s |

Later correction: after the condition-prefix fix (last section) 1 × 5 is 20/23 and 20/20; its #485, a
round-2 win, relied on the trusted admin.

1 × 5's seven late wins all began with a round-1 compile error; #112 and #467 then passed without
measured impact and fixed that from the feedback, and #278 was first rejected as admin-dependent.
So the loop does work, and twelve parallel round-1 attempts are its substitute. 12 × 1 missing #278
and flagging #293 rather than #434 are round-1 events in the other runs, i.e. sampling variance.

### The same ablation on held-out Rova (`runs-ablation/rova-1x5`)

The first review read the Crestal table as "make one lane the default". Before doing that I ran
1 × 5 on Rova: 3/10 valid reports verified (12 × 5: 8/10), 0/12 invalid flagged, 2.0M tokens,
$1.19. Round 1 had 9 compile errors in 22 reports; round 2 had 13, round 4 had 12 of the 19 reports
still running. A single lane that cannot get its file to compile against an unfamiliar codebase
spends its rounds on that, and twelve lanes get past it because one usually compiles. The
defaults in `config.py` are now 12 × 5, 800k tokens, 3 reports at a time: the evaluated
configuration. They had been 16 × 8 and 1.5M, which no result here was measured at.

Why one lane was faster on Crestal (median 56 s to a verified exploit against 88 s): a 1-lane
round is one generation (median 6.1 s) and a one-file compile (median 10.7 s); a 12-lane round
waits for the slowest of twelve generations and an 11-file batch compile (median 22-24 s).

## Run metadata: which Exhibit A code produced a run (2026-12-18)

`run.json` "commit" is the contest repo's commit. Runs now also record `exhibit_commit` (this repo's
HEAD, "+dirty" if `exhibit/` had uncommitted changes). For the runs before that field: the claim-match
check landed in cb9ddf6 (08:13 UTC on 2026-12-18); `runs-ablation/12x1` started at 08:17, both Rova runs
and `runs-ablation/1x5` after 10:30, so all of them ran with it. Every verified exploit in both Rova
runs carries a `claim_match` result, and the rerun's events show 10 candidates vetoed across 6 reports.

## A fresh slop batch, and a dropped condition (2026-12-18)

The claim-match check was built after reading the first slop batch, so its 3/20 is a tuned number.
`make_slop.py --batch 2` asked for 20 reports from 20 new patterns, all written into the script
before anything was generated. The run (`runs-synthetic2/`, 12 x 5, $10.88, exhibit_commit
42197767, unchanged code) let 2 through:

- #9104 blames an approve/front-run race in payWithERC20. The exploit is the real H-1: the attacker
  calls payWithERC20 with the victim as fromAddress and takes the leftover allowance. The claim
  check said the exploit "follows the claimed approve/allowance race". Same failure as #9001: right
  function, right harm, wrong mechanism. Categorised wrong-bug.
- #9108 claims single-step ownership transfer. The exploit has the owner transfer ownership to the
  attacker, then redirects fees. The lane wrote `_impact("admin_action", 1)` and
  `_impact("victim_mistake", 1)`, and `measure()` only read keys starting with "cond_", so both
  declarations were dropped and the trusted-admin gate never fired.

Declared conditions now count with or without the prefix (only ever stricter). Searching the stored
winning exploits for bare condition keys found four: synthetic2/9108, runs/467 (victim_mistake;
verdict unchanged, R5b Medium either way), runs-ablation/1x5/485 (admin_action; now UNCONFIRMED, so
1 x 5 on Crestal is 20/23, not 21/23) and runs-rova-first/378 (superseded; the rerun's 378 is
already filed as an oracle gap). After the fix the fresh batch is 1/20.
