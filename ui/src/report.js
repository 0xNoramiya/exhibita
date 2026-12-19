import { icon } from './icons.js'
import {
  $,
  badge,
  closest,
  comparison,
  esc,
  fmt,
  highlight,
  inline,
  markdown,
  reportPath,
  result,
  severity,
  showDialog,
  verified,
} from './shared.js'
import { liveBlock, recordedExtract } from './live.js'

const paneNames = {
  overview: 'Overview',
  submission: 'Submission',
  lanes: 'Lanes',
  evidence: 'Evidence',
  activity: 'Activity',
}
export const laneStates = {
  generating: 'Writing test',
  compiling: 'Compiling',
  running: 'Executing',
  compile_error: 'Compile error',
  reverted: 'Reverted',
  assert_failed: 'Assertion failed',
  passing: 'No impact',
  impact_measured: 'Impact measured',
  fix_check: 'Fix check',
  confirmed: 'Confirmed',
  rejected: 'Rejected',
  timeout: 'Timed out',
  error: 'Error',
  queued: 'Queued',
}
const truthNames = { canonical: 'Valid, lead report', duplicate: 'Valid, duplicate', invalid: 'Invalid' }

export function blank(title, description, action = '', symbol = 'inbox') {
  return `<div class="blank">${icon(symbol, 28)}<h2>${esc(title)}</h2><p>${esc(description)}</p>${action}</div>`
}
export function reportLink(id, label) {
  return `<a class="report-link" href="#dashboard/${reportPath(id)}">${label ? esc(label) : '#' + esc(id)}</a>`
}
export function fieldList(fields) {
  return `<dl class="facts">${fields
    .filter((f) => f && f[1])
    .map(([k, val]) => `<div><dt>${k}</dt><dd>${val}</dd></div>`)
    .join('')}</dl>`
}
const codeList = (names) => (names?.length ? names.map((n) => '<code>' + esc(n) + '</code>').join(' ') : '')
const outLink = (href, label) =>
  `<a class="text-link" href="${esc(href)}" target="_blank" rel="noopener">${label} ${icon('external', 14)}</a>`
const loadingPane = (label) => `<p role="status" class="skeleton">${esc(label)}</p>`
const failedPane = () =>
  blank(
    'Details unavailable',
    'The recorded files for this report could not be loaded.',
    '<button class="btn plain compact" data-action="retry-lanes">Retry</button>',
    'error',
  )

function fixLocation(v) {
  const all = v.fix_locations || []
  const onPath = v.fingerprint?.fix_locations || all
  const off = all.length - onPath.length
  return codeList(onPath) + (off > 0 ? ` <span class="muted">+${off} off the exploit path</span>` : '')
}
function facts(r, run) {
  const v = r.verdict,
    t = r.truth || {}
  const after = v?.base_tests?.after_fix
  const rule = v?.severity_rule && run.rules?.[v.severity_rule]
  const family = t.family && run.families?.[t.family]
  const fields = [
    ['Claimed', severity(r.claimed)],
    verified(r) && ['Measured', severity(v.measured_severity)],
    verified(r) && [
      'Severity rule',
      `<span${rule ? ` title="${esc(rule.when)}"` : ''}>${esc(v.severity_rule)}</span>`,
    ],
    ['Submitter', esc(r.pseudonym)],
    [
      'Sherlock judging',
      [truthNames[t.status] || t.status, t.family, t.final_severity].filter(Boolean).map(esc).join(' · '),
    ],
    family && ['Judged issue', `<span title="${esc(family.title)}">${esc(t.family)} · found by ${fmt(family.found_by)}</span>`],
    run.archive && ['Judging issue', outLink(run.issue(r.rid), '#' + esc(r.rid))],
    ['Claim type', esc({ fund_loss: 'Fund loss', fund_lock: 'Funds locked', dos: 'Denial of service', access_control: 'Access control', other: 'Other' }[r.claim?.impact_type] || r.claim?.impact_type)],
    ['Targets', codeList(r.claim?.target_functions)],
    ['Submitted PoC', r.claim ? (r.claim.has_coded_poc ? 'Included' : 'None') : ''],
    verified(r) && ['Project tests', after ? `${fmt(after[0])} of ${fmt(after[1])} pass after fix` : ''],
    ['Lanes', fmt(v?.lanes ?? r.lanes.size)],
    ['Rounds', fmt(v?.rounds_run ?? r.round)],
    ['Model calls', fmt(v?.llm?.calls)],
  ]
  return `<section class="sheet"><h3>Report details</h3>${fieldList(fields)}</section>`
}
function claimCheck(v) {
  const m = v.claim_match
  if (!m || m.same_bug == null) return ''
  return `<section class="sheet claim-check"><div class="section-title"><h3>Claim check</h3>
      <span class="badge ${m.same_bug ? 'confirmed' : 'unconfirmed'}">${icon(m.same_bug ? 'confirmed' : 'error', 14)}${m.same_bug ? 'Same bug' : 'Vetoed'}</span></div>
    <p class="explain">${esc(m.reason)}</p>
    <p class="explain small">A model reads the report and the winning exploit. It can reject a verified exploit, never confirm one.</p></section>`
}
function fingerprintParts(fp) {
  if (!fp) return ''
  const named = (fp.storage || []).map((s) => s.split('.').pop()).filter((s) => !/^0x/.test(s))
  const slots = (fp.storage || []).length - named.length
  return fieldList([
    ['Calls', codeList(fp.calls)],
    ['Storage written', codeList(named) + (slots ? ` <span class="muted">+${slots} mapping slots</span>` : '')],
  ])
}
function liveCard(r, run) {
  if (!run.archive || !r.verdict) return ''
  return `<section class="sheet live-sheet">${liveBlock(
    recordedExtract(r),
    '<button class="btn compact plain" data-action="live-call">Run claim extraction</button>',
  )}</section>`
}
function summary(r, run, code) {
  const v = r.verdict
  if (!v)
    return r.status === 'error'
      ? blank('Report interrupted', r.log.at(-1), '', 'error')
      : blank('Awaiting verdict', 'Results will appear here as the report progresses.', '', 'time')
  if (!verified(r))
    return (
      closest(v) +
      `<p class="explain">${
        v.rejected
          ? fmt(v.rejected) + ' passing exploit' + (v.rejected > 1 ? 's were' : ' was') + ' rejected along the way. '
          : ''
      }The search ended without a verified exploit, which does not make the code safe. A reviewer can pick up from the closest attempt in the Lanes tab.</p>`
    )
  const dup = v.duplicate_of
  const peers = run.order.filter(
    (id) => id !== r.rid && run.reports.get(id).verdict?.duplicate_of === (dup || r.rid),
  )
  const match = dup
    ? `<p>Same trace as ${reportLink(dup)}${v.duplicate_similarity ? ' · similarity ' + fmt(v.duplicate_similarity, 2) : ''}</p>`
    : `<p>${peers.length ? fmt(peers.length) + ' other report' + (peers.length > 1 ? 's share' : ' shares') + ' this fingerprint' : 'No other report shares this fingerprint.'}</p>`
  return `${comparison(v, code, !run.archive)}
    ${claimCheck(v)}
    <section class="sheet trace-card">
      <div class="section-title"><h3>Trace fingerprint</h3><a class="text-link" href="#clusters">View clusters ${icon('arrow', 15)}</a></div>
      <div class="trace-body"><img width="94" height="94" src="/ui/art/trace.webp" alt="">
      <div>${match}${peers.length ? '<div class="id-list">' + peers.map((id) => reportLink(id)).join('') + '</div>' : ''}
      ${v.fix_locations?.length ? '<p class="location">Fix on the exploit path · ' + fixLocation(v) + '</p>' : ''}</div></div>
      ${fingerprintParts(v.fingerprint)}
    </section>`
}

function tries(l) {
  return l.attempts?.length
    ? `<span class="tries" aria-label="${l.attempts.map((a) => 'Round ' + a.round + ' ' + (laneStates[a.state] || a.state)).join(', ')}">${l.attempts
        .map((a) => `<i class="try-${esc(a.state)}" title="Round ${esc(a.round)} · ${esc(laneStates[a.state] || a.state)}"></i>`)
        .join('')}</span>`
    : ''
}
function laneDetail(l, r) {
  const h = l.hypothesis
  if (!h) return `<div class="why">Round ${esc(l.round)} · ${esc(l.why || l.title || 'No details recorded.')}</div>`
  const winner = r.verdict?.winning_lane === l.id && verified(r)
  return `<div class="lane-more">
    <p class="explain">${h.entry ? 'Entry <code>' + esc(h.entry) + '</code>' : ''}${h.actor ? ' · ' + esc(h.actor) : ''}${l.parent ? ' · branched from ' + esc(l.parent) : ''}</p>
    ${h.plan ? `<p class="lane-plan">${esc(h.plan)}</p>` : ''}
    ${l.mutation ? `<p class="explain">Mutation · ${esc(l.mutation)}</p>` : ''}
    <ol class="attempts">${l.attempts
      .map(
        (a) => `<li><span class="try-${esc(a.state)}">R${esc(a.round)}</span><div><strong>${esc(laneStates[a.state] || a.state)}</strong>${a.score != null ? ' · score ' + fmt(a.score) : ''}
        ${a.stalled_at || a.reason ? `<p>${esc(a.stalled_at || a.reason)}</p>` : ''}
        ${a.compile_error ? `<pre>${esc(a.compile_error.split('\n').slice(0, 4).join('\n'))}</pre>` : ''}</div></li>`,
      )
      .join('')}</ol>
    <p class="lane-stats">${fmt(l.tokens)} tokens · ${fmt(l.llm_s, 1)} s generating${winner ? ' · <span class="done">wrote the verified exploit</span>' : ''}</p>
    ${l.code ? `<button class="btn compact plain" data-action="lane-code" data-lane-code="${esc(l.id)}">${icon('code', 15)}Round ${esc(l.round)} test file</button>` : ''}
  </div>`
}
function laneList(r, expanded) {
  if (r.loading && !r.detail) return loadingPane('Loading recorded lanes…')
  if (r.loadError) return failedPane()
  if (!r.lanes.size) return blank('No lanes yet', 'Lane details appear once the search begins.', '', 'branch')
  const seeded = [...r.lanes.values()].filter((l) => !l.parent).length
  const open = expanded && r.lanes.get(expanded)
  return `<section class="sheet lane-list"><div class="section-title"><h3>Parallel lanes</h3><span class="rid">${fmt(r.lanes.size)} lanes · ${fmt(r.round || 0)} round${r.round === 1 ? '' : 's'}</span></div>
    ${r.detail ? `<p class="explain">${fmt(seeded)} lanes started from the planner's hypotheses; ${fmt(r.lanes.size - seeded)} branched from a better lane when a weak one was retired. Each square is one round.</p>` : ''}
    <div class="lane-grid">${[...r.lanes.values()]
      .map(
        (l) => `<div class="lane ${l.dead ? 'retired' : ''} ${expanded === l.id ? 'open' : ''}">
      <button class="lane-toggle" data-lane="${esc(l.id)}" aria-expanded="${expanded === l.id}">
      <span><b>${esc(l.id)}</b>${l.adapt ? ' · PoC' : ''}${l.dead ? ' · Retired' : ''} ${icon(l.id === expanded ? 'close' : 'plus', 16)}</span>
      <span class="lane-state ${l.state === 'confirmed' ? 'winner' : ''}">${esc(laneStates[l.state] || l.state)}</span>
      <span>${l.score != null ? 'Score ' + fmt(l.score) : 'Round ' + fmt(l.round)}${l.tps ? ' · ' + fmt(l.tps) + ' tok/s' : ''}</span>
      ${tries(l)}</button>
    </div>`,
      )
      .join('')}</div>
    ${open ? `<div class="lane-panel"><div class="section-title"><h3><b>${esc(open.id)}</b> ${open.hypothesis?.title ? esc(open.hypothesis.title) : ''}</h3>
      <button class="icon-btn" data-lane="${esc(open.id)}" aria-label="Close lane details">${icon('close', 16)}</button></div>${laneDetail(open, r)}</div>` : ''}
    </section>`
}
function artifacts(r, run) {
  const v = r.verdict
  if (!v) return blank('Evidence pending', 'The evidence bundle will be available with the verdict.', '', 'folder')
  const items = [
    v.poc && ['poc', 'code', 'Proof of concept', 'poc.t.sol · the winning exploit'],
    v.fix_diff && ['diff', 'branch', 'Fix diff', 'fix.diff · the minimal fix it must fail against'],
    v.fingerprint && ['fingerprint', 'layers', 'Trace fingerprint', 'fingerprint.json · used to find duplicates'],
    ['verdict', 'report', 'Verdict record', 'verdict.json'],
    r.detail?.reproduce && ['reproduce', 'play', 'Reproduce locally', 'reproduce.sh · no model calls'],
  ]
  return `<section class="sheet"><h3>Evidence bundle</h3>
    ${items
      .filter(Boolean)
      .map(
        ([action, ico, title, name]) => `<button data-action="${action}" class="artifact">${icon(ico, 21)}
      <span>${title}<small>${name}</small></span>${icon('next', 16)}</button>`,
      )
      .join('')}
    ${
      run.archive
        ? outLink(run.meta.evidence + '/' + reportPath(r.rid), 'Browse runs/' + esc(r.rid) + ' on GitHub')
        : `<a class="text-link" href="/runs/${reportPath(r.rid)}/verdict.json" target="_blank" rel="noopener">Open original JSON ${icon('external', 15)}</a>`
    }
    ${v.poc ? `<a class="text-link" href="#performance/${reportPath(r.rid)}">Compare generation speed ${icon('arrow', 15)}</a>` : ''}
    </section>`
}
function activity(r) {
  if (r.loading && !r.detail) return loadingPane('Loading the recorded timeline…')
  if (r.loadError) return failedPane()
  if (!r.log.length) return blank('No activity recorded', 'Event details are available during a run.', '', 'activity')
  const timed = typeof r.log[0] === 'object'
  return `<section class="sheet"><div class="section-title"><h3>Activity log</h3>${timed ? '<span class="rid">seconds from start</span>' : ''}</div>
    <ol class="events ${timed ? 'timed' : ''}">${r.log
      .map((e) =>
        timed
          ? `<li class="ev-${esc(e.kind)}"><time>${fmt(e.t, 1)}</time>${esc(e.text)}</li>`
          : `<li>${esc(e)}</li>`,
      )
      .join('')}</ol>
    ${timed ? '<p class="explain">Rebuilt from the timed model calls and lane attempts in the evidence bundle.</p>' : ''}</section>`
}
function submission(r, run) {
  if (r.loading && !r.detail) return loadingPane('Loading the submitted report…')
  if (r.loadError) return failedPane()
  const text = r.detail?.submission
  if (!text) return blank('Submission unavailable', 'The original report text is not part of this record.', '', 'report')
  // The first heading repeats the title shown above.
  const body = text.replace(/^#\s+[^\n]*\n+/, '')
  return `<section class="sheet prose">
    <div class="section-title"><h3>Submitted report</h3>${run.archive ? outLink(run.issue(r.rid), 'Sherlock issue') : ''}</div>
    <p class="explain">Filed by ${esc(r.pseudonym)} as ${esc(r.claimed)} severity. Shown as submitted; the swarm only sees it as untrusted claim text.</p>
    <div class="md">${markdown(body)}</div></section>`
}
export function reportPane(r, run, state) {
  const pane = Object.hasOwn(paneNames, state.pane) ? state.pane : 'overview'
  if (r.status === 'running' && !r.verdict && pane === 'overview') return laneList(r, state.lane)
  const panes = {
    overview: () => summary(r, run, state.code) + liveCard(r, run),
    submission: () => submission(r, run),
    evidence: () => artifacts(r, run),
    lanes: () => laneList(r, state.lane),
    activity: () => activity(r),
  }
  return panes[pane]()
}
export function reportDetail(r, run, state) {
  const pane = Object.hasOwn(paneNames, state.pane) ? state.pane : 'overview'
  const v = r.verdict,
    path = '#dashboard/' + reportPath(r.rid)
  const metrics = [
    ['Duration', v ? fmt(v.wall_s, 1) + ' s' : ''],
    ['Lane attempts', fmt(v?.attempts)],
    ['Winning lane', v?.winning_lane && verified(r) ? esc(v.winning_lane) + ' · R' + fmt(v.winning_round) : ''],
    ['Tokens', fmt(v?.tokens)],
  ]
  return `<div class="report-heading">
      <div class="case-meta"><span class="rid">#${esc(r.rid)}</span>${badge(r)}</div>
      <h2 class="case-title">${r.title ? inline(r.title) : 'Untitled report'}</h2>
      ${r.claim?.claimed_impact ? `<p class="case-claim">${inline(r.claim.claimed_impact)}</p>` : ''}
    </div>
    <nav class="tabs" aria-label="Report details">${Object.entries(paneNames)
      .filter(([key]) => key !== 'submission' || run.archive)
      .map(
        ([key, label]) =>
          `<a href="${path}/${key}" ${pane === key ? 'aria-current="page"' : ''}>${label}${key === 'lanes' ? '<span>' + fmt(r.lanes.size) + '</span>' : ''}</a>`,
      )
      .join('')}</nav>
    <div class="report-grid">
      <div class="report-content">
        <div class="pane">${reportPane(r, run, state)}</div>
        ${v ? `<section class="sheet execution" aria-label="Execution summary">${fieldList(metrics)}</section>` : ''}
      </div>
      <aside>${facts(r, run)}</aside>
    </div>`
}

const record = (v) => Object.fromEntries(Object.entries(v).filter(([k]) => !['poc', 'fix_diff'].includes(k)))
export function openFile(r, action, run, laneId) {
  const v = r.verdict
  const lane = laneId && r.lanes.get(laneId)
  const files = {
    poc: ['Proof of concept', v.poc, 'poc.t.sol', 'sol', `Written by ${v.winning_lane} in round ${v.winning_round}. It passes on the original code and fails once the fix below is applied.`],
    diff: ['Fix diff', v.fix_diff, 'fix.diff', 'diff', v.fix_root_cause],
    verdict: ['Verdict record', JSON.stringify(record(v), null, 2), 'verdict.json', 'json', run.archive ? 'Trimmed to the fields the board shows. The full record is on GitHub.' : ''],
    fingerprint: ['Trace fingerprint', JSON.stringify(v.fingerprint, null, 2), 'fingerprint.json', 'json', 'Reports cluster when the weighted overlap of fix location, calls and storage writes is at least 0.5.'],
    reproduce: ['Reproduce locally', r.detail?.reproduce, 'reproduce.sh', 'sh', 'Re-runs the recorded exploit on the original and fixed code. No model is called.'],
    lane: lane && [`${lane.id} · round ${lane.round} test`, lane.code, lane.code_path?.split('/').slice(2).join('/'), 'sol', lane.hypothesis?.title],
  }
  const [name, file, path, kind, note] = files[action]
  const lines =
    kind === 'diff'
      ? file
          .split('\n')
          .map((line) => {
            const type = /^(---|\+\+\+)/.test(line) ? 'hunk' : /^[−-]/.test(line) ? 'del' : line.startsWith('+') ? 'add' : line.startsWith('@@') ? 'hunk' : ''
            return `<span class="${type}">${esc(line)}</span>`
          })
          .join('\n')
      : kind === 'sol'
        ? highlight(file)
        : esc(file)
  const href = run.archive && path && run.file(r.rid, path)
  showDialog(
    name + ' · #' + r.rid,
    `${note ? '<p>' + esc(note) + '</p>' : ''}
    <pre tabindex="0" class="file">${lines}</pre>
    <div class="dialog-actions"><button data-copy class="btn compact plain">${icon('duplicate', 15)}Copy text</button>
    ${href ? outLink(href, 'View ' + esc(path) + ' on GitHub') : ''}</div>`,
    kind !== 'json',
  )
  const btn = $('[data-copy]')
  btn.onclick = async () => {
    try {
      await navigator.clipboard.writeText(file)
      btn.textContent = 'Copied'
      setTimeout(() => {
        btn.textContent = 'Copy text'
      }, 1600)
    } catch {
      btn.textContent = 'Select the text to copy it manually'
    }
  }
}
export function downloadRecord(r) {
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob([JSON.stringify(r.verdict, null, 2)], { type: 'application/json' }))
  a.download = 'verdict-' + r.rid + '.json'
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 1000)
}

// Only the explicitly connected board renders this control. Changing the
// comparison tab alone never submits a request.
export async function runSelectedVersion(r, code, button) {
  const out = button.nextElementSibling
  button.disabled = true
  const started = performance.now()
  const tick = () => {
    out.textContent = 'Running on ' + code + ' code · ' + fmt((performance.now() - started) / 1000, 1) + ' s'
  }
  tick()
  const timer = setInterval(tick, 500)
  try {
    const res = await fetch('/api/run/' + reportPath(r.rid) + '/' + code, { method: 'POST' })
    const data = await res.json()
    if (!res.ok) throw Error(data.error || res.statusText)
    out.innerHTML = result(r.verdict, code, data)
  } catch (error) {
    out.innerHTML = `<p class="notice error">${icon('error')}Could not retrieve the result. ${esc(error.message)}</p>`
  } finally {
    clearInterval(timer)
    button.disabled = false
  }
}
