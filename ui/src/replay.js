import { $, esc, fmt, plain, reportPath, announce } from './shared.js'
import { icon } from './icons.js'
import { blank } from './report.js'
import { stats } from './analysis-views.js'

// Preserve the original per-round comparison. The slowest lane of a round
// bounds generation time. Reconstruct rounds from call starts in results mode.
function timings(r, calls) {
  const v = r.verdict
  const lanes = calls.filter((c) => c.role === 'lane').sort((a, b) => a.started_at - b.started_at)
  const call = lanes.filter((c) => c.lane === v.winning_lane).at(-1)
  if (!call) return
  let gens = r.gens
  if (!gens.length) {
    let round = 0,
      prev = null
    gens = lanes.map((c) => {
      if (prev === null || c.started_at - prev > 5) round++
      prev = c.started_at
      return { round, wall: c.wall_s, tokens: c.completion_tokens, ttft: c.ttft_s }
    })
  }
  const byRound = {}
  for (const g of gens) {
    const x = (byRound[g.round] ??= { real: 0, sim: 0 })
    x.real = Math.max(x.real, g.wall)
    x.sim = Math.max(x.sim, (g.ttft || 0) + g.tokens / 100)
  }
  const simTotal = Object.values(byRound).reduce((s, x) => s - x.real + x.sim, v.wall_s)
  const marks = call.stream_marks || []
  const realEnd = marks.at(-1)?.[0] || call.wall_s
  const ttft = call.ttft_s || 0
  const simEnd = ttft + call.completion_tokens / 100
  return { call, simTotal, realEnd, simEnd, marks, ttft }
}

export function performancePage(run, selected) {
  const records = [...run.reports.values()].filter((r) => r.verdict?.poc && r.verdict.winning_lane)
  const r = records.includes(selected) ? selected : records[0]
  const rate =
    '<span id="live-rate">0</span> tok/s<svg class="spark" viewBox="0 0 180 32" aria-hidden="true"><polyline points=""/></svg>'
  const header = stats([
    ['Median decode per call', '<span id="median">' + fmt(run.median) + '</span> tok/s'],
    ['Total tokens', run.archive ? fmt(run.totalTokens) : '<span id="tokens">' + fmt(run.totalTokens) + '</span>'],
    ...(run.archive
      ? [
          ['Model calls', fmt(run.evalData.speed.llm_calls)],
          ['Sandboxed test runs', fmt(run.forgeRuns)],
        ]
      : [
          ['Forge runs', '<span id="forge">' + fmt(run.forgeRuns) + '</span>'],
          ['Live throughput', rate],
        ]),
  ])
  return `${header}<section class="sheet speed">
    <div class="section-title"><h2>Generation replay</h2>
    ${
      r
        ? `<select id="speed-report" aria-label="Report to replay">${records
            .map(
              (x) =>
                `<option value="${reportPath(x.rid)}" ${x === r ? 'selected' : ''}>#${esc(x.rid)} · ${esc(plain(x.title))}</option>`,
            )
            .join('')}</select>`
        : ''
    }</div>
    <div id="speed-content">${
      r
        ? '<p class="skeleton" role="status">Loading timings…</p>'
        : blank('No winning lane yet', 'Reports with a recorded winning lane appear here.', '', 'activity')
    }</div>
    </section><p class="explain">Most frequent model · <span id="model">${esc(run.model || '–')}</span></p>`
}
export function mountReplay(run) {
  const select = $('#speed-report')
  if (!select) return
  const r = run.reports.get(run.order.find((id) => reportPath(id) === select.value))
  const v = r.verdict
  const node = $('#speed-content')
  const abort = new AbortController()
  let frame
  async function load() {
    try {
      const calls = run.archive
        ? (await run.load(r)).calls
        : await fetch('/api/calls/' + reportPath(r.rid), { signal: abort.signal }).then((res) => {
            if (!res.ok) throw Error(res.statusText)
            return res.json()
          })
      const times = timings(r, calls)
      if (!times) {
        node.innerHTML = blank(
          'Timing unavailable',
          'Select a report with a recorded generation call.',
          '',
          'time',
        )
        return
      }
      init(times)
    } catch (error) {
      if (error.name === 'AbortError') return
      node.innerHTML = blank(
        'Could not load timings',
        'Check the connection or choose another report.',
        '<button class="btn compact plain" data-retry>Retry</button>',
        'error',
      )
      $('[data-retry]', node).onclick = load
    }
  }

  function init({ call, simTotal, realEnd, simEnd, marks, ttft }) {
    const columns = ['Recorded · ' + esc(call.model || 'Nexus'), 'Simulated · 100 tok/s']
    node.innerHTML = `<p class="explain">Lane ${esc(v.winning_lane)} · Round ${fmt(v.winning_round)} · ${fmt(call.completion_tokens)} tokens · ${fmt(call.tokens_per_s)} tok/s · ${fmt(ttft, 2)} s to first token</p>
      <p class="explain">Time to verdict · ${fmt(v.wall_s)} s recorded, ≈ ${fmt(simTotal)} s at 100 tok/s with the same test and compile time. Each round waits for its slowest lane.</p>
      <div class="play-controls"><button class="btn blue compact" data-play></button>
        <input type="range" min="0" max="${Math.max(realEnd, simEnd)}" value="0" step=".01" aria-label="Playback position in seconds">
        <button class="icon-btn" data-reset aria-label="Restart playback">${icon('replay')}</button></div>
      <div class="race">${columns
        .map(
          (label) => `<div><div class="speed-head"><strong>${label}</strong><span></span></div>
        <div class="track"><span></span></div><pre tabindex="0" aria-label="${label}"></pre></div>`,
        )
        .join('')}</div>`
    const button = $('[data-play]', node),
      slider = $('input', node)
    const parts = [...node.querySelectorAll('.race>div')].map((el) => ({
      clock: $('.speed-head span', el),
      bar: $('.track span', el),
      code: $('pre', el),
    }))
    const total = Math.max(realEnd, simEnd)
    let time = 0,
      playing = false,
      start
    const reduced = matchMedia('(prefers-reduced-motion: reduce)')
    function update(t) {
      time = Math.min(total, t)
      slider.value = time
      let recorded = time / realEnd
      if (marks.length) {
        const current = marks.findLast((m) => m[0] <= time)
        recorded = (current?.[2] || 0) / Math.max(1, marks.at(-1)[2])
      }
      const fractions = [recorded, Math.max(0, (time - ttft) / (simEnd - ttft))]
      parts.forEach(({ clock, bar, code }, i) => {
        const duration = i ? simEnd : realEnd
        const progress = Math.min(time / duration, 1)
        clock.textContent = fmt(progress * duration, 1) + ' / ' + fmt(duration, 1) + ' s'
        bar.style.transform = 'scaleX(' + progress + ')'
        const content =
          time === 0
            ? 'Ready for playback'
            : reduced.matches && playing && progress < 1
              ? 'Playing…'
              : v.poc.slice(0, Math.floor(fractions[i] * v.poc.length)) || 'Waiting for the first token…'
        if (code.textContent !== content) {
          code.textContent = content
          code.scrollTop = code.scrollHeight
        }
      })
    }
    function label() {
      button.innerHTML = playing
        ? icon('pause', 15) + 'Pause'
        : icon('play', 15) + (time === total ? 'Replay' : time ? 'Resume' : 'Play')
    }
    function step(now) {
      const elapsed = Math.max(0, (now - start) / 1000)
      if (elapsed >= total || elapsed - time >= 0.04) update(elapsed)
      if (time < total) frame = requestAnimationFrame(step)
      else {
        playing = false
        label()
        announce('Replay complete')
      }
    }
    function play(reset) {
      cancelAnimationFrame(frame)
      if (reset || time === total) update(0)
      start = performance.now() - time * 1000
      playing = reset || !playing
      if (!playing) update(time)
      label()
      if (playing) frame = requestAnimationFrame(step)
    }
    slider.oninput = () => {
      playing = false
      cancelAnimationFrame(frame)
      update(+slider.value)
      label()
    }
    button.onclick = () => play(false)
    $('[data-reset]', node).onclick = () => play(true)
    update(0)
    label()
  }
  load()
  return () => {
    cancelAnimationFrame(frame)
    abort.abort()
  }
}
