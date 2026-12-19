// Compose the share card with the same artwork, wordmark and type as the site.
import { chromium } from 'playwright'
import { preview } from './serve.mjs'
const { server, url } = await preview()
const browser = await chromium.launch()
try {
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 } })
  await page.goto(url)
  await page.evaluate(() => {
    const hero = document.querySelector('.hero')
    hero.querySelector('.hero-actions').replaceWith(document.querySelector('.brand'))
    document.body.replaceChildren(hero)
  })
  await page.addStyleTag({
    content: `
    .hero{width:100%;padding:0 35px 0 67px;height:630px}
    .hero h1{font-size:86px}
    .hero .intro{display:none}
    .hero .kicker{font-size:15px}
    .hero .brand{margin-top:42px;font-size:29px}
    .print{width:100%}
  `,
  })
  await page.evaluate(() => document.fonts.ready)
  await page.screenshot({ path: 'art/social.jpg', quality: 93 })
  await page.setViewportSize({ width: 180, height: 180 })
  await page.evaluate(() => {
    document.body.innerHTML = '<img src="/ui/art/mark.svg" alt="" style="width:140px;margin:24px auto">'
  })
  await page.screenshot({ path: 'art/touch.png' })
} finally {
  await browser.close()
  server.close()
}
