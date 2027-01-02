// Capture the actual React timeline, including the localised phone DOM.
// npm run render -- [en|tr] [wide|tall|both] [fps] [output directory]
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdir, mkdtemp, rename, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import path from 'node:path'
import { chromium } from '@playwright/test'
import { build, preview } from 'vite'
import { duration, cutAt } from '../src/story/model.ts'

const [lang = 'en', format = 'both', rawFps = '30', folder = '../build/ruella-intro'] =
  process.argv.slice(2)
const fps = Number(rawFps)
if (
  !['en', 'tr'].includes(lang) ||
  !['both', 'wide', 'tall'].includes(format) ||
  !Number.isInteger(fps) ||
  fps < 2 ||
  fps > 60
) {
  throw Error('Expected en|tr, wide|tall|both and an integer frame rate of 2–60.')
}
const output = path.resolve(folder)
await mkdir(output, { recursive: true })
const outDir = await mkdtemp(path.join(tmpdir(), 'ruella-review-'))
const config = { mode: 'review', logLevel: 'error', build: { outDir } }
let browser, server
try {
  await build(config)
  server = await preview({ ...config, preview: { host: '127.0.0.1', port: 0 } })
  browser = await chromium.launch({
    channel: process.env.PW_CHANNEL || 'chrome',
    args: ['--disable-background-timer-throttling'],
  })
  const origin = server.resolvedUrls.local[0]
  for (const shape of format === 'both' ? ['wide', 'tall'] : [format]) {
    const width = shape === 'wide' ? 1600 : 900
    const height = shape === 'wide' ? 900 : 1600
    const viewport = shape === 'wide' ? { width, height } : { width: 414, height: 736 }
    const page = await browser.newPage({
      viewport,
      deviceScaleFactor: width / viewport.width,
      locale: lang,
    })
    const cdp = await page.context().newCDPSession(page)
    const errors = []
    page.on('pageerror', (e) => errors.push(e.message))
    page.on('response', (r) => {
      if (!r.ok() && r.status() !== 304) errors.push(r.url())
    })
    const openFrame = (t) => page.goto(origin + 'story?t=' + t + '&review=1&lang=' + lang)
    await openFrame(0)
    await page.waitForSelector('.review .stage[data-ready=true]')
    await page.evaluate(() => document.fonts.ready)
    const name = 'Ask-Ruella-' + lang + '-' + shape + '.mp4'
    const dest = path.join(output, name)
    const temp = dest + '.partial.mp4'
    const encoder = spawn(
      'ffmpeg',
      [
        '-hide_banner',
        '-loglevel',
        'error',
        '-y',
        '-f',
        'image2pipe',
        '-framerate',
        String(fps),
        '-vcodec',
        'mjpeg',
        '-i',
        'pipe:0',
        '-vf',
        'scale=' + width + ':' + height + ':out_color_matrix=bt709',
        '-colorspace',
        'bt709',
        '-color_trc',
        'bt709',
        '-color_primaries',
        'bt709',
        '-an',
        '-c:v',
        'libx264',
        '-threads',
        '4',
        '-preset',
        'medium',
        '-crf',
        '16',
        '-pix_fmt',
        'yuv420p',
        '-movflags',
        '+faststart',
        temp,
      ],
      { stdio: ['pipe', 'ignore', 'inherit'] },
    )
    const done = once(encoder, 'exit')
    encoder.stdin.on('error', (e) => errors.push(String(e)))
    let last = ''
    try {
      for (let i = 0; i < Math.round(duration * fps); i++) {
        const t = i / fps
        const { id } = cutAt(t)
        if (errors.length) throw Error(errors.join('\n'))
        if (id !== last) console.log(shape, id, t)
        await page.evaluate(
          (time) => window.dispatchEvent(new CustomEvent('review-time', { detail: time })),
          t,
        )
        const waitForFrame = () =>
          page.waitForFunction(
            ({ id, t }) => {
              const stage = document.querySelector('.stage')
              const movie = stage?.querySelector('video')
              return (
                stage?.dataset.shot === id &&
                stage.dataset.ready === 'true' &&
                Math.abs(Number(document.querySelector('.film').dataset.clock) - t) < 0.0001 &&
                (!movie || (!movie.seeking && movie.readyState >= 2))
              )
            },
            { id, t },
            { timeout: 15000 },
          )
        let reloaded = false
        try {
          await waitForFrame()
        } catch (error) {
          if (error.name !== 'TimeoutError' || errors.length) throw error
          // A stalled decoder can leave seeking=true indefinitely. Reopen
          // this exact paused frame, keeping the previous frames in FFmpeg.
          console.warn('Retrying', shape, id, 'at frame', i)
          await openFrame(t)
          await waitForFrame()
          reloaded = true
        }
        if (id !== last || reloaded) {
          await page.evaluate(async () => {
            await document.fonts.ready
            await Promise.all([...document.images].map((image) => image.decode()))
            if (document.querySelector('.negative') && !document.querySelector('video'))
              throw Error('Missing performance')
          })
        }
        const frame = await cdp.send('Page.captureScreenshot', {
          format: 'jpeg',
          quality: 96,
          fromSurface: true,
        })
        if (!encoder.stdin.write(Buffer.from(frame.data, 'base64'))) await once(encoder.stdin, 'drain')
        last = id
      }
      encoder.stdin.end()
      const [code] = await done
      if (code !== 0) throw Error('ffmpeg exit ' + code)
      await rename(temp, dest)
      console.log(dest)
    } finally {
      if (encoder.exitCode === null && !encoder.signalCode) {
        encoder.stdin.end()
        encoder.kill()
        await done
      }
      await rm(temp, { force: true })
      await page.close()
    }
  }
} finally {
  await browser?.close()
  await server?.close()
  await rm(outDir, { force: true, recursive: true })
}
