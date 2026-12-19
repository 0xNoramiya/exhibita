import { icon } from './icons.js'
export const $ = (s, root = document) => root.querySelector(s)
export const esc = (value) =>
  String(value ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
  )
export const fmt = (n, d = 0) =>
  n == null || !Number.isFinite(+n)
    ? '–'
    : Number(n).toLocaleString('en-US', { minimumFractionDigits: d, maximumFractionDigits: d })
export const reportPath = (rid) => encodeURIComponent(String(rid))
// Report titles use Markdown code spans: `Payment::payWithERC20`.
export const inline = (text) =>
  String(text ?? '')
    .split(/(`[^`]+`)/)
    .map((part) => (/^`.+`$/.test(part) ? '<code>' + esc(part.slice(1, -1)) + '</code>' : esc(part)))
    .join('')
export const plain = (text) => String(text ?? '').replaceAll('`', '')
export function announce(text) {
  $('#announce').textContent = text
}
export const verdictTypes = {
  CONFIRMED: ['confirmed', 'Confirmed'],
  SEVERITY_MISMATCH: ['mismatch', 'Severity mismatch'],
  DUPLICATE_BY_TRACE: ['duplicate', 'Duplicate'],
  UNCONFIRMED: ['unconfirmed', 'Unconfirmed'],
  queued: ['queued', 'Queued'],
  running: ['running', 'In progress'],
  error: ['error', 'Error'],
}
export const status = (r) => r.verdict?.verdict || r.status
export const verified = (r) => !!r.verdict && status(r) !== 'UNCONFIRMED'

export function badge(r) {
  const [type, label] = verdictTypes[status(r)] || verdictTypes.queued
  return `<span class="badge ${type}">${icon(type, 14)}${label}</span>`
}
export function severity(name) {
  if (!name) return '–'
  const level = name === 'High' ? 'high' : name === 'Medium' ? 'medium' : 'low'
  return `<span class="severity ${level}"><span aria-hidden="true"><i></i><i></i><i></i></span>${esc(name)}</span>`
}
export function row(r, selected, demo = false) {
  const body = `<span class="row-meta"><span class="rid">#${esc(r.rid)}</span>${badge(r)}${severity(r.claimed)}</span>
    <span class="row-title">${r.title ? inline(r.title) : 'Untitled report'}</span>`
  const attr = `class="report-row" ${selected ? 'aria-current="true"' : ''} data-report="${esc(r.rid)}"`
  return demo
    ? `<button ${attr}>${body}</button>`
    : `<a href="#dashboard/${reportPath(r.rid)}" ${attr}>${body}</a>`
}

export function segments(items, active, attr, label) {
  return `<div class="segments" role="group" aria-label="${esc(label)}">${items
    .map(
      ([value, name]) =>
        `<button ${attr}="${esc(value)}" aria-pressed="${value === active}">${esc(name)}</button>`,
    )
    .join('')}</div>`
}

const moved = { victim_loss: 'Victim lost', attacker_gain: 'Attacker gained', protocol_loss: 'Protocol lost' }
const counted = { access_violations: 'forbidden call succeeded', dos_blocked: 'legitimate operation blocked' }
// Harness-measured impacts only: raw balance probes and the decimals entry are inputs, not results.
export function impactText(impacts, decimals = 18) {
  return Object.entries(impacts || {})
    .map(([key, x]) => [key.replace(/^exhibit_measured:/, ''), x])
    .filter(([key, x]) => x && !key.startsWith('exhibit_') && key !== 'token_decimals' && key !== 'decimals')
    .map(([key, x]) => {
      if (moved[key]) {
        const tokens = x / 10 ** decimals
        return moved[key] + ' ' + fmt(tokens, Number.isInteger(tokens) ? 0 : 2) + ' tokens'
      }
      if (counted[key]) return fmt(x) + ' ' + counted[key].replace(/(call|operation)/, x > 1 ? '$1s' : '$1')
      return key.replaceAll('_', ' ') + ' ' + fmt(x)
    })
    .join(' · ')
}
export function result(v, code, data) {
  const patched = code === 'fixed'
  const d = data || (patched ? v.fix_fail : v.vuln_pass)
  if (!d) return '<p class="muted">No recorded outcome for this version.</p>'
  const success = d.status === 'pass',
    stopped = d.status === 'fail'
  const title = success ? 'Test passed' : stopped && patched ? 'Reproduction blocked' : stopped ? 'Test failed' : d.status
  const body = success
    ? impactText(d.impacts, v.token_decimals) || (patched ? 'The change did not prevent reproduction.' : v.measured_impact)
    : d.reason
      ? 'Reverted: “' + d.reason + '”'
      : 'The reported behavior could not be reproduced.'
  const matched = patched ? stopped : success
  return `<div class="outcome${matched ? '' : ' unexpected'}">
    ${icon(matched ? 'confirmed' : 'error', 20)}
    <div><strong>${esc(title)} on ${patched ? 'patched' : 'original'} code</strong>
      <p>${esc(body)}</p>${!data && success && d.gas ? `<small>${fmt(d.gas)} gas · recorded run</small>` : ''}${data ? `<small>Sandbox result · ${fmt(d.seconds, 1)} s${d.ran_at ? ' · ' + esc(new Date(d.ran_at * 1000).toLocaleString()) : ''}</small>` : ''}</div></div>`
}
export function comparison(v, code = 'vulnerable', live = false) {
  return `<div class="compare">
    <div class="compare-head"><h3>Verification</h3>
      ${segments(
        [
          ['vulnerable', 'Original'],
          ['fixed', 'Patched'],
        ],
        code,
        'data-code',
        'Compare recorded test results',
      )}</div>
    <div class="recorded" aria-live="polite">${result(v, code)}</div>
    ${live && v.poc && v.fix_diff ? `<button class="btn plain compact" data-action="sandbox">${icon('play', 14)}Run on selected code</button><div class="sandbox-result" role="status"></div>` : ''}
  </div>`
}
export function closest(v) {
  const c = v.closest || {}
  const why = c.stalled_at || c.reason
  const headline = (v.stop_reason || 'Unconfirmed').replace(/^rejected by oracle: /, 'Closest attempt rejected: ')
  return `<div class="compare"><h3>Closest attempt</h3>
    <p class="muted">${esc(c.lane || '\u2013')}${c.round ? ' \u00b7 Round ' + esc(c.round) : ''}${c.score != null ? ' \u00b7 Score ' + fmt(c.score) : ''}${c.status ? ' \u00b7 ' + esc(c.status) : ''}</p>
    <div class="outcome neutral">${icon('unconfirmed', 20)}<div><strong>${esc(headline)}</strong>
      ${why && !headline.includes(why) ? `<p>${esc(why)}</p>` : ''}</div></div></div>`
}

export function showDialog(title, html, wide = false) {
  const d = $('#dialog')
  d.classList.toggle('wide', wide)
  d.innerHTML = `<div class="dialog-top"><h2 id="dialog-title">${esc(title)}</h2>
    <button class="icon-btn" aria-label="Close dialog" autofocus>${icon('close')}</button></div><div class="dialog-body">${html}</div>`
  $('button', d).onclick = () => d.close()
  d.onclick = (event) => {
    if (event.target === d) d.close()
  }
  d.showModal()
}

const keywords = new Set(
  ('pragma solidity contract interface library function modifier event error struct enum mapping returns return if else ' +
    'for while do break continue new delete emit revert require assert import is using memory storage calldata public ' +
    'private internal external view pure payable virtual override constant immutable address bool string bytes ' +
    'uint int uint8 uint16 uint32 uint64 uint128 uint256 int256 bytes4 bytes32 true false this msg block tx ' +
    'abstract constructor fallback receive unchecked try catch type').split(' '),
)
const tokens = /(\/\/[^\n]*|\/\*[\s\S]*?\*\/)|("(?:[^"\\\n]|\\.)*")|\b(0x[\da-fA-F]+|\d[\d_]*(?:e\d+)?)\b|([A-Za-z_$][\w$]*)/g
// Solidity colouring for read-only code views; every token is escaped before it is wrapped.
export function highlight(code) {
  let html = '',
    last = 0
  for (const m of String(code).matchAll(tokens)) {
    html += esc(code.slice(last, m.index))
    last = m.index + m[0].length
    const [token, comment, string, number, word] = m
    const kind = comment ? 'c' : string ? 's' : number ? 'n' : keywords.has(word) ? 'k' : /^[A-Z]/.test(word) ? 't' : ''
    html += kind ? `<span class="tk-${kind}">${esc(token)}</span>` : esc(token)
  }
  return html + esc(code.slice(last))
}

function external(url, text) {
  return /^https?:\/\//.test(url) ? `<a class="text-link" href="${url}" target="_blank" rel="noopener noreferrer">${text}</a>` : text
}
function prose(text) {
  return text
    .split(/(`[^`]+`)/)
    .map((part) =>
      /^`.+`$/.test(part)
        ? '<code>' + esc(part.slice(1, -1)) + '</code>'
        : esc(part)
            .replace(/!\[([^\]]*)\]\(([^)\s]+)[^)]*\)/g, (_, alt, url) => external(url, alt || 'Image'))
            .replace(/\[([^\]]+)\]\(([^)\s]+)[^)]*\)/g, (_, label, url) => external(url, label))
            .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>'),
    )
    .join('')
}
// The subset of Markdown that Sherlock submissions use: headings, fenced code, lists, links, bold.
// Images become links, so opening a report never loads third-party content.
export function markdown(source) {
  const out = []
  let para = [],
    list = null
  const flush = () => {
    if (para.length) out.push('<p>' + prose(para.join(' ')) + '</p>')
    if (list) out.push(`<${list.tag}>${list.items.map((item) => '<li>' + prose(item) + '</li>').join('')}</${list.tag}>`)
    para = []
    list = null
  }
  const lines = String(source).replace(/\r/g, '').split('\n')
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    const fence = line.match(/^\s*(```|~~~)\s*([\w+-]*)/)
    if (fence) {
      flush()
      const body = []
      while (++i < lines.length && !lines[i].trim().startsWith(fence[1])) body.push(lines[i])
      const code = body.join('\n')
      out.push(`<pre tabindex="0"><code>${/sol/i.test(fence[2]) || /pragma solidity|function /.test(code) ? highlight(code) : esc(code)}</code></pre>`)
      continue
    }
    const heading = line.match(/^(#{1,6})\s+(.*)$/)
    if (heading) {
      flush()
      const level = heading[1].length < 2 ? 3 : heading[1].length < 4 ? 4 : 5
      out.push(`<h${level}>${prose(heading[2])}</h${level}>`)
      continue
    }
    const item = line.match(/^\s*([-*+]|\d+[.)])\s+(.*)$/)
    if (item) {
      const tag = /\d/.test(item[1]) ? 'ol' : 'ul'
      if (para.length || list?.tag !== tag) flush()
      list ??= { tag, items: [] }
      list.items.push(item[2])
    } else if (!line.trim()) flush()
    else if (list && /^\s{2,}/.test(line)) list.items[list.items.length - 1] += ' ' + line.trim()
    else {
      if (list) flush()
      para.push(line.trim())
    }
  }
  flush()
  return out.join('')
}
