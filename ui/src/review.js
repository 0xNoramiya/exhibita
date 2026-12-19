import { $, announce, badge, esc, fmt, plain, result, segments, severity, verified } from './shared.js'
import { icon } from './icons.js'
import { batchFor, count, needsCheck, parseIds, reviewCsv, selection, six } from './review-data.js'

const stages = ['Select', 'Review', 'Summary']
const actions = ['Reviewed', 'Follow up']

function heading(step, title, description) {
  return `<header class="review-heading">
    <div class="review-topline">
      <span class="review-source">${icon('folder', 16)}Crestal Network <span>· March 2025</span></span>
      <ol aria-label="Review progress">${stages
        .map(
          (stage, i) =>
            `<li ${step === i ? 'aria-current="step"' : ''}><span>${i < step ? icon('check', 14) : i + 1}</span>${stage}</li>`,
        )
        .join('')}</ol>
    </div>
    <h1>${title}</h1><p>${description}</p>
  </header>`
}

function collect(root, run, draft) {
  const available = [...run.reports.keys()].sort((a, b) => a - b)
  root.innerHTML =
    heading(
      0,
      'Build a review queue',
      'Choose reports from the Crestal archive. Your browser groups them using recorded results.',
    ) +
    `<form id="batch-input" class="review-columns" novalidate>
      <div class="review-sheet intake">
        <div class="pair">
          <label for="report-ids">Report IDs</label>
          <button type="button" class="review-link" data-fill="six">${icon('plus', 16)}Use six reports</button>
        </div>
        <textarea id="report-ids" rows="3" placeholder="260, 277, 406" autocomplete="off" spellcheck="false"
          aria-describedby="id-hint id-feedback" maxlength="4096">${esc(draft.value)}</textarea>
        <div class="pair intake-hint"><span id="id-hint">Separate IDs with commas or spaces.</span>
          <button class="review-link" data-fill="clear" type="button">Clear</button>
        </div>
        <input id="batch-file" type="file" accept=".txt,.csv" hidden>
        <button type="button" class="import-ids" data-file>${icon('folder', 21)}
          <span>Import an ID list<small>TXT or CSV · one column · 4 KB max</small></span>${icon('plus')}</button>
        <div id="id-feedback" role="status"></div>
        <button type="submit" class="btn blue">Group reports ${icon('arrow', 19)}</button>
      </div>
      <section class="review-sheet archive-pick" aria-labelledby="pick-title">
        <div class="pair"><h2 id="pick-title">Available reports</h2>
          <button class="review-link" type="button" data-fill="all">Select all ${available.length}</button></div>
        <div class="id-grid">${available.map((id) => `<button type="button" data-pick="${id}" aria-pressed="false">#${id}</button>`).join('')}</div>
        <div class="selection-count" aria-live="polite"></div>
      </section>
    </form>
    <p class="review-note">${icon('book', 16)}No new tests or model calls. This review uses the saved verdicts from 31 reports.</p>`
  const form = $('#batch-input', root)
  const input = $('#report-ids', root)
  const message = $('#id-feedback', root)
  const file = $('#batch-file', root)
  function warn(text) {
    message.textContent = text
    input.setAttribute('aria-invalid', 'true')
  }
  function sync() {
    draft.value = input.value
    const data = parseIds(input.value, run.reports)
    for (const b of form.querySelectorAll('[data-pick]')) {
      b.setAttribute('aria-pressed', String(data.ids.includes(b.dataset.pick)))
    }
    $('.selection-count', form).textContent = `${data.ids.length} of ${available.length} selected`
    input.removeAttribute('aria-invalid')
    message.textContent = data.repeated ? `${count(data.repeated, 'repeated ID')} will be counted once.` : ''
    return data
  }
  function validate() {
    const { ids, unknown } = sync()
    if (unknown.length) {
      warn(
        `Unknown ID or format. Check “${unknown[0].slice(0, 24)}”${unknown.length > 1 ? ' and ' + (unknown.length - 1) + ' more' : ''}.`,
      )
    } else if (!ids.length) warn('Select or enter at least one report ID.')
    else return ids
    return null
  }
  input.oninput = sync
  input.onkeydown = (event) => {
    if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
      event.preventDefault()
      form.requestSubmit()
    }
  }
  form.onclick = (event) => {
    const button = event.target.closest('button[type=button]')
    if (!button) return
    const { pick, fill } = button.dataset
    if (button.hasAttribute('data-file')) return file.click()
    if (fill) input.value = selection(fill === 'six' ? six : fill === 'all' ? available : [])
    if (pick) {
      const { ids, unknown } = parseIds(input.value, run.reports)
      if (unknown.length) {
        validate()
        input.focus()
        return
      }
      input.value = selection(ids.includes(pick) ? ids.filter((id) => id !== pick) : [...ids, pick])
    }
    sync()
  }
  const importList = async (source) => {
    if (!source) return
    if (!/\.(txt|csv)$/i.test(source.name) || source.size > 4096) {
      warn('Choose a TXT or CSV file up to 4 KB. Your previous selection is unchanged.')
      return
    }
    try {
      const list = await source.text()
      if (!form.isConnected) return
      input.value = list
      if (validate())
        message.textContent = `Imported ${count(parseIds(list, run.reports).ids.length, 'unique ID')}.`
    } catch {
      warn('Could not read the file. Paste the IDs above instead.')
    }
  }
  file.onchange = () => {
    importList(file.files[0])
    file.value = ''
  }
  const drop = $('[data-file]', form)
  drop.ondragover = (event) => {
    event.preventDefault()
    drop.classList.add('dragging')
  }
  drop.ondragleave = () => drop.classList.remove('dragging')
  drop.ondrop = (event) => {
    event.preventDefault()
    drop.classList.remove('dragging')
    importList(event.dataTransfer.files[0])
  }
  form.onsubmit = (event) => {
    event.preventDefault()
    const ids = validate()
    if (!ids) return input.focus()
    draft.value = selection(ids)
    location.hash = 'review/' + ids.join(',')
  }
  sync()
}

// One source per row. Ribbons connect each selected ID to its recorded group.
function diagram(batch, mode, selected, choices) {
  const groups = batch[mode]
  return `<div class="review-map" aria-label="Selected reports grouped by ${mode}" role="group">
    ${groups
      .map((item) => {
        const height = 48 * item.ids.length
        const active = item.ids.includes(selected)
        const marked = mode === 'trace' && choices.get(item.key)
        const name = item.manual ? 'Individual' : `${mode === 'trace' ? 'Trace' : 'Text'} #${item.key}`
        const paths = item.ids
          .map(
            (id, i) =>
              `<path class="${id === selected ? 'picked' : ''}" d="M0 ${24 + i * 48} C90 ${24 + i * 48} 90 ${height / 2} 180 ${height / 2}"/>`,
          )
          .join('')
        return `<div class="review-group ${active ? 'chosen' : ''} ${item.manual ? 'manual' : ''}">
        <div>${item.ids.map((id) => `<button type="button" data-inspect="${id}" aria-pressed="${id === selected}">#${id}</button>`).join('')}</div>
        <svg aria-hidden="true" viewBox="0 0 180 ${height}" preserveAspectRatio="none">${paths}</svg>
        <button class="group-end" data-target="${item.ids[0]}">
          <span>${name}</span><small>${marked ? icon('check', 13) + marked : count(item.ids.length, 'report')}</small>
          <span class="sr">Inspect #${item.ids[0]}</span>
        </button></div>`
      })
      .join('')}
  </div>`
}

// The archived request is loaded only when the reviewer opens the timing details.
async function timing(panel, run, report) {
  const body = $('.timing-body', panel)
  body.textContent = 'Reading the saved model calls…'
  try {
    await run.load(report)
    const calls = report.calls.filter((c) => c.role === 'lane' && c.ok)
    const sample = calls.find((c) => c.lane === report.verdict.winning_lane) || calls[0]
    if (!sample) {
      body.textContent = 'No successful lane calls recorded for this report.'
      return
    }
    body.innerHTML = `<div class="timing-grid">
      <span>${esc(sample.lane)} · one call<b>${fmt(sample.wall_s, 1)} s</b></span>
      <span>Output tokens<b>${fmt(sample.completion_tokens)}</b></span>
      <span>Full report<b>${fmt(report.verdict.wall_s, 1)} s</b></span>
    </div>
    <p>Requested <code>model: ${esc(run.meta.model)}</code> · ${count(calls.length, 'successful lane call')}</p>
    <p>${esc(sample.lane)} served by <code>${esc(sample.model)}</code></p>`
  } catch {
    body.innerHTML =
      'Could not load the saved timing. <button type="button" class="review-link">Try again</button>'
    $('button', body).onclick = () => timing(panel, run, report)
  }
}

function evidence(run, id, item, index, total, decision) {
  const r = run.reports.get(id)
  const v = r.verdict
  const flags = item.ids.filter((key) => needsCheck(run.reports.get(key)))
  const tests = v.base_tests?.after_fix
  return `<div class="pair review-meta"><span>Report #${id}</span>${badge(r)}</div>
    <h2 class="review-title">${esc(plain(r.title))}</h2>
    <div class="review-facts"><span>Claimed ${severity(r.claimed)}</span>
      ${verified(r) ? `<span>Measured ${severity(v.measured_severity)}</span>` : ''}
      <span>Sherlock <b>${esc(r.truth.status)}</b></span></div>
    ${
      verified(r)
        ? `<div class="recorded-panel">
        <div class="pair"><h3>Recorded result</h3>
          ${segments(
            [
              ['original', 'Original'],
              ['fixed', 'Patched'],
            ],
            'original',
            'data-inspect-code',
            'Saved test version',
          )}</div>
        <div class="review-outcome" aria-live="polite">${result(v, 'original')}</div>
        ${tests ? `<p class="project-tests">${tests[0]} of ${tests[1]} project tests passed after the change.</p>` : ''}
      </div>`
        : `<div class="manual-explainer">${icon('unconfirmed', 21)}<p><b>Review individually.</b> The recorded run did not confirm this report. That leaves the claim open.</p></div>`
    }
    ${flags.length ? `<p class="review-flag">${icon('error', 17)}<span>Sherlock marked ${selection(flags)} invalid. Grouping reflects shared behavior, not payout eligibility.</span></p>` : ''}
    <details class="review-timing">
      <summary>${icon('activity', 17)}Nexus timing · recorded ${icon('down', 16)}</summary>
      <div class="timing-body" role="status"></div>
    </details>
    <div class="review-decision">
      <div class="pair"><h3>${item.manual ? 'Individual review' : 'Trace #' + item.key} · ${count(item.ids.length, 'report')}</h3>
        <span>${index + 1} of ${total}</span></div>
      <div class="choice-bar">
        <button type="button" class="btn plain" data-decision="1" aria-pressed="${decision === actions[1]}">Follow up ${icon('time', 16)}</button>
        <button type="button" class="btn blue" data-decision="0" aria-pressed="${decision === actions[0]}">Mark reviewed ${icon('check', 17)}</button>
      </div>
    </div>`
}

function inspect(root, run, batch, choices, save) {
  const { ids, trace } = batch
  const url = '#review/' + ids.join(',')
  let current = (trace.find((g) => !choices.has(g.key)) || trace[0]).ids[0]
  let mode = 'trace'
  const individual = trace.filter((group) => group.manual).length
  const breakdown = [
    trace.length > individual && count(trace.length - individual, 'trace group'),
    individual && count(individual, 'individual review'),
    'Based on saved Crestal results',
  ]
    .filter(Boolean)
    .join(' · ')
  root.innerHTML =
    heading(
      1,
      `${count(ids.length, 'report')} ${icon('arrow', 32)} <em>${count(trace.length, 'review')}</em>`,
      breakdown,
    ) +
    `<div class="review-columns review-work">
      <section class="review-sheet projection" aria-labelledby="comparison-title">
        <div class="pair"><h2 id="comparison-title">Group by</h2>
          ${segments(
            [
              ['trace', 'Trace'],
              ['text', 'Text'],
            ],
            mode,
            'data-projection',
            'Compare stored groupings',
          )}</div>
        <div id="review-plot"></div>
        <div class="pair map-foot"><a class="review-link" href="#review">${icon('prev', 15)} Edit IDs</a>
          <span id="review-status"></span></div>
      </section>
      <section aria-label="Selected report" class="review-sheet review-inspect" tabindex="-1"></section>
    </div>`
  const plot = $('#review-plot', root)
  const card = $('.review-inspect', root)
  const map = () => {
    root
      .querySelectorAll('[data-projection]')
      .forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.projection === mode)))
    const close = mode === 'trace' ? 'Execution trace' : 'Report wording'
    const caption =
      mode === 'trace'
        ? 'Select an ID to inspect its saved result.'
        : 'Comparison only. Review decisions still use traces.'
    plot.innerHTML = `<div class="pair map-total"><span>${close}</span>
      <b>${count(batch[mode].length, 'item')}</b></div>${diagram(batch, mode, current, choices)}
      <p class="map-description">${caption}</p>`
    $('#review-status', root).innerHTML =
      choices.size === trace.length
        ? `<a href="${url}/summary" class="review-link">View summary ${icon('arrow', 15)}</a>`
        : `${choices.size} / ${trace.length} reviewed`
  }
  const group = () => trace.find((item) => item.ids.includes(current))
  const select = (moveFocus = false) => {
    const item = group()
    const scroll = $('.review-map', plot)?.scrollTop || 0
    map()
    const active = $('[aria-pressed=true]', plot)
    const flow = $('.review-map', plot)
    flow.scrollTop = scroll
    const bounds = active.getBoundingClientRect()
    const viewport = flow.getBoundingClientRect()
    if (bounds.top < viewport.top || bounds.bottom > viewport.bottom) {
      flow.scrollTop += bounds.top - viewport.top - viewport.height / 2 + bounds.height / 2
    }
    card.innerHTML = evidence(run, current, item, trace.indexOf(item), trace.length, choices.get(item.key))
    const calls = $('details', card)
    calls.ontoggle = () => {
      if (calls.open && !$('.timing-body', calls).textContent) timing(calls, run, run.reports.get(current))
    }
    if (moveFocus) {
      card.focus({ preventScroll: true })
      card.scrollIntoView({ block: 'nearest' })
      announce(`Report ${current}. ${choices.size} of ${trace.length} review items complete.`)
    }
  }
  root.onclick = (event) => {
    const button = event.target.closest('button')
    if (!button) return
    const { projection, inspect, target, inspectCode, decision } = button.dataset
    if (projection) {
      mode = projection
      map()
      const active = $('[aria-pressed=true]', plot)
      const flow = $('.review-map', plot)
      flow.scrollTop =
        active.getBoundingClientRect().top - flow.getBoundingClientRect().top - flow.clientHeight / 2
      announce(`${count(batch[mode].length, 'item')} by ${mode}. Decisions use traces.`)
    }
    if (inspect || target) {
      current = inspect || target
      select(true)
    }
    if (inspectCode) {
      card
        .querySelectorAll('[data-inspect-code]')
        .forEach((b) => b.setAttribute('aria-pressed', String(b === button)))
      $('.review-outcome', card).innerHTML = result(run.reports.get(current).verdict, inspectCode)
    }
    if (decision !== undefined) {
      choices.set(group().key, actions[Number(decision)])
      save()
      const next = trace.find((g) => !choices.has(g.key))
      if (!next) {
        location.hash = url + '/summary'
        return
      }
      current = next.ids[0]
      mode = 'trace'
      select(true)
    }
  }
  select()
}

function summary(root, run, batch, choices, reset) {
  const total = batch.ids.length
  const follow = [...choices.values()].filter((action) => action === actions[1]).length
  const flags = batch.ids.filter((id) => needsCheck(run.reports.get(id)))
  root.innerHTML =
    heading(
      2,
      'Review complete',
      'These are your review decisions for this batch. The archived verdicts stay unchanged.',
    ) +
    `<section class="review-sheet review-summary" aria-label="Decision summary">
      <div class="summary-band">
        <dl>${[
          ['Reports', total],
          ['Review items', batch.trace.length],
          ['Follow up', follow],
        ]
          .map(([label, value]) => `<div><dt>${label}</dt><dd>${value}</dd></div>`)
          .join('')}</dl>
        <button class="btn blue" id="download-review">${icon('download', 18)}Download CSV</button>
      </div>
      <div class="review-lines">
        ${batch.trace
          .map(
            (item) => `<div class="review-line">
          <h2>${item.manual ? 'Individual' : 'Trace #' + item.key}</h2>
          <p>${selection(item.ids)}</p>
          <span class="item-status ${choices.get(item.key) === actions[0] ? 'signed' : 'pending'}">
            ${icon(choices.get(item.key) === actions[0] ? 'confirmed' : 'time', 17)}${choices.get(item.key)}
          </span></div>`,
          )
          .join('')}
      </div>
      ${flags.length ? `<p class="review-flag">${icon('error', 18)}<span>Sherlock marked ${selection(flags)} invalid. The export keeps both the archived verdict and Sherlock’s decision.</span></p>` : ''}
      <div class="pair summary-links">
        <a class="review-link" href="#review/${batch.ids.join(',')}">${icon('prev', 16)} Edit decisions</a>
        <button class="review-link" type="button" data-fresh>New batch ${icon('plus', 16)}</button>
      </div>
    </section>`
  $('#download-review', root).onclick = () => {
    const blob = new Blob([reviewCsv(run, batch, choices)], { type: 'text/csv;charset=utf-8' })
    const a = document.createElement('a')
    a.href = URL.createObjectURL(blob)
    a.download = 'exhibit-a-crestal-review.csv'
    a.click()
    setTimeout(() => URL.revokeObjectURL(a.href), 30000)
    announce(`CSV prepared for ${count(total, 'report')}.`)
  }
  $('[data-fresh]', root).onclick = () => {
    reset()
    location.hash = 'review'
  }
}

export function reviewDesk(run) {
  const draft = { value: '' }
  const sessionKey = 'exhibit-a.crestal.review.v1'
  let saved
  try {
    saved = JSON.parse(sessionStorage.getItem(sessionKey))
  } catch {
    /* In-memory mode */
  }
  function persist(next) {
    saved = next
    try {
      if (next) sessionStorage.setItem(sessionKey, JSON.stringify(next))
      else sessionStorage.removeItem(sessionKey)
    } catch {
      /* Storage is optional. */
    }
  }
  return (main, id, pane) => {
    const root = document.createElement('div')
    root.className = 'review-desk'
    main.replaceChildren(root)
    if (!id) return collect(root, run, draft)
    const { ids, unknown } = parseIds(id, run.reports)
    if (unknown.length || !ids.length || ids.join(',') !== id) {
      root.innerHTML = `<div class="blank"><h1>Batch unavailable</h1><p>Choose IDs from this Crestal archive.</p><a class="btn blue" href="#review">Select reports</a></div>`
      return
    }
    draft.value = selection(ids)
    const batch = batchFor(run, ids)
    const choices = new Map()
    if (saved?.batch === id) {
      for (const item of batch.trace) {
        const value = saved.choices?.[item.key]
        if (actions.includes(value)) choices.set(item.key, value)
      }
    }
    if (pane === 'summary' && choices.size === batch.trace.length) {
      summary(root, run, batch, choices, () => {
        draft.value = ''
        persist(null)
      })
    } else {
      if (pane) history.replaceState(null, '', '#review/' + id)
      inspect(root, run, batch, choices, () => persist({ batch: id, choices: Object.fromEntries(choices) }))
    }
  }
}
