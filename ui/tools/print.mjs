// A synthetic ink impression. The ridges interpolate between hand-drawn
// bezier guides. A seeded displacement field breaks the edges like dry ink.
// This is an offline art tool. No canvas work is done on the landing page.
import { chromium } from 'playwright'
import { writeFile } from 'node:fs/promises'

function drawPrint() {
  let seed = 260
  function random() {
    seed = Math.imul(16807, seed) >>> 0
    return seed / 4294967296
  }
  const grain = Float32Array.from({ length: 1024 * 1024 }, () => random() - 0.5)
  const sample = (x, y) => grain[(x & 1023) | ((y & 1023) << 10)]
  const mix = (a, b, f) => a + (b - a) * f
  function noise(x, y) {
    const a = Math.floor(x),
      b = Math.floor(y)
    let u = x - a,
      v = y - b
    u *= u * (3 - 2 * u)
    v *= v * (3 - 2 * v)
    return mix(mix(sample(a, b), sample(a + 1, b), u), mix(sample(a, b + 1), sample(a + 1, b + 1), u), v)
  }

  const scale = 3
  const canvas = document.createElement('canvas')
  const size = (canvas.width = canvas.height = 560 * scale)
  const ctx = canvas.getContext('2d', { willReadFrequently: true })
  ctx.translate(size / 2, size / 2)
  ctx.scale(scale, scale)
  ctx.lineCap = 'round'
  function ridges(count, from, to) {
    for (let i = 0; i < count; i++) {
      const f = (i + random() * 0.19) / count
      const path = from.map((v, k) => mix(v, to[k], f) + 1.6 * (random() - 0.5))
      ctx.beginPath()
      ctx.moveTo(...path.slice(0, 2))
      for (let k = 2; k < path.length; k += 6) ctx.bezierCurveTo(...path.slice(k, k + 6))
      ctx.lineWidth = 2.82 + (random() - 0.5) * 0.99
      ctx.setLineDash(Array.from({ length: 6 }, (_, k) => (k % 2 ? random() ** 4 * 19 : 22 + random() ** 2 * 145)))
      ctx.stroke()
    }
  }
  const arch = [-259, 68, -214, -6, -195, -236, -14, -243, 190, -251, 192, 42, 241, 79]
  const turn = [-221, 146, -57, 85, -118, -120, 6, -122, 115, -124, 63, 50, 88, 95]

  ridges(24, arch, turn)
  const loop = [...turn.slice(0, 8), 118, -124, 89, 103, 33, 114, -45, 132, -123, 170, -201, 222]
  const core = [-183, 186, 69, 87, -27, -37, 12, -39, 55, -42, 4, 79, -48, 110, -86, 128, -143, 172, -207, 197]
  ridges(15, loop, core)
  ridges(
    3,
    [-121, 173, 50, 69, -15, -33, 12, -32, 35, -33, 16, 68, -132, 173],
    [-50, 115, 32, 28, 2, -13, 12, -13, 21, -13, 20, 64, -46, 112],
  )
  const tine = [88, 95, 97, 109, 184, 100, 240, 93]
  ridges(3, tine, [117, 91, 146, 88, 175, 82, 240, 78])
  ridges(5, [51, 107, 74, 96, 82, 71, 80, 37], [72, 104, 88, 107, 88, 107, 82, 87])
  const base = [-205, 244, -102, 154, 30, 119, 85, 107, 122, 99, 188, 116, 248, 91]
  const lower = [-233, 314, -64, 226, 58, 240, 118, 202, 170, 170, 183, 127, 248, 107]
  ridges(19, base, lower)
  ridges(20, lower, [-197, 370, -41, 300, 104, 336, 161, 267, 194, 226, 257, 142, 268, 113])

  const field = ctx.getImageData(0, 0, size, size).data
  const out = ctx.createImageData(size, size)
  out.data.fill(255)
  const clamp = (x) => Math.max(0, Math.min(1, x))
  const angle = 0.385,
    cos = Math.cos(angle),
    sin = Math.sin(angle)
  function warp(x, y) {
    return (
      noise(x / 69, y / 61) * 16 +
      noise(x / 20, y / 24) * 3.5 +
      noise(x / 7, y / 7) * 1.5 +
      noise(x / 2, y / 2) * 1.3 +
      noise(x * 1.7, y * 1.7) * 1.1
    )
  }
  for (let k = 0; k < size * size; k++) {
    const u = ((k % size) - size / 2) / scale,
      v = (Math.floor(k / size) - size / 2) / scale
    const x = u * cos + v * sin,
      y = -u * sin + v * cos
    const R = Math.hypot((x - 3) / (188 + y / 20), y / 246)
    if (R > 1.12) continue
    const xx = x + warp(x, y) + random() * 0.6
    const yy = y + warp(y, x + 700) + random() * 0.6
    if (Math.abs(yy) >= 280) continue
    const p = (Math.floor(yy * scale + size / 2) * size + Math.floor(xx * scale + size / 2)) * 4
    const dry =
      noise(u / 13, v / 17) * 0.28 +
      noise(u / 4, v / 3) * 0.32 +
      noise(u / 1.25, v / 1.25) * 0.37 +
      noise(u / 0.57, v / 0.57) * 0.38
    const pressure = clamp((0.98 - R) * 5.5 + noise(x / 50, y / 45) * 0.98 + dry)
    const fleck = random()
    const ink = clamp(
      (field[p + 3] / 255) * (1.18 + dry + noise(x / 40, y / 40) * 0.36) +
        (fleck - 0.66) * 0.32 -
        (random() < 0.08 ? random() : 0),
    )
    const alpha = clamp(pressure * ink * 1.2 + (random() < 0.009 ? random() * 0.58 : 0))
    out.data[k * 4] = 255 - alpha * 250
    out.data[k * 4 + 1] = 255 - alpha * 202
    out.data[k * 4 + 2] = 255 - alpha * 16
    out.data[k * 4 + 3] = 255
  }
  ctx.putImageData(out, 0, 0)
  const final = document.createElement('canvas')
  final.width = final.height = 1320
  const small = final.getContext('2d')
  small.imageSmoothingQuality = 'high'
  small.drawImage(canvas, 0, 0, final.width, final.height)
  return final.toDataURL('image/webp', 0.82)
}

const browser = await chromium.launch()
try {
  const page = await browser.newPage()
  const data = await page.evaluate(drawPrint)
  await writeFile('art/trace.webp', Buffer.from(data.split(',')[1], 'base64'))
} finally {
  await browser.close()
}
