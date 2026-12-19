# Exhibit A frontend

The public site and the triage dashboard are in this directory: a landing page, an interactive replay
of a recorded report, and a workspace over the recorded evaluation. They use native ES modules, CSS,
and local fonts. No service, API key, account, or runtime package is needed.

## What the data is

`data/crestal/` is exported from the repository's `runs/` bundles by `scripts/export_ui.py`:

```sh
.venv/bin/python scripts/export_ui.py
```

- `index.json` has the run metadata, the severity rules, every report's verdict and judging, and the
  evaluation. The landing figures and the evaluation page are checked against it on load.
- `<id>.json` is one report's detail, loaded when it is opened: the submitted report as filed, every
  lane's hypotheses and attempts with the test file of its last round, the timed model calls, and an
  activity log rebuilt from them.

Nothing is invented. Titles, submitters, severities, timings, token counts, lane outcomes, diffs and
the other evaluations (Rova, the invalid sample, both slop batches, the lane/round ablations) all come
from recorded runs. Links to evidence, judging issues and the contest code point at GitHub.

## Start the preview

The deployed site is at [exhibita-fawn.vercel.app](https://exhibita-fawn.vercel.app/).

From the repository root, use Node.js 22 and npm.

```sh
cd ui
npm run dev
```

Open [the landing page](http://127.0.0.1:4173/) or [the dashboard](http://127.0.0.1:4173/#dashboard).
To use another port, run `npm run dev -- --port 4174`. The preview binds to loopback and serves only
the UI document and its assets, including `data/`.

## Present a batch review

Choose **Start review** on the landing page or open the [review desk](http://127.0.0.1:4173/#review).
Use a fresh tab for a new presentation. Only the review workflow runs in the browser. The verdicts,
trace memberships, text baseline and model timings come from the saved Crestal evaluation. The desk
accepts report IDs from this archive. It does not run new tests or request models.

1. Enter `260, 277, 406, 442, 526, 580`, select the IDs in the grid, or import a single-column TXT or
   CSV file up to 4 KB. The optional header is `report_id`. Repeated IDs count once.
2. Click **Group reports**. The six IDs fall in one trace group. Choose **Text** to see the same
   selection distributed across four historical text groups. Review decisions always use trace groups.
3. Return to **Trace**. For #260, compare **Original** and **Patched**, then open **Nexus timing**.
4. Use **Edit IDs** to add #205. Submit again. Mark the first group reviewed and assign #205 to
   **Follow up**. Each unconfirmed report gets an individual review.
5. Use **Download CSV** to save one row per ID. The reviewer action is separate from the archived
   verdict and Sherlock's decision. The URL records the selected IDs. The latest batch decisions stay
   in this tab's session storage when available. **New batch** clears them.

The optional Indonesian presenter guide and CSV live in `../film/judges/delivery/` outside the site
build. With that folder available, run `python3 film/preview.py` from the repository root and open
[the presenter window](http://127.0.0.1:4174/demo-live.html). Share only the product tab.

## Build the static site

Run these commands from `ui/`.

```sh
npm run build
npm run preview
```

Stop the development preview first or pass a separate port to the second command. The build places the
entry point in `dist/index.html` and the frontend assets (with `data/`) in `dist/ui/`, retaining the
existing `/ui/` mount. Serve `dist/` as the web root over HTTP. Hash routes do not require rewrites.

Set `EXHIBIT_PUBLIC_URL` to the site's actual origin at build time to emit an absolute canonical URL
and absolute sharing image URLs. Without it, the share card has a root-relative path for local
preview. The build only writes files.

## Live Nexus call

The landing demo's **Live Nexus call** button and the **Run claim extraction** button on each
report's overview make one real request to Fireworks Nexus (`model: auto`): claim extraction on the
selected report, with the same system prompt as `exhibit/ingest.py` (a pytest keeps the two equal).
The streamed answer, time to first token, tokens/s, served model and cost appear beside the recorded
run's own extraction call. Both buttons share `src/live.js`.

- The endpoint is `api/nexus.mjs`, served by Vercel as `/api/nexus` (the build copies `api/` to
  `dist/api/`). It reads `FIREWORKS_API_KEY` from the server environment. Set it once with
  `vercel env add FIREWORKS_API_KEY production`; without it the button shows HTTP 503.
- `npm run dev` serves the same endpoint and reads the key from the repository `.env`.
- Limits: one call per IP every 10 s, report text up to 14,000 characters, output up to 1,200
  tokens, temperature 0, JSON mode. A refused key is shown with its HTTP status and body.
- QA stubs `/api/nexus`; no request leaves the browser during `npm run qa`.

## Frontend checks

Development dependencies are needed only for checks and artwork generation. Install them inside `ui/`.

```sh
npm ci
npx playwright install chromium
npm run lint
npm run build
npm run qa -- --dist --screenshots
```

The QA script starts a temporary static server, runs Chromium interactions, checks multiple viewport
widths from 320 to 1920 pixels, and audits selected states using axe-core. It blocks non-UI requests
and fails on placeholder wording. A separate in-page EventSource stand-in delivers synthetic browser
events to the stream adapter. Use `npm run qa` without `--screenshots` to skip writing PNGs under
`screenshots/`.

## Review the recorded run

- [Report #260](http://127.0.0.1:4173/#dashboard/260) shows the winning exploit on the original code
  and its revert after the fix. [Submission](http://127.0.0.1:4173/#dashboard/260/submission) is the
  report as filed. [Evidence](http://127.0.0.1:4173/#dashboard/260/evidence) opens the PoC, the fix
  diff, the fingerprint and the reproduce script.
- [Report #108](http://127.0.0.1:4173/#dashboard/108/lanes) was confirmed in round 2: its Lanes tab
  shows 15 lanes (3 branched), per-round outcomes, the winning lane's hypothesis and test file.
  [Activity](http://127.0.0.1:4173/#dashboard/108/activity) is the timeline in seconds.
- [Report #205](http://127.0.0.1:4173/#dashboard/205) is unconfirmed and shows the closest attempt and
  why the oracle rejected it. [Report #580](http://127.0.0.1:4173/#dashboard/580) was judged invalid
  and still got a verified exploit; the evaluation page explains the flag.
- [The scoreboard](http://127.0.0.1:4173/#scoreboard) supports sorting and filtering.
  [Clusters](http://127.0.0.1:4173/#clusters) compares execution traces with text groups.
  [Performance](http://127.0.0.1:4173/#performance) replays a winning lane's recorded generation
  against 100 tok/s. [Evaluation](http://127.0.0.1:4173/#evaluation) has the metrics, per-issue
  results, flagged reports and every other recorded run.
- [Loading](http://127.0.0.1:4173/?preview=loading#dashboard), [empty](http://127.0.0.1:4173/?preview=empty#dashboard),
  and [error](http://127.0.0.1:4173/?preview=error#dashboard) fixtures persist until the recovery
  button is used.

## Integration boundary

The default workspace reads only the exported files. An existing integrated host can opt into the
original same-origin data interfaces through `?source=live#dashboard`, which skips the archive and
connects to the SSE stream. The connector retains `/events`, `/api/eval`, `/api/calls/{id}`, and
`/runs/{id}/` resources. The `POST /api/run/{id}/{code}` fix-switch action requires an explicit
button press in connected mode.

The page router is in `app.js`. `src/data.js` loads the archive, `src/workspace.js` handles view
state, with separate report, evaluation, replay, and stream modules. The font files include their
OFL licenses in `fonts/`.
