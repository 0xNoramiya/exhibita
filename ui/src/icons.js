// Stroke icons share one 24-unit drawing grid.
const paths = {
  arrow: 'M4 12h16m-6-6 6 6-6 6',
  external: 'M5 19 19 5M6 5h13v13',
  expand: 'M4 10V4h6m4 0h6v6m0 4v6h-6m-4 0H4v-6',
  down: 'm6 9 6 6 6-6',
  next: 'm9 5 7 7-7 7',
  prev: 'm15 5-7 7 7 7',
  check: 'm5 12 4.6 4.6L19 7',
  close: 'm6 6 12 12M6 18 18 6',
  plus: 'M5 12h14M12 5v14',
  menu: 'M3 7h18M3 17h18',
  replay: 'M3 5v5h5M3.4 10a9 9 0 1 1 1.2 7',
  play: 'M6 4.4Q6 3 7.2 3.7L20 11.3q1.2.7 0 1.4L7.2 20.3Q6 21 6 19.6Z',
  pause: 'M7 4v16m10-16v16',
  inbox: 'M3 13l3-9h12l3 9v6a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1Zm0 0h5l1.5 2.5h5L16 13h5',
  layers: 'm2 7 10-5 10 5-10 5zM2 12l10 5 10-5M2 17l10 5 10-5',
  search: 'M18 10.5a7.5 7.5 0 1 1-15 0 7.5 7.5 0 1 1 15 0ZM16 16l5 5',
  chart: 'M4 3v17h17M9 15v-5m5 5V5m5 10v-3',
  book: 'M4 18V5q0-2 2-2h13v14H6a2 2 0 0 0 0 4h13m-1-4v4M8 7h6',
  activity: 'M2 12h5l3-9 4 18 3-9h5',
  table: 'M4 4h16q1 0 1 1v14q0 1-1 1H4q-1 0-1-1V5q0-1 1-1M3 10h18M3 15h18M10 10v10',
  report: 'M5 3h9l5 5v13H5zm9 0v6h5M9 13h6m-6 4h4',
  filter: 'M3 7h4m4 0h10M3 17h10m4 0h4M11 7a2 2 0 1 0-4 0 2 2 0 0 0 4 0m6 10a2 2 0 1 0-4 0 2 2 0 0 0 4 0',
  time: 'M21.5 12a9.5 9.5 0 1 1-19 0 9.5 9.5 0 1 1 19 0ZM12 6v6l3.5 2',
  confirmed: 'M21.5 12a9.5 9.5 0 1 1-19 0 9.5 9.5 0 1 1 19 0ZM8 12l2.6 2.6L16 9.4',
  mismatch: 'M3 7h17l-4-4m4 14H3l4 4',
  duplicate: 'M9 9h11v11H9zM5 15H4V4h11v1',
  unconfirmed: 'M21.5 12a9.5 9.5 0 1 1-19 0 9.5 9.5 0 1 1 19 0ZM8 12h8',
  error: 'M21.5 12a9.5 9.5 0 1 1-19 0 9.5 9.5 0 1 1 19 0ZM12 7v6m0 3v.3',
  queued: 'M21.5 12a9.5 9.5 0 1 1-19 0 9.5 9.5 0 1 1 19 0Z',
  running: 'M21 12a9 9 0 0 1-18 0m0 0a9 9 0 0 1 9-9',
  download: 'M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5',
  code: 'm7 6-5 6 5 6m10-12 5 6-5 6M14 3l-4 18',
  branch: 'M6 4v16M6 15c0-8 12-2 12-10M15 5h3v3',
  scan: 'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6m3-3h12M12 8v8',
  sort: 'M8 4v16m-4-4 4 4 4-4m4 4V4m-4 4 4-4 4 4',
  folder: 'M3 5h6l2 2h10v12H3z',
  link: 'M8 12h8m-6 5H7A5 5 0 0 1 7 7h3m4 0h3a5 5 0 0 1 0 10h-3',
}

export function icon(name, size = 18) {
  const path = paths[name]
  if (!path) throw Error('Unknown icon ' + name)
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" aria-hidden="true" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"><path d="${path}"/></svg>`
}
