import { $, esc, fmt } from './shared.js'
import { icon } from './icons.js'

// Streams one claim-extraction call from /api/nexus (ui/api/nexus.mjs).
// onUpdate gets a snapshot after every chunk and every 120 ms while waiting;
// the promise resolves with the final snapshot or rejects with the HTTP
// status and body in its message.
export async function streamClaim({ report, text, signal, onUpdate }) {
  const started = performance.now()
  const snap = { phase: 'connecting', reasoning: '', content: '', served: '', tokens: null, cost: null, ttft: null, tps: null, elapsed: 0 }
  let first = null,
    last = null
  const push = (phase) => {
    snap.phase = phase
    snap.elapsed = (performance.now() - started) / 1000
    snap.tps = snap.tokens && first != null && last > first ? snap.tokens / ((last - first) / 1000) : null
    onUpdate?.({ ...snap })
  }
  push('connecting')
  const timer = setInterval(() => push(snap.phase), 120)
  try {
    const res = await fetch('/api/nexus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ report, text }),
      signal,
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
        if (chunk.model) snap.served = chunk.model
        if (chunk.usage) {
          snap.tokens = chunk.usage.completion_tokens ?? snap.tokens
          snap.cost = chunk.usage.cost ?? null
        }
        const delta = chunk.choices?.[0]?.delta
        if (!delta) continue
        const rtext = delta.reasoning_content || delta.reasoning || ''
        const ctext = delta.content || ''
        if (!rtext && !ctext) continue
        const now = performance.now()
        if (first == null) first = now
        if (ctext && snap.ttft == null) snap.ttft = (now - started) / 1000
        last = now
        if (rtext) snap.reasoning += rtext
        if (ctext) snap.content += ctext
        push(snap.content ? 'writing' : 'reasoning')
      }
    }
    push('done')
    return { ...snap }
  } finally {
    clearInterval(timer)
  }
}

export const recordedExtract = (r) => r.calls?.find((c) => c.role === 'extract')

export function recordedLine(c) {
  return c
    ? `Recorded run: ${fmt(c.completion_tokens)} tokens in ${fmt(c.wall_s, 2)} s · ${fmt(c.tokens_per_s)} tok/s · ${esc(c.model)}`
    : ''
}

export function claimSummary(s) {
  return [
    s.ttft != null ? fmt(s.ttft, 2) + ' s to first answer token' : '',
    s.tokens != null ? fmt(s.tokens) + ' tokens' : '',
    s.tps ? fmt(s.tps) + ' tok/s' : '',
    s.served,
    s.cost != null ? '$' + fmt(s.cost, 4) : '',
  ]
    .filter(Boolean)
    .join(' · ')
}

// Shared markup: the landing demo and the report overview both mount this.
export function liveBlock(recorded, action = '') {
  return `<div class="live-call">
    <div class="live-head"><h3>${icon('activity', 16)}Live Nexus call · claim extraction</h3>
      <div class="live-tools"><span class="live-state" role="status">connecting…</span>${action}</div></div>
    <p class="explain">A real request from this page to Fireworks Nexus (<code>model: auto</code>), with the same extraction prompt as the pipeline. The API key stays on the server.</p>
    <pre class="live-think" hidden></pre>
    <pre class="live-out" tabindex="0" role="log" aria-live="off" aria-label="Model output"></pre>
    <p class="live-stats"></p>
    <p class="live-recorded">${recordedLine(recorded)}</p>
  </div>`
}

const phases = { connecting: 'connecting…', waiting: 'waiting for the first token', reasoning: 'reasoning', writing: 'writing', done: 'done' }

export function updateLive(box, snap) {
  const state = $('.live-state', box),
    think = $('.live-think', box),
    out = $('.live-out', box),
    stats = $('.live-stats', box)
  state.textContent = (phases[snap.phase] || snap.phase) + (snap.phase === 'connecting' ? '' : ' · ' + fmt(snap.elapsed, 1) + ' s')
  if (snap.reasoning) {
    think.hidden = false
    think.textContent = 'Reasoning · ' + snap.reasoning
    think.scrollTop = think.scrollHeight
  }
  if (snap.content) {
    out.textContent = snap.content
    out.scrollTop = snap.phase === 'done' ? 0 : out.scrollHeight
  }
  stats.textContent = claimSummary(snap)
  box.classList.toggle('done', snap.phase === 'done')
}

export function failLive(box, message) {
  box.classList.add('failed')
  $('.live-state', box).textContent = 'failed'
  $('.live-out', box).textContent = message
  $('.live-stats', box).textContent = ''
}
