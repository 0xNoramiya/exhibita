import { icon } from './icons.js'
import { $, esc, row, badge, severity, comparison, closest, verified, announce, fmt, inline, plain } from './shared.js'
import { featured } from './data.js'

const REPLAY_MS = 7000
const kinds = {
  claim: 'report',
  plan: 'branch',
  round: 'running',
  branch: 'branch',
  results: 'scan',
  fix: 'code',
  rejected: 'error',
  verified: 'confirmed',
  verdict: 'check',
}

export function setupDemo(run) {
  let id = featured[0],
    code = 'vulnerable',
    frame = 0,
    replaying = false,
    token = 0
  const root = $('#demo-body'),
    play = $('#play-demo'),
    live = $('#live-demo')
  let liveAbort = null
  const liveLabel = () => icon('activity') + 'Live<span class="play-label"> Nexus call</span>'
  const stopLabel = () => icon('close') + 'Stop<span class="play-label"> call</span>'
  function resetLive() {
    live.innerHTML = liveLabel()
    live.disabled = false
  }
  function cancelLive() {
    if (!liveAbort) return false
    liveAbort.abort()
    liveAbort = null
    resetLive()
    token++
    return true
  }
  const ids = featured.filter((key) => run.reports.has(key))
  root.innerHTML = `<div class="sample-inbox">
    <div class="inbox-label"><h3>Report inbox</h3><span>${ids.length} of ${run.order.length}</span></div>
    <div class="sample-rows">${ids.map((key) => row(run.reports.get(key), id === key, true)).join('')}</div>
    <label for="demo-picker">Report</label>
    <select id="demo-picker">${ids.map((key) => `<option value="${key}">#${key} · ${esc(plain(run.reports.get(key).title))}</option>`).join('')}</select>
  </div><div class="demo-detail"></div>`
  const panel = $('.demo-detail', root)
  const picker = $('#demo-picker')

  function detail(replay) {
    const r = run.reports.get(id),
      v = r.verdict
    panel.innerHTML = `<div class="case-meta"><span class="rid">#${esc(id)}</span>${badge(replay ? { status: 'running' } : r)}${severity(r.claimed)}</div>
      <h3 class="case-title">${inline(r.title)}</h3>
      <p class="case-claim">${inline(r.claim.claimed_impact)}</p>
      ${!replay && v.duplicate_of ? `<p class="finding-note">Same exploit trace as <a class="report-link" href="#dashboard/${esc(v.duplicate_of)}">#${esc(v.duplicate_of)}</a></p>` : ''}
      ${!replay && v.verdict === 'SEVERITY_MISMATCH' ? `<p class="finding-note">Claimed ${severity(r.claimed)} ${icon('arrow', 15)} Measured ${severity(v.measured_severity)} · rule ${esc(v.severity_rule)}</p>` : ''}
      ${!replay && r.truth.status === 'invalid' && verified(r) ? `<p class="finding-note warn">Judged invalid by Sherlock, flagged for review</p>` : ''}
      ${replay ? '<div class="timeline"></div>' : verified(r) ? comparison(v, code) : closest(v)}
      <div class="demo-foot">
        <span>${icon('time', 16)}${replay ? '<span class="clock">0.0</span> / ' : ''}${fmt(v.wall_s, 1)} s</span><span>${icon('branch', 16)}${fmt(v.lanes)} lanes · ${fmt(v.rounds_run)} round${v.rounds_run > 1 ? 's' : ''}</span>
        <a href="#dashboard/${esc(id)}" class="text-link">View report ${icon('arrow', 16)}</a>
      </div>`
  }

  // Plays the report's recorded activity log with its real timestamps, compressed to a few seconds.
  function timeline(r, t) {
    const shown = r.log.filter((e) => e.t <= t)
    const scale = Math.max(r.verdict.wall_s / (REPLAY_MS / 1000), 1)
    $('.clock', panel).textContent = fmt(Math.min(t, r.verdict.wall_s), 1)
    const box = $('.timeline', panel)
    box.innerHTML = `<h3>Recorded run · ${fmt(scale, 0)}× speed</h3>
      <ol>${shown
        .slice(-5)
        .map(
          (e, i, list) =>
            `<li class="${i === list.length - 1 && t < r.verdict.wall_s ? 'now' : 'done'} ev-${esc(e.kind)}">${icon(kinds[e.kind] || 'queued', 16)}<span><time>${fmt(e.t, 1)} s</time>${esc(e.text)}</span></li>`,
        )
        .join('')}</ol>`
  }
  function finish(announceIt) {
    cancelAnimationFrame(frame)
    replaying = false
    cancelLive()
    token++
    play.innerHTML = icon('play') + 'Replay<span class="play-label"> run</span>'
    detail(false)
    if (announceIt) announce('Replay complete. ' + $('.badge', panel).textContent)
  }
  function choose(key) {
    cancelLive()
    id = key
    code = 'vulnerable'
    picker.value = String(id)
    root
      .querySelectorAll('[data-report]')
      .forEach((btn) => btn.setAttribute('aria-current', btn.dataset.report === String(id)))
    $('#expand-demo').href = '#dashboard/' + id
    finish(false)
    announce('Report ' + id + ' selected')
  }
  play.onclick = async () => {
    cancelLive()
    if (replaying) return finish(false)
    const r = run.reports.get(id)
    replaying = true
    const mine = ++token
    play.innerHTML = icon('close') + 'Skip<span class="play-label"> replay</span>'
    try {
      await run.load(r)
    } catch {
      finish(false)
      announce('The recorded timeline could not be loaded')
      return
    }
    if (mine !== token) return
    detail(true)
    const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches
    const start = performance.now()
    const step = (now) => {
      if (mine !== token) return
      const t = reduced ? r.verdict.wall_s : ((now - start) / REPLAY_MS) * r.verdict.wall_s
      timeline(r, t)
      if (t < r.verdict.wall_s) frame = requestAnimationFrame(step)
      else frame = requestAnimationFrame(() => setTimeout(() => mine === token && finish(true), reduced ? 2400 : 1400))
    }
    frame = requestAnimationFrame(step)
  }
  // One real Fireworks Nexus call: claim extraction on the selected report,
  // streamed into the demo beside the recorded run's own extraction call.
  function liveView(r, recorded) {
    return `<div class="case-meta"><span class="rid">#${esc(id)}</span>${badge(r)}${severity(r.claimed)}</div>
      <h3 class="case-title">${inline(r.title)}</h3>
      <div class="live-call" role="region" aria-label="Live Nexus call">
        <div class="live-head"><h3>${icon('activity', 16)}Live Nexus call · claim extraction</h3><span class="live-state" role="status">connecting…</span></div>
        <p class="explain">A real request from this page to Fireworks Nexus (<code>model: auto</code>), with the same extraction prompt as the pipeline. The API key stays on the server.</p>
        <pre class="live-think" hidden></pre>
        <pre class="live-out" tabindex="0" aria-label="Model output"></pre>
        <p class="live-stats"></p>
        ${recorded ? `<p class="live-recorded">Recorded run: ${fmt(recorded.completion_tokens)} tokens in ${fmt(recorded.wall_s, 2)} s · ${fmt(recorded.tokens_per_s)} tok/s · ${esc(recorded.model)}</p>` : ''}
      </div>
      <div class="demo-foot"><span>${icon('time', 16)}${fmt(r.verdict.wall_s, 1)} s recorded verdict</span><a href="#dashboard/${esc(id)}" class="text-link">View report ${icon('arrow', 16)}</a></div>`
  }
  async function runLive() {
    const r = run.reports.get(id)
    cancelAnimationFrame(frame)
    replaying = false
    play.innerHTML = icon('play') + 'Replay<span class="play-label"> run</span>'
    cancelLive()
    const mine = ++token
    live.innerHTML = stopLabel()
    try {
      await run.load(r)
    } catch {
      if (mine === token) {
        resetLive()
        announce('The report text could not be loaded')
      }
      return
    }
    if (mine !== token) return
    const recorded = r.calls?.find((c) => c.role === 'extract')
    panel.innerHTML = liveView(r, recorded)
    const box = $('.live-call', panel),
      state = $('.live-state', panel),
      think = $('.live-think', panel),
      out = $('.live-out', panel),
      stats = $('.live-stats', panel)
    const ctrl = new AbortController()
    liveAbort = ctrl
    const started = performance.now()
    let tFirst = null,
      ttft = null,
      tLast = null,
      reasoning = '',
      content = '',
      served = '',
      tokens = null,
      cost = null
    const elapsed = () => (performance.now() - started) / 1000
    const speed = () => (tokens && tFirst && tLast > tFirst ? tokens / ((tLast - tFirst) / 1000) : null)
    const summary = () =>
      [
        ttft != null ? fmt((ttft - started) / 1000, 2) + ' s to first answer token' : '',
        tokens != null ? fmt(tokens) + ' tokens' : '',
        speed() ? fmt(speed()) + ' tok/s' : '',
        served,
        cost != null ? '$' + fmt(cost, 4) : '',
      ]
        .filter(Boolean)
        .join(' · ')
    const tick = setInterval(() => {
      if (mine !== token) return
      state.textContent = (content ? 'writing' : reasoning ? 'reasoning' : 'waiting for the first token') + ' · ' + fmt(elapsed(), 1) + ' s'
      stats.textContent = summary()
    }, 120)
    try {
      const res = await fetch('/api/nexus', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ report: r.rid, text: r.detail.submission }),
        signal: ctrl.signal,
      })
      if (!res.ok) {
        let detail = ''
        try {
          const j = await res.json()
          detail = j.body ? `${j.error} (HTTP ${j.status})\n${j.body}` : j.error || JSON.stringify(j)
        } catch {
          detail = await res.text().catch(() => '')
        }
        throw Error('HTTP ' + res.status + ' · ' + detail)
      }
      const reader = res.body.getReader(),
        decoder = new TextDecoder()
      let buffer = ''
      for (;;) {
        const { done, value } = await reader.read()
        if (done) break
        buffer += decoder.decode(value, { stream: true })
        const lines = buffer.split('\n')
        buffer = lines.pop()
        for (const line of lines) {
          if (!line.startsWith('data: ')) continue
          const payload = line.slice(6).trim()
          if (payload === '[DONE]') continue
          let chunk
          try {
            chunk = JSON.parse(payload)
          } catch {
            continue
          }
          if (chunk.error) throw Error(chunk.error)
          if (chunk.model) served = chunk.model
          if (chunk.usage) {
            tokens = chunk.usage.completion_tokens ?? tokens
            cost = chunk.usage.cost ?? null
          }
          const delta = chunk.choices?.[0]?.delta
          if (!delta) continue
          const rtext = delta.reasoning_content || delta.reasoning || ''
          const ctext = delta.content || ''
          if (!rtext && !ctext) continue
          const now = performance.now()
          if (tFirst == null) tFirst = now
          if (ctext && ttft == null) ttft = now
          tLast = now
          if (rtext) {
            reasoning += rtext
            think.hidden = false
            think.textContent = 'Reasoning · ' + reasoning
            think.scrollTop = think.scrollHeight
          }
          if (ctext) {
            content += ctext
            out.textContent = content
            out.scrollTop = out.scrollHeight
          }
          state.textContent = (content ? 'writing' : 'reasoning') + ' · ' + fmt(elapsed(), 1) + ' s'
          stats.textContent = summary()
        }
      }
      if (mine !== token) return
      out.scrollTop = 0
      box.classList.add('done')
      state.textContent = 'done · ' + fmt(elapsed(), 1) + ' s'
      stats.textContent = summary()
      announce('Live call finished. ' + summary())
    } catch (error) {
      if (ctrl.signal.aborted) return
      box.classList.add('failed')
      state.textContent = 'failed'
      out.textContent = error.message || String(error)
      stats.textContent = ''
      announce('Live call failed. ' + (error.message || ''))
    } finally {
      clearInterval(tick)
      if (liveAbort === ctrl) {
        liveAbort = null
        if (mine === token) resetLive()
      }
    }
  }
  live.onclick = () => {
    if (!liveAbort) return runLive()
    cancelLive()
    detail(false)
    announce('Live call stopped')
  }
  picker.onchange = () => choose(picker.value)
  root.onclick = (event) => {
    const item = event.target.closest('[data-report]')
    if (item) choose(item.dataset.report)
    const tab = event.target.closest('[data-code]')
    if (tab) {
      cancelLive()
      code = tab.dataset.code
      detail(false)
      $('[data-code="' + code + '"]', panel).focus({ preventScroll: true })
      announce($('.recorded', panel).textContent)
    }
  }
  detail(false)
  return () => {
    cancelLive()
    if (replaying) finish(false)
  }
}
