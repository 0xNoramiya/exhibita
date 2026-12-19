<p align="center">
  <a href="https://exhibita-fawn.vercel.app/"><img src="docs/media/thumbnail.jpg" alt="Exhibit A: Six reports. One fingerprint. Open the live site" width="100%"></a>
</p>

<h1 align="center">Exhibit A</h1>

<p align="center">
  <b>Every claim needs proof.</b><br>
  Exploit-backed triage for smart contract audit reports, built on Fireworks Nexus.
</p>

<p align="center">
  <a href="https://exhibita-fawn.vercel.app/"><b>Open the live site</b></a> ·
  <a href="docs/results.md">Results</a> ·
  <a href="docs/architecture.md">Architecture</a> ·
  <a href="#try-it">Try it</a>
</p>

---

## The problem

An audit contest receives hundreds of reports. Most describe the same few bugs in different words,
and many describe attacks that do not work. Judges read every one, test the plausible ones by hand,
and group duplicates by reading. On Sherlock's Crestal Network contest, one high-severity bug was
filed by 89 different auditors.

## What Exhibit A does

Before a judge reads a report, Exhibit A tries to **execute the attack it describes** against the
real contracts, then groups reports by what their exploits actually did.

1. **Reproduce.** Twelve AI agents write Foundry exploits for the report in parallel, inside a
   network-isolated sandbox, and refine them over up to five rounds.
2. **Prove.** An exploit counts only if it passes on the original code, **fails after a minimal fix**,
   and moves funds or breaks access in a way the harness measures itself. A model checks that the
   exploit is the bug the report claims. It can veto a verified exploit, never confirm one.
3. **Rate.** Severity comes from measured impact and an explicit rule table, not from the submitter.
4. **Group.** Each verified exploit gets a trace fingerprint (fix location, call path, storage
   writes). Reports with the same fingerprint arrive as one decision.

Every verdict ships with an evidence bundle (exploit, fix diff, forge output, reproduce script) that
anyone can re-run **without calling a model**.

<table>
  <tr>
    <td width="50%"><img src="docs/media/still-verify.jpg" alt="The same test passes on the original code and fails on the proposed fix"></td>
    <td width="50%"><img src="docs/media/still-one-group.jpg" alt="Six reports, one group: reports #260, #277, #406, #442, #526 and #580 share one fingerprint"></td>
  </tr>
  <tr>
    <td><sub><b>Fix-fail.</b> Report #260's exploit drains 100 tokens on the original code and is blocked by the fix. All 10 project tests still pass.</sub></td>
    <td><sub><b>One fingerprint.</b> Six differently worded reports land in one group. Grouping by text finds three of them.</sub></td>
  </tr>
</table>

## Results

Measured on the Sherlock **Crestal Network** contest (March 2025) against its final judging, then
on **Rova** (February 2025), a contest held out from all tuning.

| Result | Detail |
|---|---|
| **31 reports → 12 decisions** | 6 verified findings with duplicates attached, 6 reports with no working exploit |
| **21 / 23** valid reports verified | Fix-fail evidence for 5 of the 7 judged issues, every report in each |
| **21 / 21** severity agreement | Submitters' own severity claims: 12 / 23 |
| **1.00** duplicate recall by trace | Grouping by report text (TF-IDF): 0.30 |
| **8 / 10** on held-out Rova | Severity matched the judges on all 8 |
| **93 s** median per report | $4.54 for all 31 reports, about $0.15 each |

<table>
  <tr>
    <td width="50%"><img src="docs/media/still-decisions.jpg" alt="12 decisions: 6 trace groups and 6 unconfirmed reports"></td>
    <td width="50%"><img src="docs/media/still-lanes.jpg" alt="On held-out Rova, 1 lane verified 3 of 10 valid reports and 12 lanes verified 8 of 10"></td>
  </tr>
  <tr>
    <td><sub><b>What the judge sees.</b> Six trace groups and six reports left for individual review.</sub></td>
    <td><sub><b>Why twelve lanes.</b> On unfamiliar code, one agent verified 3 of 10; twelve verified 8.</sub></td>
  </tr>
</table>

Exhibit A answers *"can this attack be executed?"*, not *"would the judges pay for it?"*. Of 8
judged-invalid reports in the set, 4 still produced a working exploit and are flagged for a human:
one is most likely a judging miss, three describe real behaviour the judges rated Low or by design.
The severity rules were tuned on Crestal, which is why Rova matters.

**[Full results →](docs/results.md)** 50 random invalid reports, 40 fabricated "slop" reports, the
held-out contest, the lanes-vs-rounds ablation, cost per report and every limitation.

## Why Fireworks Nexus

Every model call (claim extraction, attack planning, twelve exploit-writing lanes, fix proposals,
the claim check) goes to Fireworks Nexus with `model: auto`. Nexus routed the run mostly to
`deepseek-v4p1-flash-1214-ultrafast`.

On the [live site](https://exhibita-fawn.vercel.app/), **Live Nexus call** in the demo, and **Run
claim extraction** on each report's overview in the dashboard, make a real request to Fireworks Nexus
from the page and stream the claim extraction beside the recorded one: same prompt, same model auto,
real tokens/s and cost.

<p align="center"><img src="docs/media/still-speed.jpg" alt="One model call: 2,017 tokens in 4.4 seconds. The full verdict for report 260: 76.9 seconds" width="720"></p>

Each round waits for its slowest lane, and each retry waits on the model, so decode speed sets the
pace of the whole search. At a median **897 tokens/s**, the model time per report is 36 s. The same
tokens at 100 tokens/s would take 226 s, too slow to run exploit search inside a triage queue.

## The dashboard

<img src="docs/media/board.png" alt="The Exhibit A dashboard on report #260: inbox, verification with original and patched code, claim check and report details" width="100%">

Live at **[exhibita-fawn.vercel.app](https://exhibita-fawn.vercel.app/)**. The dashboard shows every
report from the recorded run: the claim beside its evidence, an original/patched switch, every lane's
attempts and test files, the submitted report, a timeline of the run, trace clusters next to the
judges' issues, and the full evaluation.

## Try it

**Open the live site:** [exhibita-fawn.vercel.app](https://exhibita-fawn.vercel.app/). It reads the
recorded run; no API key or model call is needed unless you press **Live Nexus call** (or **Run
claim extraction** in a report), which makes one real call (limited to one every 10 s). To serve the
same site locally:

```bash
cd ui && npm run dev          # open http://127.0.0.1:4173/#dashboard
```

**Run it yourself.** Needs Python 3.12 with [`uv`](https://github.com/astral-sh/uv), Foundry,
`bubblewrap`, the `gh` CLI (to fetch the contest's judging), and a Fireworks API key in `.env` as
`FIREWORKS_API_KEY=...`:

```bash
uv venv -p 3.12 .venv && uv pip install -p .venv -e '.[dev]'
.venv/bin/exhibit prepare                       # pin the contest, build the sandboxed base
.venv/bin/exhibit run --set default --serve     # 31 reports, live dashboard on :8000
.venv/bin/exhibit reproduce runs/260            # re-check one verdict without a model
```

More commands, the sandbox design and the repository layout are in
**[Architecture](docs/architecture.md)**.

## What it does not do

- **Unconfirmed is not safe.** It means no working exploit was found within the budget.
- **Verified is not rewarded.** Scope and bounty decisions stay with the judge.
- **The oracle sees on-chain token balances, blocked operations and access checks.** Off-chain
  effects and non-token value need a human.
- **Two bugs fixed in the same function can merge into one group**, as happened on Rova.
- **Both contests are public and may be in the models' training data.** A contest from after the
  models' cutoff would test that.

All limitations, with the runs behind them: [docs/results.md](docs/results.md#limitations).

## Repository

| Path | Contents |
|---|---|
| [`exhibit/`](exhibit) | Python pipeline: ingest, sandbox, agent swarm, oracles, fingerprints, verdicts |
| [`ui/`](ui) | Landing page and dashboard, reading data exported from the runs |
| [`runs/`](runs) | Evidence bundles for the 31-report evaluation, with [`eval.md`](runs/eval.md) |
| `runs-*/` | The other evaluations: held-out Rova, invalid sample, slop batches, ablations |
| [`docs/`](docs) | [Results](docs/results.md) and [architecture](docs/architecture.md) |
| [`NOTES.md`](NOTES.md) | Engineering log: what the data looked like and the decisions it forced |
| [`tests/`](tests) | Sandbox isolation, oracles, fingerprints, claim parsing (`.venv/bin/pytest -q`) |

Built for the **Fireworks Ultra-fast Buildathon** with Claude Code and Fireworks Nexus.
Released under the [MIT License](LICENSE).
