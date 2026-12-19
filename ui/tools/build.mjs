import { cp, mkdir, readFile, rm, writeFile } from 'node:fs/promises'
import { resolve } from 'node:path'

const dist = resolve('dist')
let html = await readFile('index.html', 'utf8')
// Production crawlers need a fully qualified image URL. No public host is
// assumed for a local preview.
if (process.env.EXHIBIT_PUBLIC_URL) {
  const base = new URL(process.env.EXHIBIT_PUBLIC_URL)
  if (!['https:', 'http:'].includes(base.protocol)) throw Error('Expected a web origin')
  html = html
    .replaceAll('content="/ui/art/social.jpg"', 'content="' + base.origin + '/ui/art/social.jpg"')
    .replace('</head>', '  <link rel="canonical" href="' + base.origin + '/">\n</head>')
}
await rm(dist, { recursive: true, force: true })
await mkdir(dist + '/ui', { recursive: true })
await writeFile(dist + '/index.html', html)
await writeFile(dist + '/ui/index.html', html)
for (const path of ['style.css', 'app.js', 'src', 'fonts', 'art', 'data']) {
  await cp(path, dist + '/ui/' + path, { recursive: true })
}
// Vercel serves api/ at the deployment root as serverless functions.
await cp('api', dist + '/api', { recursive: true })
console.log('Static site built in ui/dist')
