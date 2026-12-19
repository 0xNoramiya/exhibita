import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import nexus from '../api/nexus.mjs'

const types = {
  js: 'text/javascript',
  html: 'text/html',
  css: 'text/css',
  webp: 'image/webp',
  png: 'image/png',
  svg: 'image/svg+xml',
  woff2: 'font/woff2',
  jpg: 'image/jpeg',
  json: 'application/json',
}
// Dev only: the live-call key is read from the repository .env, server side.
async function loadKey() {
  if (process.env.FIREWORKS_API_KEY) return
  let text
  try {
    text = await readFile(fileURLToPath(new URL('../../.env', import.meta.url)), 'utf8')
  } catch {
    return
  }
  const line = text.split(/\r?\n/).find((l) => l.startsWith('FIREWORKS_API_KEY='))
  if (line) process.env.FIREWORKS_API_KEY = line.slice('FIREWORKS_API_KEY='.length).trim().replace(/^['"]|['"]$/g, '')
}
export function preview({ built = false, port = 0 } = {}) {
  const root = fileURLToPath(new URL(built ? '../dist/' : '../', import.meta.url))
  const server = createServer(async (req, res) => {
    const { pathname } = new URL(req.url, 'http://localhost')
    if (pathname === '/api/nexus') {
      if (req.method !== 'POST') return res.writeHead(405, { Allow: 'POST' }).end()
      let raw = ''
      for await (const chunk of req) {
        raw += chunk
        if (raw.length > 64_000) return res.writeHead(413).end()
      }
      try {
        req.body = raw ? JSON.parse(raw) : null
      } catch {
        req.body = null
      }
      await loadKey()
      return nexus(req, res)
    }
    const index = ['/', '/index.html', '/ui/', '/ui/index.html'].includes(pathname)
    const asset = /^\/ui\/(?:app\.js|style\.css|(?:art|fonts|src)\/[\w.-]+|data\/[\w-]+\/[\w.-]+\.json)$/
    if (!index && !asset.test(pathname)) return res.writeHead(404).end()
    const file = index ? 'index.html' : pathname.slice(built ? 1 : 4)
    try {
      const bytes = await readFile(join(root, file))
      res.writeHead(200, {
        'Content-Type': types[file.split('.').pop()] || 'text/plain',
        'Cache-Control': 'no-cache',
      })
      res.end(bytes)
    } catch {
      res.writeHead(404).end()
    }
  })
  return new Promise((resolve) => {
    server.listen(port, '127.0.0.1', () => resolve({ server, url: 'http://127.0.0.1:' + server.address().port }))
  })
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2)
  const port = Number((args.includes('--port') && args[args.indexOf('--port') + 1]) || process.env.PORT || 4173)
  const { url } = await preview({ built: args.includes('--dist'), port })
  console.log('Exhibit A • standalone frontend', url)
}
