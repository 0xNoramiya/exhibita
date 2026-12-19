import { icon } from './src/icons.js'
import { $, announce } from './src/shared.js'
import { loadArchive } from './src/data.js'
import { setupDemo } from './src/demo.js'

document.querySelectorAll('[data-icon]').forEach((el) => (el.outerHTML = icon(el.dataset.icon)))
let stopDemo = () => {}
// Landing figures are written into the page and re-checked against the loaded run.
function fillStats(run) {
  const e = run.evalData
  const rova = run.otherEvals.find((x) => x.id === 'runs-rova')
  const groups = new Set([...run.reports.values()].filter((r) => r.verdict.verdict !== 'UNCONFIRMED').map((r) => r.verdict.duplicate_of || r.rid))
  const values = {
    reports: e.n_reports,
    decisions: groups.size + e.verdict_counts.UNCONFIRMED,
    verified: e.recall_valid_exploit_verified.hits + ' / ' + e.recall_valid_exploit_verified.of,
    median: Math.round(e.speed.median_wall_s_per_report) + ' s',
    flagged: e.false_confirmation.ids.length + ' / ' + e.false_confirmation.of,
    rova: rova && rova.verified.hits + ' of ' + rova.verified.of,
  }
  document.querySelectorAll('[data-stat]').forEach((el) => {
    if (values[el.dataset.stat] != null) el.textContent = values[el.dataset.stat]
  })
}
const live = new URLSearchParams(location.search).get('source') === 'live'
const archive = loadArchive()
archive.then(
  (run) => {
    stopDemo = setupDemo(run)
    fillStats(run)
  },
  () => {
    $('#demo-body').innerHTML =
      '<div class="blank" role="status"><h2>Recorded run unavailable</h2><p>The report data could not be loaded. Reload the page to try again.</p></div>'
    $('#play-demo').disabled = true
  },
)
const title = document.title
const menu = $('#menu')
const points = document.querySelectorAll('.point')

function setMenu(open) {
  menu.setAttribute('aria-expanded', open)
  menu.innerHTML = icon(open ? 'close' : 'menu')
  $('#site-nav').classList.toggle('open', open)
}
function setPoint(active) {
  points.forEach((point) => {
    point.setAttribute('aria-expanded', point === active)
    document.getElementById(point.getAttribute('aria-controls')).hidden = point !== active
  })
}
menu.onclick = (e) => {
  const open = menu.getAttribute('aria-expanded') !== 'true'
  setMenu(open)
  if (open && e.detail === 0) $('#site-nav a').focus()
}
document.addEventListener('focusin', (e) => {
  if (!e.target.closest('.mast') && menu.getAttribute('aria-expanded') === 'true') setMenu(false)
  if (!e.target.closest('.print')) setPoint(null)
})
document.addEventListener('click', (e) => {
  if (!e.composedPath().includes(menu) && menu.getAttribute('aria-expanded') === 'true') setMenu(false)
  const point = e.target.closest('.point') ?? points[e.target.closest('[data-point]')?.dataset.point]
  if (!e.target.closest('.note')) setPoint(point?.getAttribute('aria-expanded') === 'true' ? null : point)
})
document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return
  if ($('#site-nav').classList.contains('open')) {
    setMenu(false)
    menu.focus()
  }
  setPoint(null)
})
const skip = $('.skip')
skip.onclick = (event) => {
  event.preventDefault()
  $(skip.hash)?.focus()
}

let board
let routeVersion = 0
async function route() {
  const version = ++routeVersion
  const [view, id, pane] = location.hash.slice(1).split('/')
  // The review queue only uses the static contest archive, even from an integrated host.
  if (view === 'review' && live) {
    const url = new URL(location.href)
    url.searchParams.delete('source')
    location.replace(url)
    return
  }
  const app = ['dashboard', 'review', 'scoreboard', 'clusters', 'performance', 'evaluation'].includes(view)
  const changed = $('#site').hidden !== app
  if ($('#dialog').open) $('#dialog').close()
  $('#site').hidden = app
  $('#workspace').hidden = !app
  skip.href = app ? '#board-main' : '#main'
  if (app) {
    stopDemo()
    if (changed) window.scrollTo(0, 0)
    let workspace, run
    try {
      ;[{ workspace }, run] = await Promise.all([import('./src/workspace.js'), live ? null : archive])
    } catch {
      if (version !== routeVersion) return
      $('#workspace').innerHTML =
        '<main class="blank" id="board-main" tabindex="-1"><h1>Workspace unavailable</h1><p>The recorded run could not be loaded. Check your connection and reload the page.</p><button class="btn blue">Reload</button><a class="text-link" href="#home">Return home</a></main>'
      $('#workspace button').onclick = () => location.reload()
      return
    }
    if (version !== routeVersion) return
    board ??= workspace($('#workspace'), run, new URLSearchParams(location.search))
    board.open(view, id, pane)
    if (changed) announce('Dashboard opened')
  } else {
    board?.pause()
    document.title = title
    const target = document.getElementById(view)
    if (!target || view === 'home') window.scrollTo(0, 0)
    else if (changed) target.scrollIntoView()
    if (changed) $('#main').focus({ preventScroll: true })
  }
}
window.addEventListener('hashchange', route)
route()
