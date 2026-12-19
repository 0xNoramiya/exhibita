// Read-only presentations of the report and evaluation data.
import { icon } from './icons.js'
import { badge, esc, fmt, inline, plain, reportPath, segments, severity, status, verified } from './shared.js'
import { blank, fieldList, reportLink } from './report.js'

const family = {
  'H-1': '#c33f44',
  'M-1': '#b5650b',
  'M-2': '#94770c',
  'M-3': '#2255d7',
  'M-4': '#803db4',
  'M-5': '#147875',
  'M-6': '#bd3575',
}
export function stats(values) {
  return `<dl class="stats">${values
    .map(([key, value]) => `<div><dt>${key}</dt><dd>${value}</dd></div>`)
    .join('')}</dl>`
}

function agreement(r) {
  const t = r.truth || {},
    v = r.verdict
  if (!v) return '–'
  const valid = t.status === 'canonical' || t.status === 'duplicate'
  if (!valid) return verified(r) ? '<span class="review">Review</span>' : 'Not confirmed'
  if (!verified(r)) return '<span class="miss">Missed</span>'
  return `<span class="done">Found</span> ${v.measured_severity ? (v.measured_severity === t.final_severity ? '· match' : '· severity differs') : ''}`
}
export function scoreboard(records, state) {
  if (!records.length) return noMatch()
  const columns = [
    ['rid', 'ID'],
    ['title', 'Report'],
    ['claimed', 'Claimed'],
    ['verdict', 'Verdict'],
    ['measured', 'Measured'],
    ['judge', 'Judging'],
    ['final', 'Final'],
    ['agreement', 'Agreement'],
    ['time', 'Time'],
  ]
  const values = (r) => ({
    rid: r.rid,
    title: plain(r.title),
    claimed: r.claimed,
    verdict: status(r),
    measured: r.verdict?.measured_severity,
    judge: r.truth?.status,
    final: r.truth?.final_severity,
    agreement: agreement(r).replace(/<[^>]+>/g, ''),
    time: r.verdict?.wall_s,
  })
  const { sort, reverse } = state
  if (sort)
    records.sort(
      (a, b) =>
        (reverse ? -1 : 1) *
        String(values(a)[sort] ?? '').localeCompare(String(values(b)[sort] ?? ''), 'en', { numeric: true }),
    )
  const compactSort = `<div class="compact-sort">
    <label>Sort by <select id="mobile-sort"><option value="">Inbox order</option>
      ${columns.map(([key, label]) => `<option value="${key}" ${sort === key ? 'selected' : ''}>${label}</option>`).join('')}
    </select>${icon('down', 14)}</label>
    <button class="icon-btn" data-direction aria-label="${reverse ? 'Sort ascending' : 'Sort descending'}" ${sort ? '' : 'disabled'}>${icon('sort', 16)}</button>
    <span>${records.length} reports</span></div>`
  return `${compactSort}<div class="table-scroll" tabindex="0" role="region" aria-label="Report comparison"><table>
    <caption class="sr">Verdicts compared with Sherlock judging</caption>
    <thead><tr>${columns
      .map(
        ([key, label]) =>
          `<th scope="col" ${sort === key ? 'aria-sort="' + (reverse ? 'descending' : 'ascending') + '"' : ''}>
      <button data-sort="${key}">${label}${sort === key ? (reverse ? ' ↓' : ' ↑') : icon('sort', 13)}</button></th>`,
      )
      .join('')}</tr></thead>
    <tbody>${records
      .map(
        (r) => `<tr data-go="${reportPath(r.rid)}">
      <td class="rid">#${esc(r.rid)}</td><th scope="row"><a href="#dashboard/${reportPath(r.rid)}">${inline(r.title)}</a>${r.pseudonym ? '<small>' + esc(r.pseudonym) + '</small>' : ''}</th>
      <td data-label="Claimed">${severity(r.claimed)}</td><td>${badge(r)} ${r.verdict?.duplicate_of ? reportLink(r.verdict.duplicate_of) : ''}</td>
      <td data-label="Measured">${verified(r) ? severity(r.verdict.measured_severity) : '–'}</td>
      <td data-label="Judging">${esc(r.truth?.status)} ${esc(r.truth?.family)}</td><td data-label="Final">${esc(r.truth?.final_severity || '–')}</td>
      <td data-label="Agreement">${agreement(r)}</td><td data-label="Duration">${r.verdict ? fmt(r.verdict.wall_s, 1) + ' s' : '–'}</td></tr>`,
      )
      .join('')}
    </tbody></table></div>`
}

export function noMatch() {
  return blank(
    'No matching reports',
    'Try a different title, report ID, or filter.',
    '<button class="btn plain compact" data-action="clear">Clear filters</button>',
    'search',
  )
}
function traceChip(r) {
  const f = r.truth?.family
  return `<a href="#dashboard/${reportPath(r.rid)}" data-chip="${esc(r.rid)}" class="trace-chip" style="--family:${family[f] || '#687387'}" title="${esc(plain(r.title))} · ${esc(f || 'judged invalid')}">#${esc(r.rid)}</a>`
}
function clusterSheet(name, groups, run, trace) {
  return `<section class="sheet cluster-sheet"><div class="section-title"><h2>${name}</h2><span class="rid">${groups.length} groups</span></div>
    ${groups
      .map(([id, members]) => {
        const r = run.reports.get(id)
        const families = members.map((m) => m.truth?.family).filter(Boolean)
        const top = families.sort(
          (a, b) => families.filter((x) => x === b).length - families.filter((x) => x === a).length,
        )[0]
        const issue = top && run.families?.[top]
        const label = trace ? (issue ? inline(issue.title) : inline(r?.title || '#' + id)) : 'Text group #' + esc(id)
        return `<div class="cluster-line">
        <div class="cluster-title"><span>${label}</span><small>${esc(top || 'judged invalid')} · ${members.length} report${members.length > 1 ? 's' : ''}</small></div>
        <div class="id-list">${members.map(traceChip).join('')}</div></div>`
      })
      .join('')}</section>`
}

export function clusters(run, state) {
  const trace = new Map()
  const decided = run.order.map((id) => run.reports.get(id)).filter((r) => r.verdict)
  if (!decided.length) return blank('No verdicts yet', 'Groups will appear after the first verdict.', '', 'layers')
  const unconfirmed = decided.filter((r) => !verified(r))
  for (const r of decided.filter(verified)) {
    const key = r.verdict.duplicate_of || r.rid
    if (!trace.has(key)) trace.set(key, [])
    trace.get(key).push(r)
  }
  const byCount = (a, b) => b[1].length - a[1].length
  const items = [...trace.entries()].sort(byCount)
  const text = run.evalData?.clustering?.text_clusters_all
  const baseline = Object.entries(text || {})
    .map(([key, ids]) => [key, ids.map((id) => run.reports.get(id)).filter((r) => r && verified(r))])
    .filter(([, group]) => group.length)
    .sort(byCount)
  const legend = [...new Set(decided.map((r) => r.truth?.family))].sort()
  const compare = state.grouping === 'compare'
  const grouped = state.grouping !== 'inbox'
  const switches = segments(
    [
      ['inbox', 'Inbox order'],
      ['trace', 'Grouped'],
      ['compare', 'Compare'],
    ],
    state.grouping,
    'data-grouping',
    'Report grouping',
  )
  return `${stats([
    ['Reports reviewed', decided.length],
    ['Trace groups', trace.size],
    ['Unconfirmed', unconfirmed.length],
    ['Decisions', trace.size + unconfirmed.length],
  ])}
    <div class="cluster-controls">${switches}
      <div class="family-legend">Sherlock issues ${legend.map((f) => `<span style="--family:${family[f] || '#687387'}">${esc(f || 'Invalid')}</span>`).join('')}</div>
    </div>
    ${
      grouped
        ? `<div class="clusters ${compare ? 'split' : ''}">
      ${clusterSheet('Execution traces', items, run, true)}
      ${
        compare
          ? text
            ? clusterSheet('Report text · TF-IDF', baseline, run, false)
            : blank('Comparison pending', 'Text clustering appears with the final evaluation.', '', 'report')
          : ''
      }
      ${
        unconfirmed.length
          ? `<section class="sheet unresolved"><h2>Unconfirmed</h2>
        <p class="explain">These reports still need individual review.</p>
        <div class="id-list">${unconfirmed.map(traceChip).join('')}</div></section>`
          : ''
      }</div>`
        : `<section class="sheet"><h2>Reports in inbox order</h2><div class="id-list inbox-order">${decided.map(traceChip).join('')}</div>
      <button class="btn blue" data-grouping="trace">${icon('layers')}Group by trace</button></section>`
    }`
}

export function evaluation(run) {
  const d = run.evalData
  if (run.evalError)
    return blank(
      'Unable to load results',
      'Check the connection and try again.',
      '<button class="btn plain compact" data-action="retry-eval">Retry</button>',
      'error',
    )
  if (!d) return blank('Evaluation pending', 'Results appear when the run finishes.', '', 'time')
  const recall = d.recall_valid_exploit_verified,
    agreement = d.severity_agreement
  const flags = d.false_confirmation,
    speed = d.speed
  const tr = d.clustering.trace,
    tx = d.clustering.text_tfidf.common_subset
  const pct = (x) => (x == null ? '–' : Math.round(x * 100) + '%')
  const bar = (name, value, type) => `<div class="metric-bar"><span>${name}</span>
    <span class="track" aria-hidden="true"><span class="${type}" style="width:${Number(value) * 100}%"></span></span><b>${fmt(value, 2)}</b></div>`
  return `${stats([
    ['Valid reports verified', recall.hits + ' / ' + recall.of],
    ['Severity agreement', pct(agreement.value)],
    ['Flagged for review', flags.ids.length + ' / ' + flags.of],
    ['Median duration', fmt(speed.median_wall_s_per_report, 1) + ' s'],
  ])}
    <div class="eval-grid">
      <section class="sheet"><h2>Verification</h2>${fieldList([
        ['Valid reports verified', pct(recall.value)],
        ['First verified reports in their groups', fmt(d.recall_valid_strict.hits)],
        ['Severity matches on verified valid reports', fmt(agreement.agree) + ' / ' + fmt(agreement.of)],
        d.verdict_counts && ['Reports to decisions', fmt(d.n_reports) + ' → ' + fmt(decisions(run))],
        ['Judged-invalid reports flagged', fmt(flags.ids.length) + ' / ' + fmt(flags.of)],
      ])}
      <p class="explain">A verified exploit on a judged-invalid report is a flag for a human, not a verdict that the judges were wrong. See the review below.</p></section>
      <section class="sheet"><h2>Duplicate clustering</h2>
        <p class="explain">Trace fingerprints and the text baseline use the same subset of reports. Higher values indicate closer agreement with judging.</p>
        ${[
          ['Pairwise precision', tr.pairwise.precision, tx.pairwise.precision],
          ['Pairwise recall', tr.pairwise.recall, tx.pairwise.recall],
          ['Adjusted Rand index', tr.ari, tx.ari],
        ]
          .map(([name, t, x]) => `<h3>${name}</h3>${bar('Trace', t, 'tr')}${bar('Text', x, 'tx')}`)
          .join('')}
      </section>
      <section class="sheet"><h2>Performance</h2>${fieldList([
        ['Median time to verdict', fmt(speed.median_wall_s_per_report, 1) + ' s'],
        ['Decode rate · p50', fmt(speed.tokens_per_s.p50) + ' tok/s'],
        ['Decode rate · p90', fmt(speed.tokens_per_s.p90) + ' tok/s'],
        ['Total tokens', fmt(speed.prompt_tokens + speed.completion_tokens)],
        speed.cost_usd_reported != null && ['Provider-reported cost', '$' + fmt(speed.cost_usd_reported, 2)],
        speed.median_wall_s_simulated_100tps && ['Same run at 100 tok/s', '≈ ' + fmt(speed.median_wall_s_simulated_100tps) + ' s per report'],
      ])}</section>
      ${d.per_family ? families(run, d.per_family) : ''}
      ${flagged(run, flags)}
    </div>
    ${run.otherEvals?.length ? otherEvals(run) : ''}`
}

// Verified trace groups plus reports with no exploit: what a judge has to decide.
function decisions(run) {
  const reports = [...run.reports.values()].filter((r) => r.verdict)
  const groups = new Set(reports.filter(verified).map((r) => r.verdict.duplicate_of || r.rid))
  return groups.size + reports.filter((r) => !verified(r)).length
}
function families(run, perFamily) {
  const rows = Object.entries(perFamily).sort(([a], [b]) => a.localeCompare(b))
  return `<section class="sheet families"><h2>Per judged issue</h2>
    <p class="explain">The contest’s valid issues and how many of their reports got a verified exploit.</p>
    <ul class="family-list">${rows
      .map(([name, f]) => {
        const info = run.families?.[name]
        return `<li><span class="fam" style="--family:${family[name] || '#687387'}">${esc(name)}</span>
        <div><strong>${info ? inline(info.title) : ''}</strong>
        <div class="id-list">${f.ids.map((x) => reportLink(x.id)).join('')}</div></div>
        <b class="${f.verified === f.reports ? 'done' : f.verified ? '' : 'miss'}">${fmt(f.verified)} / ${fmt(f.reports)}</b></li>`
      })
      .join('')}</ul></section>`
}
const reviewNames = {
  'valid-bug': 'Real bug, likely a judging miss',
  'judged-low': 'Real behaviour, judged Low/Info',
  'not-rewarded': 'Real behaviour, judged as design',
  'wrong-bug': 'Exploit proves a different bug',
  'oracle-gap': 'Oracle error',
}
function flagged(run, flags) {
  const reviewed = flags.reviewed || {}
  return `<section class="sheet"><h2>Flagged for review</h2>
    <p class="explain">Judged-invalid reports that still got a fix-fail verified exploit, each read by hand.</p>
    <ul class="flag-list">${flags.ids
      .map((id) => {
        const [kind, note] = reviewed[id] || []
        return `<li>${reportLink(id)}<div><strong>${esc(reviewNames[kind] || kind || 'Not reviewed')}</strong><p>${inline(note || '')}</p></div></li>`
      })
      .join('')}</ul></section>`
}
function otherEvals(run) {
  const pct = (x) => (x.of ? fmt(x.hits) + ' / ' + fmt(x.of) : '–')
  return `<section class="sheet other-evals"><div class="section-title"><h2>Every other run</h2>
    <a class="text-link" href="https://github.com/0xNoramiya/exhibita#results" target="_blank" rel="noopener">Methods ${icon('external', 14)}</a></div>
    <p class="explain">Each row is one recorded run with its own eval.md. Severity rules were tuned on Crestal; Rova was run once after they were fixed.</p>
    <div class="table-scroll" tabindex="0" role="region" aria-label="Other evaluation runs"><table>
    <thead><tr><th scope="col">Run</th><th scope="col">Configuration</th><th scope="col">Valid verified</th><th scope="col">Invalid flagged</th><th scope="col">Severity agrees</th><th scope="col">Tokens</th><th scope="col">Cost</th></tr></thead>
    <tbody>${run.otherEvals
      .map(
        (e) => `<tr><th scope="row"><a class="text-link" href="${esc(e.href)}" target="_blank" rel="noopener">${esc(e.label)}</a>${e.held_out ? ' <span class="badge held">Held out</span>' : ''}<small>${esc(e.about)}</small></th>
        <td data-label="Configuration">${fmt(e.reports)} reports · ${fmt(e.lanes)} × ${fmt(e.rounds)}</td>
        <td data-label="Valid verified">${e.valid ? pct(e.verified) : '<span class="muted">no valid reports</span>'}</td>
        <td data-label="Invalid flagged">${fmt(e.flagged.ids.length)} / ${fmt(e.flagged.of)}</td>
        <td data-label="Severity agrees">${e.severity.of ? fmt(e.severity.agree) + ' / ' + fmt(e.severity.of) : '–'}</td>
        <td data-label="Tokens">${fmt(e.tokens / 1e6, 1)}M</td>
        <td data-label="Cost">${e.cost_usd != null ? '$' + fmt(e.cost_usd, 2) : '–'}</td></tr>`,
      )
      .join('')}</tbody></table></div></section>`
}
