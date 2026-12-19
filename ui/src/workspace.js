import { $, announce, esc, fmt, plain, reportPath, row, showDialog, status, verdictTypes } from './shared.js'
import { icon } from './icons.js'
import { S, connect, loadEvaluation, setActive, startStream, throughput } from './stream.js'
import { blank, downloadRecord, openFile, reportDetail, reportPane, runSelectedVersion } from './report.js'
import { clusters, evaluation, noMatch, scoreboard } from './analysis-views.js'
import { mountReplay, performancePage } from './replay.js'
import { reviewDesk } from './review.js'
import { claimSummary, failLive, streamClaim, updateLive } from './live.js'

const views = {
  dashboard: ['inbox', 'Inbox'],
  review: ['scan', 'Review'],
  scoreboard: ['table', 'Scoreboard', 'Every report in the run beside Sherlock’s final judging.'],
  clusters: [
    'layers',
    'Clusters',
    'Reports whose exploits share a trace fingerprint, beside groups built from report wording.',
  ],
  performance: [
    'activity',
    'Performance',
    'A winning lane’s recorded generation, token by token, against the same output at 100 tok/s.',
  ],
  evaluation: ['chart', 'Evaluation', 'Agreement with the judges, the held-out contest, and every other run.'],
}
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
function filters(run, state) {
  const choices = Object.entries(verdictTypes).filter(
    ([key]) => run.order.some((id) => status(run.reports.get(id)) === key) || key === state.filter,
  )
  return `<div class="filters">
    <label class="search">${icon('search', 17)}<input autocomplete="off" type="search" id="search" placeholder="Search" aria-label="Search by report title, ID or submitter" value="${esc(state.query)}"></label>
    <label class="filter" title="Filter by verdict">${icon('filter', 17)}
      <select aria-label="Filter by verdict" id="verdict-filter"><option value="">All verdicts</option>
        ${choices.map(([key, [, name]]) => `<option value="${key}" ${state.filter === key ? 'selected' : ''}>${key === 'SEVERITY_MISMATCH' ? 'Mismatch' : name}</option>`).join('')}
      </select>${icon('down', 13)}</label></div>`
}
function recordsFor(run, state) {
  const query = state.query.trim().toLowerCase()
  return run.order
    .map((id) => run.reports.get(id))
    .filter(
      (r) =>
        (!state.filter || status(r) === state.filter) &&
        ('#' + r.rid + ' ' + plain(r.title) + ' ' + (r.pseudonym || '')).toLowerCase().includes(query),
    )
}
function flip(before) {
  if (reduced.matches) return
  document.querySelectorAll('[data-chip]').forEach((el, i) => {
    const a = before.get(el.dataset.chip)
    if (!a) return
    const b = el.getBoundingClientRect()
    el.animate([{ transform: `translate(${a.left - b.left}px,${a.top - b.top}px)` }, { transform: 'none' }], {
      duration: 380,
      delay: Math.min(i * 7, 150),
      easing: 'cubic-bezier(.2,.8,.2,1)',
      fill: 'backwards',
    })
  })
}
export function workspace(root, archive, query) {
  const run = query.get('source') === 'live' ? S : archive
  const state = {
    view: '',
    pane: '',
    id: '',
    current: null,
    grouping: 'trace',
    sort: '',
    reverse: false,
    filter: '',
    query: '',
    code: 'vulnerable',
    lane: null,
    preview: run.archive && query.get('preview'),
  }
  let dispose,
    listScroll = 0,
    clock
  const rateHistory = []
  const selected = () => run.reports.get(state.current)
  root.innerHTML = `<header class="app-header"><a class="brand" href="#home"><img src="/ui/art/mark.svg" alt="" width="32" height="29">Exhibit A</a>
    <nav aria-label="Workspace">${Object.entries(views)
      .filter(([key]) => key !== 'review' || run.archive)
      .map(([key, [symbol, label]]) => `<a href="#${key}" data-view="${key}">${icon(symbol, 17)}${label}</a>`)
      .join('')}</nav>
    ${run.archive ? '<button class="sample recorded-run" data-action="info">Recorded run</button>' : '<span class="run-state"></span>'}
    <a class="icon-btn docs" href="https://github.com/0xNoramiya/exhibita#readme" target="_blank" rel="noopener" title="Documentation" aria-label="Documentation">${icon('book')}</a>
  </header><div id="connection"></div><main id="board-main" tabindex="-1"></main>`
  const main = $('#board-main')
  const review = run.archive && reviewDesk(run)

  function inbox() {
    const records = recordsFor(run, state)
    return `<h1 class="sr">Triage board</h1><div class="reader ${state.id ? 'show-report' : ''}">
      <aside class="sidebar" aria-label="Report inbox">
        <div class="sidebar-top"><h2>Report inbox <span id="count">${records.length}</span></h2>
        ${filters(run, state)}</div>
        <div class="report-list">${rows(records)}</div>
      </aside>
      <article class="detail" tabindex="-1">${detail(records)}</article>
    </div>`
  }
  function rows(records) {
    return records.map((r) => row(r, r.rid === state.current)).join('') || noMatch()
  }
  function detail(records) {
    const r = selected()
    if (!r)
      return blank(
        'Report unavailable',
        'Choose a report from the inbox.',
        '<a href="#dashboard" class="btn plain compact">Back to inbox</a>',
        'report',
      )
    const index = records.indexOf(r)
    const go = (offset, label, symbol) => {
      const target = records[index + offset]
      return target
        ? `<a href="#dashboard/${reportPath(target.rid)}" class="icon-btn" aria-label="${label} report">${icon(symbol, 16)}</a>`
        : `<button disabled class="icon-btn" aria-label="${label} report">${icon(symbol, 16)}</button>`
    }
    return `<div class="detail-in">
      <div class="detail-top">
        <a href="#dashboard" class="back">${icon('prev', 16)}Inbox</a>
        <div class="crumb">${icon('folder', 17)}${run.archive ? esc(run.contest.name) : 'Reports'} ${icon('next', 13)} <span>Report #${esc(r.rid)}</span></div>
        <div class="detail-actions">
          ${!run.archive && run.pinned && !run.runDone ? '<a href="#dashboard" class="text-link">Follow run</a>' : ''}
          ${r.verdict ? `<button class="btn compact plain" data-action="download" aria-label="Export JSON for this verdict">${icon('download', 16)}<span>Export JSON</span></button>` : ''}
          <div class="adjacent">${go(-1, 'Previous', 'prev')}${go(1, 'Next', 'next')}</div>
        </div>
      </div>${reportDetail(r, run, state)}</div>`
  }
  function panel() {
    const [symbol, title, description] = views[state.view]
    const bodies = {
      scoreboard:
        () => `<div class="score-panel"><div class="tools">${filters(run, state)}<span id="count">${recordsFor(run, state).length} reports</span></div>
        <div id="score-list">${scoreboard(recordsFor(run, state), state)}</div></div>`,
      performance: () => performancePage(run, selected()),
      clusters: () => clusters(run, state),
      evaluation: () => evaluation(run),
    }
    return `<div class="app-panel"><div class="panel-head"><div><div class="crumb">${icon(symbol, 17)} ${run.archive ? esc(run.contest.platform + ' · ' + run.contest.name + ' · ' + run.contest.date) : 'Current run'}</div>
      <h1>${title}</h1><p>${description}</p></div>
      <div class="run-label ${run.runDone ? 'done' : ''}">${icon(run.runDone ? 'confirmed' : 'activity', 17)}${run.archive ? fmt(run.meta.lanes) + ' lanes × ' + fmt(run.meta.rounds) + ' rounds' : run.runDone ? 'Run complete' : run.resultsMode ? 'Recorded results' : 'In progress'}</div>
    </div>${bodies[state.view]()}</div>`
  }
  function render() {
    if (root.hidden) return
    dispose?.()
    stopLive()
    const action = '<button class="btn blue compact" data-action="recover">Show recorded reports</button>'
    if (state.preview === 'error' || (!run.order.length && run.offline)) {
      main.innerHTML =
        '<h1 class="sr">Triage board</h1>' +
        blank(
          'Could not load reports',
          'The data source is unavailable. Try again to reload the inbox.',
          '<button data-action="recover" class="btn blue compact">Retry</button>',
          'error',
        )
    } else if (state.preview === 'empty' || (!run.order.length && (run.history || run.runDone))) {
      main.innerHTML =
        '<h1 class="sr">Triage board</h1>' +
        blank('No reports yet', 'Reports will appear when they enter the inbox.', run.archive ? action : '')
    } else if (state.preview === 'loading' || !run.order.length) {
      main.innerHTML =
        '<div class="loading" role="status"><h1>Loading reports…</h1><div class="skeleton"></div><div class="skeleton"></div><div class="skeleton"></div>' +
        (run.archive ? action : '') +
        '</div>'
    } else if (state.view === 'review') {
      review(main, state.id, state.pane)
    } else {
      main.innerHTML = state.view === 'dashboard' ? inbox() : panel()
      if (run.archive && state.view === 'dashboard') loadSelected()
      if (state.view === 'performance') dispose = mountReplay(run)
    }
    const list = $('.report-list')
    if (list) list.scrollTop = listScroll
    const selectedRow = $('.report-row[aria-current=true]', main)
    if (
      selectedRow &&
      list.offsetHeight &&
      (selectedRow.offsetTop < list.scrollTop ||
        selectedRow.offsetTop + selectedRow.offsetHeight > list.scrollTop + list.offsetHeight)
    ) {
      list.scrollTop = selectedRow.offsetTop - 50
    }
    updateClock()
  }

  let liveAbort = null,
    liveButton = null
  function stopLive() {
    if (!liveAbort) return
    liveAbort.abort()
    liveAbort = null
    if (liveButton) liveButton.textContent = 'Run claim extraction'
    liveButton = null
  }
  // One real Fireworks Nexus call on the selected report, streamed into the overview.
  async function startLive(r, button) {
    try {
      await run.load(r)
    } catch {
      failLive(button.closest('.live-call'), 'The report text could not be loaded.')
      return
    }
    if (selected() !== r || state.pane !== 'overview') return
    const box = $('.live-sheet .live-call', main)
    if (!box) return
    stopLive()
    const ctrl = new AbortController()
    liveAbort = ctrl
    liveButton = $('[data-action="live-call"]', box)
    liveButton.textContent = 'Stop call'
    try {
      const final = await streamClaim({
        report: r.rid,
        text: r.detail.submission,
        signal: ctrl.signal,
        onUpdate: (snap) => liveAbort === ctrl && updateLive(box, snap),
      })
      if (liveAbort !== ctrl) return
      announce('Live call finished. ' + claimSummary(final))
    } catch (error) {
      if (ctrl.signal.aborted) return
      failLive(box, error.message || String(error))
      announce('Live call failed. ' + (error.message || ''))
    } finally {
      if (liveAbort === ctrl) {
        liveAbort = null
        liveButton.textContent = 'Run claim extraction'
        liveButton = null
      }
    }
  }

  // Archive mode: the selected report's lanes, submission and timeline come from its own file.
  function loadSelected() {
    const r = selected()
    if (!r || r.detail || r.loading || r.loadError) return
    r.loading = true
    run
      .load(r)
      .catch(() => {})
      .finally(() => {
        r.loading = false
        if (selected() === r && state.view === 'dashboard' && $('.pane', main)) {
          stopLive()
          $('.pane', main).innerHTML = reportPane(r, run, state)
          const count = $('.tabs [href$="/lanes"] span', main)
          if (count) count.textContent = fmt(r.lanes.size)
        }
      })
  }
  function updateList() {
    stopLive()
    const records = recordsFor(run, state)
    const board = state.view === 'dashboard'
    $('#count').textContent = records.length + (board ? '' : ' reports')
    if (board) {
      if (!records.includes(selected())) {
        state.current = records[0]?.rid
        state.code = 'vulnerable'
        state.pane = 'overview'
        state.lane = null
        if (state.current != null && !run.archive) setActive(state.current)
        if (state.id) {
          state.id = records.length ? reportPath(state.current) : ''
          history.replaceState(null, '', '#dashboard' + (state.id ? '/' + state.id : ''))
        }
      }
      $('.reader').classList.toggle('show-report', !!state.id)
      $('.report-list').innerHTML = rows(records)
      $('.detail').innerHTML = records.length ? detail(records) : ''
      if (run.archive) loadSelected()
    } else $('#score-list').innerHTML = scoreboard(records, state)
    announce(records.length + ' matching reports')
  }

  function open(view, id, pane) {
    listScroll = $('.report-list')?.scrollTop ?? listScroll
    const changedView = state.view !== view
    const fromList = document.activeElement.closest('[data-report]') && view === 'dashboard'
    const fromTab = document.activeElement.closest('.tabs')
    const backToList =
      view === 'dashboard' && state.id && !id && !changedView && matchMedia('(max-width:720px)').matches
    if (changedView) {
      state.query = state.filter = ''
      listScroll = 0
    }
    if (view === 'dashboard' && id !== state.id) {
      state.lane = null
      state.code = 'vulnerable'
    }
    state.view = view
    state.id = id
    state.pane = pane || 'overview'
    if (id && view !== 'review') {
      state.current = run.order.find((key) => reportPath(key) === id)
      if (state.current != null && !recordsFor(run, state).includes(selected())) state.query = state.filter = ''
    } else if (!selected() || !run.archive) state.current = run.active ?? recordsFor(run, state)[0]?.rid
    if (!run.archive && view === 'dashboard') {
      run.pinned = !!id
      if (selected()) setActive(state.current)
    }
    document.title = views[view][1] + ' · Exhibit A'
    root.querySelectorAll('[data-view]').forEach((link) => {
      if (link.dataset.view === view) link.setAttribute('aria-current', 'page')
      else link.removeAttribute('aria-current')
    })
    render()
    if (fromTab) $('.tabs a[aria-current]')?.focus({ preventScroll: true })
    else if (fromList && $('.report-list')?.offsetHeight)
      $('.report-row[aria-current]', main)?.focus({ preventScroll: true })
    else main.focus({ preventScroll: true })
    if (changedView || view === 'dashboard' || view === 'review') window.scrollTo(0, 0)
    if (backToList) {
      const current = $('.report-row[aria-current]', main)
      current?.focus({ preventScroll: true })
      current?.scrollIntoView({ block: 'nearest' })
    }
    if (view === 'dashboard' && selected()) announce('Report ' + state.current + '. ' + plain(selected().title))
    if (!run.archive && !clock) clock = setInterval(updateClock, 500)
  }

  function updateClock() {
    if (run.archive) return
    const label = run.runDone
      ? 'Run complete'
      : run.speed
        ? 'Replay ×' + run.speed
        : run.resultsMode
          ? 'Recorded results'
          : run.runStart
            ? fmt(Date.now() / 1000 - run.runStart) + ' s elapsed'
            : 'Connecting…'
    $('.run-state').textContent = label
    const tps = throughput()
    rateHistory.push(tps)
    if (rateHistory.length > 90) rateHistory.shift()
    if ($('#live-rate')) {
      $('#live-rate').textContent = fmt(tps)
      const max = Math.max(1000, ...rateHistory)
      $('.spark polyline').setAttribute(
        'points',
        rateHistory
          .map((value, index) => [180 - (rateHistory.length - index) * 2, 31 - (30 * value) / max].join(','))
          .join(' '),
      )
      $('#tokens').textContent = fmt(run.totalTokens)
      $('#median').textContent = fmt(run.median)
      $('#forge').textContent = fmt(run.forgeRuns)
      $('#model').textContent = run.model || '–'
    }
  }
  function refresh(changes) {
    if (root.hidden) return
    $('#connection').innerHTML = run.offline
      ? '<div class="notice error" role="status">Connection lost. Reconnecting…</div>'
      : ''
    if (!run.pinned && state.view === 'dashboard') state.current = run.active ?? run.order[0]
    if (state.id && !selected()) {
      state.current = run.order.find((key) => reportPath(key) === state.id)
      if (selected()) setActive(state.current)
    }
    if (changes.every((name) => /^(llm_|lane_)/.test(name))) {
      if ($('.lane-list') && selected()) {
        const current = document.activeElement.dataset.lane
        $('.pane', main).innerHTML = reportPane(selected(), run, state)
        if (current) $('[data-lane="' + CSS.escape(current) + '"]', main)?.focus({ preventScroll: true })
      }
      return
    }
    // Preserve an in-progress replay or a manually requested result.
    if ($('#speed-report')) {
      for (const r of run.reports.values()) {
        if (
          r.verdict?.poc &&
          r.verdict.winning_lane &&
          ![...$('#speed-report').options].some((o) => o.value === reportPath(r.rid))
        ) {
          $('#speed-report').add(new Option('#' + r.rid + ' · ' + r.title, reportPath(r.rid)))
        }
      }
      if (run.runDone) $('.run-label').textContent = 'Run complete'
      return
    }
    if ($('.sandbox-result')?.textContent) {
      $('.report-list').innerHTML = rows(recordsFor(run, state))
      return
    }
    const active = document.activeElement
    const focus = active.id,
      range = active.selectionStart
    const key = ['href', 'data-code', 'data-action', 'data-lane', 'data-sort', 'data-grouping'].find((name) =>
      active.hasAttribute(name),
    )
    const scroller = $('.detail') || $('.table-scroll')
    const x = scroller?.scrollLeft,
      y = scroller?.scrollTop
    listScroll = $('.report-list')?.scrollTop ?? listScroll
    render()
    if (focus && document.getElementById(focus)) {
      const next = document.getElementById(focus)
      next.focus({ preventScroll: true })
      if (typeof range === 'number') next.setSelectionRange(range, range)
    } else if (key && !root.contains(active)) {
      $('[' + key + '="' + CSS.escape(active.getAttribute(key)) + '"]', main)?.focus({ preventScroll: true })
    }
    if (scroller) ($('.detail') || $('.table-scroll'))?.scrollTo(x, y)
  }

  root.onkeydown = (event) => {
    const item = event.target.closest('.report-row')
    if (!item || !['ArrowDown', 'ArrowUp'].includes(event.key)) return
    event.preventDefault()
    const next = event.key === 'ArrowDown' ? item.nextElementSibling : item.previousElementSibling
    next?.focus()
  }
  root.oninput = (event) => {
    if (event.target.id === 'search') {
      state.query = event.target.value
      updateList()
    }
  }
  root.onchange = (event) => {
    if (event.target.id === 'verdict-filter') {
      state.filter = event.target.value
      updateList()
    }
    if (event.target.id === 'mobile-sort') {
      state.sort = event.target.value
      state.reverse = false
      updateList()
      $('#mobile-sort').focus({ preventScroll: true })
    }
    if (event.target.id === 'speed-report') location.hash = 'performance/' + event.target.value
  }
  root.onclick = (event) => {
    const el = event.target.closest('button, a, tr[data-go]')
    if (!el) return
    const { action, code, grouping, sort, go, lane } = el.dataset
    const r = selected()
    if (el.matches('[data-view="dashboard"]') && state.view === 'dashboard' && !state.id) {
      state.query = state.filter = ''
      if ($('#search')) {
        $('#search').value = $('#verdict-filter').value = ''
        updateList()
      }
    }
    if (action === 'info') {
      const m = run.meta
      showDialog(
        'About this run',
        `<p>Every report, lane, test file and timing here is the recorded evaluation of the ${esc(run.contest.platform)} ${esc(run.contest.name)} contest (${esc(run.contest.date)}): ${fmt(run.order.length)} reports, ${fmt(m.lanes)} lanes × ${fmt(m.rounds)} rounds, ${fmt(run.forgeRuns)} sandboxed test runs. Judging comes from the contest’s final report.</p>
        <p>The browser builds review queues and exports locally. It uses saved test results. The evidence bundles, including a script that reproduces each verdict without a model call, are in the repository.</p>
        <div class="dialog-links"><a class="text-link" href="${esc(m.evidence)}" target="_blank" rel="noopener">Evidence bundles ${icon('external', 14)}</a>
        <a class="text-link" href="${esc(m.eval_md)}" target="_blank" rel="noopener">eval.md ${icon('external', 14)}</a>
        <a class="text-link" href="${esc(run.contest.code_repo)}/tree/${esc(run.contest.code_commit)}" target="_blank" rel="noopener">Contest code at ${esc(run.contest.code_commit.slice(0, 7))} ${icon('external', 14)}</a></div>`,
      )
    }
    if (action === 'recover') {
      if (!run.archive) return connect()
      state.preview = false
      const url = new URL(location.href)
      url.searchParams.delete('preview')
      history.replaceState(null, '', url)
      render()
    }
    if (action === 'clear') {
      $('#search').value = $('#verdict-filter').value = ''
      state.query = state.filter = ''
      updateList()
      $('#search').focus()
    }
    if (action === 'retry-eval') loadEvaluation()
    if (action === 'retry-lanes') {
      r.loadError = r.lanesLoaded = false
      if (run.archive) loadSelected()
      else setActive(r.rid)
      render()
    }
    if (go && !getSelection().toString()) location.hash = 'dashboard/' + go
    if (action === 'live-call') {
      if (liveAbort) stopLive()
      else startLive(r, el)
      return
    }
    if (action === 'download') downloadRecord(r)
    if (['poc', 'diff', 'verdict', 'fingerprint', 'reproduce'].includes(action)) openFile(r, action, run)
    if (action === 'lane-code') openFile(r, 'lane', run, el.dataset.laneCode)
    if (action === 'sandbox' && !run.archive) runSelectedVersion(r, state.code, el)
    if (el.hasAttribute('data-direction')) {
      state.reverse = !state.reverse
      updateList()
      $('[data-direction]').focus({ preventScroll: true })
    }
    if (sort) {
      state.reverse = state.sort === sort && !state.reverse
      state.sort = sort
      const offset = $('.table-scroll').scrollLeft
      updateList()
      $('.table-scroll').scrollLeft = offset
      $('[data-sort="' + sort + '"]').focus({ preventScroll: true })
    }
    if (code || lane) {
      stopLive()
      if (code) state.code = code
      else state.lane = state.lane === lane ? null : lane
      $('.pane', main).innerHTML = reportPane(r, run, state)
      const target = code ? '[data-code="' + code + '"]' : '[data-lane="' + CSS.escape(lane) + '"]'
      $(target, main).focus({ preventScroll: true })
      if (code) announce($('.recorded', main).textContent)
    }
    if (grouping && grouping !== state.grouping) {
      const before = new Map(
        [...main.querySelectorAll('[data-chip]')].map((c) => [c.dataset.chip, c.getBoundingClientRect()]),
      )
      state.grouping = grouping
      render()
      $('[data-grouping="' + grouping + '"]').focus({ preventScroll: true })
      flip(before)
    }
  }
  if (!run.archive) startStream(refresh)
  return {
    open,
    pause() {
      dispose?.()
      clearInterval(clock)
      clock = null
    },
  }
}
