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
| `marked_as_duplicate` timeline events | **0** across all 588 report issues (every timeline fetched and cached in `cache/contests/crestal/gh/timelines.json`). |
| Comments referencing the canonical issue | **0.** Only 24 issues have comments at all, all of them "fixed in PR #N" bot comments or sponsor acknowledgements. |

Other facts:
- Issues #595–#622 are judge-created Low/Info issues with no `.md` file (e.g. #620 "Missing
  validation in `upgradeProject()`…"). Together they form the Low/Info family list.
- 588 report files: 582 at the top level and 6 in `invalid/` (103, 175, 256, 267, plus two
  others). 4 of these carry the `Invalid` label.
- Claimed severity in the files: 302 High, 286 Medium.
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
Silver labels are only used for the optional full-588 run; the default eval set uses gold and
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
