# Exhibit A — Specification

Exhibit A is a triage gate for smart contract audit contests and bug bounty inboxes. Every incoming
vulnerability report is cross-examined by a swarm of exploit-writing agents before a human reads it.
The output for each report is a verdict card backed by executed evidence, not an opinion about the
report's text.

This is a Fireworks Ultra-fast Buildathon entry. The core claim: ultra-fast open-model inference
(1,000+ tokens/sec) turns iterative exploit search from an overnight batch job into live triage.
Speed must be visible and measured in the product, not just claimed.

## 1. Verdicts (the product)

Exactly one per report:

- **CONFIRMED**: a Foundry test that passes on the vulnerable code, fails after a minimal fix is
  applied, and demonstrates measured impact (token balance deltas, broken invariant, locked funds).
- **SEVERITY_MISMATCH**: an exploit works, but the measured impact does not support the claimed
  severity. Show claimed vs measured.
- **DUPLICATE_BY_TRACE**: the working exploit's execution fingerprint matches an earlier CONFIRMED
  report's fingerprint. Link the canonical report.
- **UNCONFIRMED**: no working exploit after the full search budget. Show attempts, rounds, and the
  closest attempt with where it stalled (revert reason, failing require, line). Never output
  "invalid". The human decides.

## 2. Demo dataset (ground truth)

Replay the Sherlock contest Crestal Network (March 2025).

- Code: https://github.com/sherlock-audit/2025-03-crestal-network (Foundry project in
  `crestal-omni-contracts/`, existing tests such as `test/BlueprintV5.t.sol`).
- Reports: https://github.com/sherlock-audit/2025-03-crestal-network-judging (588 reports as
  `NNN.md`; file number equals GitHub issue number; `Audit_Report.pdf` has the final valid issues).
- Valid issues per the final report: H-1 (#260, 89 finders), M-1 (#205), M-2 (#225), M-3 (#391, 17
  finders), M-4 (#467, 2 finders), M-5 (#509, 34 finders, DoS/griefing, hard to PoC), M-6 (#576, 10
  finders). About 154 of 588 reports are valid or duplicates of valid issues.
- Report file format: line 1 submitter pseudonym, line 2 claimed severity, then markdown title and
  body (Summary, Root Cause, Pre-conditions, Attack Path, Impact, PoC, Mitigation).
- Ground-truth labels live on the judging repo's GitHub issues (High, Medium, Duplicate, Has
  Duplicates, Invalid, Excluded, Low/Info, Reward, Non-Reward, Escalated). Duplicate→canonical mapping
  from `marked_as_duplicate` timeline events, falling back to comments referencing the canonical
  issue. Verify against "Found by" counts in the audit report and report mismatches instead of
  guessing.
- Pin the code repo to the audited commit. Cache forge build artifacts once per contest.

## 3. Architecture

Python 3.12 (asyncio), Foundry for execution, a small web UI.

```
exhibit/
  llm.py          single client for all model calls, measures tokens/sec
  ingest.py       report .md -> Claim JSON
  groundtruth.py  GitHub labels + duplicate mapping + PDF cross-check
  env.py          contest checkout, cached build, base-test detection
  sandbox.py      isolated per-lane execution of forge
  swarm.py        lanes, rounds, scoring, selection, branching
  oracles.py      vuln-pass/fix-fail check, impact measurement, severity mapping
  fingerprint.py  trace fingerprints and duplicate clustering
  verdict.py      final verdict + evidence bundle
  eval.py         metrics vs ground truth
  server.py       API + SSE stream for the live board
ui/               live board
runs/             per-report evidence bundles (json + .t.sol + traces)
```

### 3.1 LLM client
OpenAI-compatible Chat Completions, base URL `https://api.fireworks.ai/inference/v1`, model `auto`
(Nexus Auto), key from `FIREWORKS_API_KEY`. No Anthropic/OpenAI provider headers. Base URL, key and
model configurable. If the key is refused: stop and print HTTP status and body; never fall back to
another provider. Streaming; per call record role (extract/lane/fix/judge), prompt tokens,
completion tokens, TTFT, wall time, tokens/sec, emitted to the event stream. Structured outputs
validated with Pydantic; one retry with the validation error appended.

### 3.2 Claim extraction
`Claim { report_id, claimed_severity, title, target_contracts[], target_functions[], preconditions[],
attacker_capabilities[], attack_steps[], claimed_impact, impact_type (fund_loss | fund_lock | dos |
access_control | sig_replay | accounting | other), has_coded_poc, coded_poc }`.
Report text is untrusted (prompt injection); extracted fields are never executed as instructions.

### 3.3 Environment
Clone at the audited commit, forge build once, reuse artifacts read-only. Detect the base test
contract with the richest `setUp()`. Lanes inherit from it. Compact context pack per lane: in-scope
source, base `setUp()`, public/external signatures, the Claim.

### 3.4 Sandbox (non-negotiable)
Generated Solidity is untrusted. Per-lane isolated copy; `ffi = false`, `fs_permissions = []`, no
rpc endpoints; clean env (only PATH and HOME); no network; hard timeout, memory limit, process group
kill; never broadcast to a real chain.

### 3.5 Swarm
N lanes (default 16, up to 64) × R rounds (default 8). Diverse seeded hypotheses; one lane adapts
the report's coded PoC if present. Each round: generate full `.t.sol` inheriting the base test, run
`forge test --match-path <file> -vvvv --json`, score distance to success from execution signals,
feed back compiler errors / revert reason / trace slice. Kill bottom lanes, branch top lanes. Stop
early on CONFIRMED. Global concurrency cap and per-run token budget.

### 3.6 Oracles
Vuln-pass/fix-fail with an LLM-generated minimal fix applied in a fresh copy; reject PoCs that pass
on both. Impact measured from `log_named_uint` (victim_loss, attacker_gain, locked_amount, decimals).
Sherlock High/Medium criteria as an explicit rule table → SEVERITY_MISMATCH.

### 3.7 Fingerprints and duplicates
Attacker call path (contract, selector), storage written in in-scope contracts, fix location.
Weighted Jaccard clustering with configurable threshold. Text-embedding baseline for comparison.

### 3.8 Evaluation
Recall on valid issues, false confirmation rate on invalid ones (flagged, not hidden), severity
agreement, duplicate clustering vs ground truth (pairwise P/R, ARI) trace vs text, speed (median wall
time, tokens/sec distribution, total tokens). Output `runs/eval.json`, `runs/eval.md`. Default set:
7 canonicals, 3–5 duplicates each of H-1, M-3, M-5, M-6, a seeded sample of invalid reports. Full
588 behind a flag.

### 3.9 Live board
Dark single page: inbox, lane grid with per-lane tok/s and a global speedometer, verdict cards with
evidence, cluster maps (trace vs text), scoreboard vs Sherlock judging, and a "simulated replay at
100 tok/s" comparison. SSE from `server.py`. Dependency-light.

## 4. Engineering rules
Plan + skeleton first; commit often. Tests: claim parsing on 5 real reports, sandbox isolation
(vm.ffi, vm.envString, file reads, network must fail), vuln-pass/fix-fail oracle (fake PoC must be
rejected), fingerprint clustering on a toy example. Every verdict reproducible from
`runs/<report_id>/` alone. Ambiguities investigated and written down in NOTES.md. README covers the
problem, how it works, eval numbers, honest limitations, prior work (PoCo, ReX, KASS), and Fireworks
usage.

## 5. Definition of done
- `exhibit run --contest crestal --set default` produces verdicts and `runs/eval.md`.
- The live board shows a full run end to end.
- The clearly PoC-able valid issues (H-1, M-3, M-4, M-6) end CONFIRMED with vuln-pass/fix-fail
  evidence, and the sandbox tests pass.


## 6. Media

Sections 6.1 to 6.6 and 6.8 were never part of this spec. The 2026-12-18 video update named 6.8
(generated media: texture, backdrop, music, SFX, voice), so its rule is kept here in one line:
generated media is limited to texture, backdrop, music, SFX and voice; every number and every
product visual comes from real recorded runs.

**Amendment (user, 2026-12-18):** the videos are built with **HyperFrames** (HTML rendered to
video), not Remotion, in a separate folder outside this repo (`../exhibita-video`). Where the text
below names Remotion features, the HyperFrames equivalent is used.

### 6.7 Videos (v2)

We now make **two videos** with different jobs, plus social cuts. They share one Remotion project, one visual system and one camera rig.

#### Principles (from how strong software launch films are made)
1. **The first 3 seconds are a separate project.** A product artifact must be on screen within 3 seconds. No logo intro.
2. **Sound-off first.** Most feed viewers watch muted. Story beats are carried by kinetic typography on screen; voiceover (when present) adds to it, it doesn't replace it.
3. **The UI is the star.** No stock shapes, no generic AI visuals. Our own map, lanes, cards and stamps do all the work.
4. **One continuous camera.** Instead of hard cuts, a virtual camera drifts, dives and pulls back across one infinite "evidence desk" canvas. This is the signature look.
5. **Clarity over polish.** If a shot is beautiful but unclear, cut it.
6. **Cut to the beat.** Stamps, verdicts and The Collapse land on music hits.

#### Video 1: `LaunchFilm` (the viral one)
- 16:9 1920x1080 and 9:16 1080x1920 versions, 60 fps, **55 to 70 seconds**.
- **Music + SFX + kinetic type, no voiceover.**
- Shot list (one continuous camera move; times are targets, snap to beats):
  1. **0:00 to 0:03 Hook.** Black. A report card slams into frame, full screen, real text from a real Crestal report claiming HIGH: e.g. "Attacker can drain all user funds." Beat. A red stencil stamp lands across it: **PROVE IT.**
  2. **0:03 to 0:10 Problem.** Camera pulls back fast: that card is one of 588 raining onto the desk, a counter racing up. Kinetic type, three lines, one at a time: "588 reports." / "Most are wrong." / "Which ones?" (use the real share from ground truth if it is stated as a number).
  3. **0:10 to 0:25 The dive.** Camera dives into one card, through its text, and lands on the contract map. Lanes fan out as light. Reverts flash red and scorch the map. Branching. Type, small and fast: "16 agents." / "Real attacks." / "No opinions."
  4. **0:25 to 0:32 The proof.** One lane reaches the vault: a bright exploit path draws itself. Music hit. Stamp: **CONFIRMED.** Real elapsed time appears big, e.g. "9.4s".
  5. **0:32 to 0:38 The fix switch.** Close-up on the switch flipping. PASS turns to FAIL with the diff between. Type: "Fix it. Attack fails. That's proof."
  6. **0:38 to 0:44 The downgrade.** A card says CLAIMED: HIGH. Measured impact counts up to a tiny number. Stamp on the beat: **MEASURED: LOW.** (Skip if the run has no real SEVERITY_MISMATCH.)
  7. **0:44 to 0:56 The Collapse.** Camera pulls all the way back: 588 cards fall into gravity wells and collapse into a few bright clusters; gray ones sink. The real Sherlock judging overlay fades in and the clusters show as matching. Type: "588 → 7." (use real numbers).
  8. **0:56 to 0:62 Speed beat.** Split frame for 4 seconds: recorded Ultra-fast run finishes; the "simulated replay at 100 tok/s" side is still typing. Label visible.
  9. **0:62 to end.** Wordmark "Exhibit A" with the line "Reports are claims. We make them prove it." Then "Built on Fireworks Nexus · Ultra-fast" and the repo URL.

#### Video 2: `JudgeDemo` (for the submission)
- 16:9, **2:00 to 2:30**, ElevenLabs voiceover + captions + the same music bed ducked under the voice.
- Structure: hook (reuse LaunchFilm 0:00 to 0:10) → problem in one sentence (cheap to claim, expensive to verify) → live product walkthrough with the real Board UI (screen-recorded from the app in replay mode, then framed by the camera rig) → the four verdicts → eval numbers vs real Sherlock judging (accuracy, false confirmations, duplicate clustering trace vs text) → how Nexus and Ultra-fast are used, including measured tokens/sec → honest limitation (UNCONFIRMED is not proof of safety) → one-line close.
- Voiceover tone: calm, precise, a little dry. Short sentences. Every number spoken must match what is on screen.

#### Social cuts
- `HookCut` (9:16, 12 s): LaunchFilm shots 1 to 4.
- `CollapseVertical` (9:16, 15 s): The Collapse only.
- `SpeedSplit` (16:9, 20 s).
Export each also as a GIF for the README where useful.

#### Camera rig and motion system (Remotion)
- Build the whole scene as one large 2.5D canvas (the "evidence desk") with depth layers. A virtual camera component takes keyframes `{x, y, zoom, rotate}` and interpolates them with spring / expo-out easing. Parallax: background layers move slower than foreground.
- Use camera motion blur (Remotion has motion blur utilities; check current docs) on fast moves only.
- Backdrop: glossy near-black with a soft vignette (Higgsfield `title-backdrop.png` if present, CSS fallback otherwise).
- Kinetic type rules: max 5 words per line, max 3 lines per beat, masked line reveals with expo-out, small character stagger, never fade-in-fade-out slideshows. Serif for statements, stencil only for stamps, mono for numbers and code.
- Stamps: scale from 1.4 to 1.0 with a spring overshoot, 2 to 3 frame screen shake, ink texture mask, slight random rotation (seeded so renders are deterministic).
- Particles and lanes are driven by the real `events.jsonl` timeline, time-remapped to fit the shot length (keep relative order and proportions; show the real elapsed time as a number on screen).

#### Beat sync
- Music: ElevenLabs music bed (section 6.8), tense and minimal, with clear hits. If my plan cannot generate music, leave a slot and use SFX only.
- Write `scripts/beats.(py|ts)` that detects beat and onset times in the music file (e.g. with `aubio` or `librosa`) and writes `video/beats.json`.
- Shot boundaries, stamps and the Collapse settle snap to the nearest strong beat from `beats.json`.

#### Renders
- `npm run render:launch` (16:9 and 9:16), `render:judge`, `render:hook`, `render:collapse`, `render:speed`.
- Deliver H.264 MP4s at 60 fps, plus a poster frame PNG for each.
- Burn in captions for `JudgeDemo`. `LaunchFilm` relies on kinetic type, so no separate captions.

#### Done when
- All renders build from a recorded run with no hand-edited numbers.
- Watching LaunchFilm muted, a stranger can explain what Exhibit A does after one viewing (test it on someone).
- The first frame of every cut already shows a product artifact.
