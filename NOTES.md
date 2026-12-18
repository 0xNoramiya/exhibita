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
`fix_check.json`) with no model calls; the pre-rescore eval is kept as `runs/eval.pre-rescore.md`.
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
verdict. Final numbers are in README.md and runs/eval.md; the pre-rescore eval is kept as
runs/eval.pre-rescore.md for comparison.
