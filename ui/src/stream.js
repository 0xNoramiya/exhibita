// Original SSE event vocabulary and measurements. The view subscribes only
// in connected mode. Sample mode never opens a stream or sends requests.
import { reportPath } from './shared.js'

export const S = {
  reports: new Map(),
  order: [],
  active: null,
  pinned: false,
  offline: false,
  ring: [],
  lastProg: new Map(),
  totalTokens: 0,
  forgeRuns: 0,
  callTps: [],
  models: new Map(),
  runStart: null,
  runDone: false,
  lastTs: 0,
  evalData: null,
}

function report(rid) {
  if (!S.reports.has(rid)) {
    S.reports.set(rid, {
      rid,
      title: '',
      claimed: '',
      truth: {},
      status: 'queued',
      lanes: new Map(),
      round: 0,
      gens: [],
      log: [],
      claim: null,
      verdict: null,
    })
    S.order.push(rid)
  }
  return S.reports.get(rid)
}

const handlers = {
  run_start(e) {
    S.resultsMode = e.mode === 'results'
    S.runStart = e.ts
    S.runDone = false
  },
  inbox(e) {
    const r = report(e.report)
    Object.assign(r, {
      title: e.title || '',
      claimed: e.claimed_severity || '',
      truth: e.truth || {},
      pseudonym: e.pseudonym,
    })
  },
  report_start(e) {
    const r = report(e.report)
    r.status = 'running'
    r.started = e.ts
    if (!S.pinned) setActive(e.report)
  },
  claim(e) {
    const r = report(e.report)
    r.claim = e.claim
  },
  lanes_seeded(e) {
    const r = report(e.report)
    for (const l of e.lanes)
      r.lanes.set(l.id, {
        id: l.id,
        title: l.title,
        state: 'queued',
        round: 0,
        score: null,
        why: l.title,
        tps: null,
        dead: false,
        adapt: l.adapt_poc,
      })
  },
  round_start(e) {
    const r = report(e.report)
    r.round = e.round
  },
  lane_state(e) {
    laneUpdate(e.report, e.lane, { state: e.state, round: e.round })
  },
  lane_gen(e) {
    const r = report(e.report)
    r.gens.push(e)
    laneUpdate(e.report, e.lane, { tps: e.tps })
    if (e.model) S.models.set(e.model, (S.models.get(e.model) || 0) + 1)
  },
  lane_result(e) {
    S.forgeRuns += e.state === 'compile_error' || e.state === 'rejected' ? 0 : 1
    laneUpdate(e.report, e.lane, {
      state: e.state,
      score: e.score,
      why: e.why + (e.stalled_at ? ` · ${e.stalled_at}` : ''),
    })
  },
  lane_branch(e) {
    const r = report(e.report)
    const dead = r.lanes.get(e.killed)
    if (dead) dead.dead = true
    r.lanes.set(e.child, {
      id: e.child,
      title: `branch of ${e.parent}`,
      state: 'queued',
      round: e.round,
      score: null,
      why: `branch of ${e.parent}: ${e.mutation}`,
      tps: null,
      dead: false,
    })
    logLine(e.report, `round ${e.round}: killed ${e.killed}, branched ${e.parent} → ${e.child}`)
  },
  compile(e) {
    logLine(e.report, `round ${e.round}: ${e.files} files compiled in one solc job → ${e.compiled} ok, ${e.wall}s`)
  },
  fix_check(e) {
    logLine(
      e.report,
      `fix-fail oracle on ${e.lane}: ${e.verdict}${e.locations ? ' @ ' + e.locations.join(', ') : ''}`,
    )
    if (e.verdict === 'fix_fail')
      laneUpdate(e.report, e.lane, {
        state: 'confirmed',
        why: 'passes on vulnerable code, fails after minimal fix',
      })
  },
  swarm_note(e) {
    logLine(e.report, e.note)
  },
  report_error(e) {
    report(e.report).status = 'error'
    logLine(e.report, 'error: ' + e.error)
  },
  llm_progress(e) {
    trackTokens(e)
  },
  llm_call(e) {
    const key = `${e.report}|${e.lane}|${e.role}`
    const last = S.lastProg.get(key)
    const delta = e.completion_tokens - (last ? last.tokens : 0)
    if (delta > 0 && !S.resultsMode) pushTokens(e.ts, delta)
    S.lastProg.delete(key)
    S.totalTokens += e.prompt_tokens + e.completion_tokens
    if (e.tokens_per_s > 0) S.callTps.push(e.tokens_per_s)
    if (e.model_served && e.role !== 'lane') S.models.set(e.model_served, (S.models.get(e.model_served) || 0) + 1)
    const sorted = [...S.callTps].sort((a, b) => a - b)
    S.median = sorted[Math.floor(sorted.length / 2)]
    const top = [...S.models.entries()].sort((a, b) => b[1] - a[1])[0]
    if (top) S.model = top[0].split('/').pop()
  },
  verdict(e) {
    const r = report(e.report)
    r.status = 'done'
    r.verdict = e
    if (e.winning_lane) laneUpdate(e.report, e.winning_lane, { state: 'confirmed' })
    if (S.resultsMode) {
      S.forgeRuns += e.attempts || 0
    }
    if (S.resultsMode && !S.active) setActive(e.report)
  },
  run_done() {
    S.runDone = true
    loadEvaluation()
  },
  replay_start(e) {
    S.speed = e.speed
  },
}

function trackTokens(e) {
  const key = `${e.report}|${e.lane}|${e.role}`
  const last = S.lastProg.get(key)
  let delta = e.est_tokens
  if (last && e.elapsed >= last.elapsed) delta = e.est_tokens - last.tokens
  S.lastProg.set(key, { tokens: e.est_tokens, elapsed: e.elapsed })
  if (delta > 0) pushTokens(e.ts, delta)
  if (e.lane && e.elapsed > 0.05)
    laneUpdate(e.report, e.lane, { tps: Math.round(e.est_tokens / Math.max(0.05, e.elapsed - (e.ttft || 0))) })
}

function pushTokens(ts, n) {
  S.ring.push([ts, n])
  S.lastTs = Math.max(S.lastTs, ts)
  if (S.ring.length % 256 === 0) S.ring = S.ring.filter(([t]) => t > S.lastTs - 10)
}

function laneUpdate(rid, lane, patch) {
  if (!rid || !lane) return
  const r = report(rid)
  if (!r.lanes.has(lane))
    r.lanes.set(lane, { id: lane, state: 'queued', round: 0, score: null, why: '', tps: null, dead: false })
  const l = r.lanes.get(lane)
  if (l.state === 'confirmed' && patch.state && patch.state !== 'confirmed') delete patch.state
  Object.assign(l, patch)
}

function logLine(rid, text) {
  const r = report(rid)
  r.log.push(text)
}

export function setActive(rid) {
  S.active = rid
  const r = S.reports.get(rid)
  if (S.resultsMode && r && !r.lanesLoaded) {
    r.lanesLoaded = true
    r.loading = true
    loadRecordedLanes(r)
      .catch(() => {
        r.loadError = true
      })
      .finally(() => {
        r.loading = false
        refresh()
      })
  }
}

// Results mode: show the recorded swarm (last attempt of every lane) from runs/<id>/lanes.json.
async function loadRecordedLanes(r) {
  const res = await fetch(`/runs/${reportPath(r.rid)}/lanes.json`)
  if (!res.ok) throw Error(res.statusText)
  const lanes = await res.json()
  const stateOf = (a) =>
    ({
      compile_error: 'compile_error',
      rejected: 'rejected',
      timeout: 'timeout',
      infra_error: 'error',
      pass: Object.keys(a.impacts || {}).some((k) => k.startsWith('exhibit_measured:') && a.impacts[k] > 0)
        ? 'impact_measured'
        : 'passing',
    })[a.status] || ((a.reason || '').toLowerCase().startsWith('assert') ? 'assert_failed' : 'reverted')
  for (const l of lanes) {
    const a = l.attempts[l.attempts.length - 1]
    if (!a) continue
    r.lanes.set(l.id, {
      id: l.id,
      state: stateOf(a),
      round: a.round,
      score: a.score,
      why: `${l.hypothesis.title}${a.stalled_at ? ' · ' + a.stalled_at : ''}`,
      tps: null,
      dead: !l.alive,
      adapt: l.adapt_poc,
    })
  }
  if (
    r.verdict &&
    r.verdict.winning_lane &&
    r.lanes.has(r.verdict.winning_lane) &&
    r.verdict.verdict !== 'UNCONFIRMED'
  )
    r.lanes.get(r.verdict.winning_lane).state = 'confirmed'
  r.round = r.verdict ? r.verdict.rounds_run : r.round
}

let refresh = () => {},
  source,
  retry,
  timer

export function startStream(onChange) {
  // High-frequency lane events update the lane panel only. Batch history
  // bursts so the rest of the reader stays usable while tokens stream in.
  const changes = new Set()
  refresh = (type = 'run') => {
    changes.add(type)
    if (timer) return
    timer = setTimeout(() => {
      timer = null
      onChange([...changes])
      changes.clear()
    }, 150)
  }
  connect()
}
export function connect() {
  clearTimeout(retry)
  source?.close()
  source = new EventSource('/events')
  source.onopen = () => {
    S.offline = false
    refresh()
  }
  source.onmessage = (message) => {
    const event = JSON.parse(message.data)
    if (event.replayed) S.replaying = true
    if (Object.hasOwn(handlers, event.type)) handlers[event.type](event)
    if (event.type === 'history_end') S.history = true
    refresh(event.type)
  }
  source.onerror = () => {
    source.close()
    S.offline = true
    refresh()
    retry = setTimeout(connect, 2000)
  }
}
export async function loadEvaluation() {
  S.evalError = false
  try {
    const res = await fetch('/api/eval')
    if (!res.ok) throw Error(res.statusText)
    S.evalData = await res.json()
  } catch {
    S.evalError = true
  } finally {
    refresh()
  }
}
export function throughput() {
  const now = S.lastTs
  S.ring = S.ring.filter(([ts]) => ts > now - 10)
  if (S.runDone || (!S.replaying && Date.now() / 1000 - now >= 3)) return 0
  return S.ring.filter(([ts]) => ts > now - 1).reduce((a, [, n]) => a + n, 0)
}
