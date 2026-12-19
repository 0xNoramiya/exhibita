// Read-only projections of the existing Crestal archive. No verdicts are inferred here.
import { status, verified } from './shared.js'

export const six = ['260', '277', '406', '442', '526', '580']
export const selection = (ids) => ids.map((id) => '#' + id).join(', ')
export const count = (n, noun) => `${n} ${noun}${n === 1 ? '' : 's'}`

export function parseIds(raw, reports) {
  const ids = new Set()
  const unknown = new Set()
  let repeated = 0
  const list = raw.trim().replace(/^(?:report[ _-]?)?id\s*[\r\n]/i, '')
  for (const chunk of list.split(/[\s,;]+/)) {
    if (!chunk) continue
    const id = chunk.replace(/^#/, '')
    if (!reports.has(id)) unknown.add(chunk)
    else if (ids.has(id)) repeated++
    else ids.add(id)
  }
  return { ids: [...ids], unknown: [...unknown], repeated }
}

function partition(records, keyFor) {
  const groups = new Map()
  for (const report of records) {
    // Unconfirmed reports remain individual decisions under either display.
    const manual = !verified(report)
    const key = manual ? 'manual-' + report.rid : keyFor(report)
    if (!groups.has(key)) groups.set(key, { key, manual, ids: [] })
    groups.get(key).ids.push(report.rid)
  }
  return [...groups.values()]
}

export function batchFor(run, ids) {
  const records = ids.map((id) => run.reports.get(id))
  const byText = new Map()
  for (const [group, members] of Object.entries(run.evalData.clustering.text_clusters_all)) {
    for (const id of members) byText.set(id, group)
  }
  const trace = partition(records, (r) => r.verdict.duplicate_of || r.rid)
  const text = partition(records, (r) => byText.get(r.rid) || r.rid)
  return { ids, trace, text }
}

export const needsCheck = (r) => verified(r) && r.truth.status === 'invalid'

// Export only review metadata and the user's own routing choices.
export function reviewCsv(run, batch, choices) {
  const rows = [
    ['report_id', 'archive_verdict', 'trace_group', 'sherlock_status', 'review_item', 'reviewer_action'],
  ]
  for (const [index, item] of batch.trace.entries()) {
    for (const id of item.ids) {
      const r = run.reports.get(id)
      rows.push([
        id,
        status(r),
        item.manual ? '' : item.key,
        r.truth.status,
        index + 1,
        choices.get(item.key),
      ])
    }
  }
  return (
    rows.map((row) => row.map((v) => '"' + String(v).replaceAll('"', '""') + '"').join(',')).join('\r\n') +
    '\r\n'
  )
}
