// The recorded Crestal run, exported from runs/ by scripts/export_ui.py. index.json carries every
// report's verdict; <id>.json (the submission, lanes, timed model calls, activity) loads on demand.
const BASE = '/ui/data/crestal/'

// Landing demo: one of each outcome, plus a judged-invalid report the swarm verified anyway.
export const featured = ['260', '96', '277', '205', '580']

async function json(path) {
  const res = await fetch(BASE + path)
  if (!res.ok) throw Error(res.status + ' ' + res.statusText)
  return res.json()
}

let pending
export function loadArchive() {
  pending ??= json('index.json').then(build, (error) => {
    pending = null
    throw error
  })
  return pending
}

const median = (values) => {
  const sorted = values.filter((x) => x > 0).sort((a, b) => a - b)
  return sorted.length ? sorted[Math.floor(sorted.length / 2)] : null
}

function build(x) {
  const reports = new Map()
  for (const r of x.reports) {
    const v = { ...r.verdict, report: r.rid, title: r.title }
    const winner = v.verdict !== 'UNCONFIRMED' && v.winning_lane
    reports.set(r.rid, {
      ...r,
      verdict: v,
      status: 'done',
      round: v.rounds_run,
      lanes: new Map(
        r.lane_summary.map((l) => [l.id, { ...l, state: l.id === winner ? 'confirmed' : l.state }]),
      ),
      log: [],
      gens: [],
    })
  }
  const rest = [...reports.keys()].filter((id) => !featured.includes(id)).sort((a, b) => a - b)
  const speed = x.eval.speed
  const run = {
    archive: true,
    contest: x.contest,
    meta: x.run,
    rules: x.rules,
    families: x.families,
    otherEvals: x.other_evals,
    reports,
    order: [...featured.filter((id) => reports.has(id)), ...rest],
    evalData: x.eval,
    runDone: true,
    totalTokens: speed.prompt_tokens + speed.completion_tokens,
    forgeRuns: x.run.forge_runs,
    median: speed.tokens_per_s.p50,
    model: Object.entries(speed.models_served).sort((a, b) => b[1] - a[1])[0]?.[0],
    file: (rid, name) => x.run.files + '/' + rid + '/' + name,
    issue: (rid) => x.contest.judging + '/issues/' + rid,
    load: (r) => loadDetail(r),
  }
  return run
}

function laneRecord(l, r, calls) {
  const last = l.attempts.at(-1)
  const winner = r.verdict.verdict !== 'UNCONFIRMED' && r.verdict.winning_lane === l.id
  return {
    ...l,
    state: winner ? 'confirmed' : last?.state || 'queued',
    round: last?.round || 0,
    score: l.best,
    why: l.hypothesis.title,
    adapt: l.adapt_poc,
    dead: !l.alive,
    tps: median(calls.filter((c) => c.role === 'lane' && c.lane === l.id).map((c) => c.tokens_per_s)),
  }
}

// Resolves once the report's detail file is attached; a failed fetch can be retried.
export function loadDetail(r) {
  r.detailPromise ??= json(r.rid + '.json').then(
    (d) => {
      r.detail = d
      r.calls = d.calls
      r.log = d.log
      r.lanes = new Map(d.lanes.map((l) => [l.id, laneRecord(l, r, d.calls)]))
      r.loadError = false
      return r
    },
    (error) => {
      r.detailPromise = null
      r.loadError = true
      throw error
    },
  )
  return r.detailPromise
}
