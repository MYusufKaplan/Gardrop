import { test, expect, type Page } from '@playwright/test'
import { cuts } from '../src/story/model.ts'

function button(page: Page, name: string) {
  return page.getByRole('button', { name, exact: true })
}
function shot(page: Page, id: string) {
  return expect(page.locator('.stage[data-ready=true]')).toHaveAttribute('data-shot', id)
}
function time(page: Page) {
  return page.locator('.film').getAttribute('data-clock').then(Number)
}
async function startIfRequired(page: Page) {
  await page.waitForFunction(
    () => {
      const t = Number(document.querySelector<HTMLElement>('.film')?.dataset.clock)
      return t > 0.1 || !!document.querySelector('.start-story')
    },
    null,
    { timeout: 4000 },
  )
  if (await page.locator('.start-story').isVisible()) await button(page, 'Play story').click()
}
test('autoplay, pause, seek, transcript, app overlay and return visits', async ({ page }) => {
  await page.goto('/')
  await shot(page, 'chair')
  await startIfRequired(page)
  await expect.poll(() => time(page)).toBeGreaterThan(0.16)
  await button(page, 'Pause').click()
  const held = await time(page)
  await button(page, 'Get the app').click()
  await expect(page.getByRole('dialog')).toBeVisible()
  await expect(page.getByRole('link', { name: 'Open the web app' })).toHaveAttribute(
    'href',
    '/app/',
  )
  await page.keyboard.press('Escape')
  await expect(button(page, 'Get the app')).toBeFocused()
  expect(await time(page)).toBe(held)
  await page.keyboard.press('ArrowRight')
  await shot(page, 'snap')
  await button(page, 'Story transcript').click()
  await button(page, 'At the boutique').click()
  await shot(page, 'call')
  await button(page, 'Play').click()
  await expect.poll(() => time(page)).toBeGreaterThan(29.12)
  await button(page, 'Get the app').click()
  const stopped = await time(page)
  await page.waitForTimeout(190)
  expect(await time(page)).toBe(stopped)
  await button(page, 'Close').click()
  await expect.poll(() => time(page)).toBeGreaterThan(stopped)
  await button(page, 'Skip to store').click()
  await page.reload()
  await expect(button(page, 'Replay story')).toBeVisible()
  await button(page, 'Replay story').click()
  await expect(page).toHaveURL(/\/story$/)
  await shot(page, 'chair')
})

test('reduced motion needs no MP4 and goes directly to the store', async ({ page }) => {
  const files: string[] = []
  page.on('request', (r) => files.push(r.url()))
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto('/story')
  for (const id of ['chair', 'snap', 'mannequin', 'score', 'duplicate', 'swap']) {
    await shot(page, id)
    await button(page, id === 'swap' ? 'Enter the store' : 'Next shot').click()
  }
  await expect(button(page, 'Replay story')).toBeVisible()
  expect(files.filter((url) => url.endsWith('.mp4'))).toEqual([])
})

test('the store and direct download work without persistence or video', async ({ page }) => {
  await page.addInitScript(() => {
    Object.defineProperty(window, 'localStorage', {
      get() {
        throw new DOMException('No storage')
      },
    })
  })
  await page.route('**/*.mp4', (route) => route.abort())
  await page.goto('/download')
  await button(page, 'Close').click()
  await expect(button(page, 'Replay story')).toBeVisible()
  await button(page, 'Replay story').click()
  await shot(page, 'chair')
  await expect(page.locator('.movie-poster')).toBeVisible()
  await button(page, 'Skip to store').click()
  await page.locator('.entrance').click()
  await expect(page.getByRole('dialog')).toBeVisible()
  await page.keyboard.press('Escape')
  await expect(page.locator('.atelier')).toBeVisible()
})

test('a movie that never loads cannot block an immediate skip', async ({ page }) => {
  await page.route('**/*.mp4', () => {})
  await page.goto('/story', { waitUntil: 'domcontentloaded' })
  await button(page, 'Skip to store').click()
  await expect(button(page, 'Replay story')).toBeVisible()
})

test('downloads return to the exact frame and skip works from every scene', async ({ page }) => {
  test.setTimeout(65000)
  await page.setViewportSize({ width: 390, height: 844 })
  for (const cut of cuts) {
    const at = cut.start + cut.duration * 0.75
    await page.goto('/story?t=' + at)
    await shot(page, cut.id)
    await button(page, 'Get the app').click()
    await expect(page.getByRole('dialog')).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(button(page, 'Get the app')).toBeFocused()
    expect(await time(page), cut.id).toBe(at)
    await button(page, 'Skip to store').click()
    await expect(button(page, 'Replay story')).toBeVisible()
  }
})

test('Data Saver opens the relevant still when arriving from the boutique', async ({ page }) => {
  const movies: string[] = []
  page.on('request', (r) => {
    if (r.url().endsWith('.mp4')) movies.push(r.url())
  })
  await page.addInitScript(() => {
    Object.defineProperty(navigator, 'connection', { value: { saveData: true } })
  })
  await page.goto('/story?from=35')
  await shot(page, 'duplicate')
  await expect(page.getByRole('slider')).toHaveCount(0)
  await button(page, 'Next shot').click()
  await shot(page, 'swap')
  await button(page, 'Enter the store').click()
  await expect(button(page, 'Replay story')).toBeVisible()
  expect(movies).toEqual([])
})

test('normal playback reaches the shop from every shot, with no network beyond the preview', async ({
  page,
}) => {
  test.setTimeout(85000)
  const errors: string[] = []
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('http://127.0.0.1:4197/')) errors.push(r.url())
  })
  await page.setViewportSize({ width: 390, height: 844 })
  // Observe from inside the page. External polling can miss a short cut
  // during trace capture or inadvertently grant WebKit a user activation.
  const completed = Promise.withResolvers<{ visited: string[]; players: number }>()
  await page.exposeFunction('reportStory', completed.resolve)
  await page.exposeFunction('tapPlay', () => button(page, 'Play story').click())
  await page.addInitScript(() => {
    const host = window as unknown as {
      reportStory: (result: { visited: string[]; players: number }) => void
      tapPlay: () => Promise<void>
    }
    const seen = new Set<string>()
    const players = new Set<HTMLVideoElement>()
    let tapped = false
    function observe() {
      const stage = document.querySelector<HTMLElement>('.stage')
      if (document.querySelector('.atelier'))
        return host.reportStory({ visited: [...seen], players: players.size })
      if (!tapped && document.querySelector('.start-story')) {
        tapped = true
        void host.tapPlay()
      }
      const video = stage?.querySelector('video')
      if (video) players.add(video)
      if (
        stage?.dataset.ready === 'true' &&
        (!stage.querySelector('.negative') || (video && video.currentTime > 0 && !video.paused))
      )
        seen.add(stage.dataset.shot!)
      requestAnimationFrame(observe)
    }
    observe()
  })
  await page.goto('/story')
  const { visited, players } = await completed.promise
  await expect(button(page, 'Replay story')).toBeVisible()
  expect(players).toBeLessThanOrEqual(2)
  expect(visited).toEqual([
    'chair',
    'snap',
    'studio',
    'closet',
    'suggest',
    'mannequin',
    'score',
    'ring',
    'call',
    'scan',
    'duplicate',
    'swap',
    'decision',
    'reveal',
  ])
  expect(errors).toEqual([])
  await expect(page).toHaveURL('http://127.0.0.1:4197/')
  expect(await page.evaluate(() => localStorage.getItem('ruella.seenIntro.v1'))).toBeTruthy()
})

test('a browser requiring a gesture offers one tap to start the actual movie', async ({ page }) => {
  await page.addInitScript(() => {
    const original = HTMLMediaElement.prototype.play
    let first = true
    HTMLMediaElement.prototype.play = function () {
      if (!first) return original.call(this)
      first = false
      return Promise.reject(new DOMException('Needs a tap', 'NotAllowedError'))
    }
  })
  await page.goto('/story')
  await expect(button(page, 'Play story')).toBeVisible()
  const t = await time(page)
  await page.waitForTimeout(140)
  expect(await time(page)).toBe(t)
  await button(page, 'Play story').click()
  await expect
    .poll(() => page.locator('video').evaluate((v) => v.currentTime))
    .toBeGreaterThan(0.12)
  await expect(page.locator('.start-story')).toHaveCount(0)
  await expect(button(page, 'Pause')).toBeVisible()
})

test('the call, translated captions and playback position survive rotation', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto('/story?lang=tr&t=30.2')
  await shot(page, 'call')
  await expect(page.locator('html')).toHaveAttribute('lang', 'tr')
  await expect(page.locator('.caption')).toHaveText('“Sence alayım mı?”')
  const canvases = page.locator('.split-call canvas')
  for (const [width, height, layout] of [
    [320, 568, 'stack'],
    [768, 1024, 'stack'],
    [900, 830, 'pair'],
    [844, 390, 'wide'],
    [1440, 900, 'wide'],
    [390, 844, 'stack'],
  ] as const) {
    await page.setViewportSize({ width, height })
    await expect(canvases).toHaveCount(layout === 'wide' ? 0 : 2)
    if (layout !== 'wide') {
      await expect
        .poll(async () => {
          const a = await canvases.first().boundingBox()
          const b = await canvases.last().boundingBox()
          return a && b && (a.y === b.y ? 'pair' : 'stack')
        })
        .toBe(layout)
    }
    await expect(page.locator('video')).toHaveCount(1)
    await expect
      .poll(async () =>
        page.locator('video').evaluate((v) => !v.seeking && Math.abs(v.currentTime - 1.2) < 0.01),
      )
      .toBe(true)
    expect(await time(page)).toBe(30.2)
  }
  await button(page, 'English').click()
  await expect(page.locator('.caption')).toHaveText('“Should I buy this?”')
  await expect(button(page, 'Play')).toBeVisible()
  await expect(page).toHaveURL(/lang=en/)
  expect(await time(page)).toBe(30.2)
})

test('the small-screen player, captions and store controls stay reachable in both languages', async ({
  page,
}) => {
  for (const [width, height] of [
    [320, 568],
    [390, 844],
    [568, 320],
    [768, 1024],
    [690, 680],
    [1440, 900],
  ]) {
    await page.setViewportSize({ width, height })
    await page.goto('/story?lang=tr&t=37.5')
    await shot(page, 'duplicate')
    await page.evaluate(() => document.fonts.ready)
    const controls = page.locator('.bar button, .player-controls button, .timeline input')
    const clipped = await controls.evaluateAll((elements) =>
      elements
        .filter((button) => {
          const r = button.getBoundingClientRect()
          return (
            r.left < 0 ||
            r.right > innerWidth ||
            r.top < 0 ||
            r.bottom > innerHeight ||
            r.width < 43 ||
            r.height < 43
          )
        })
        .map((b) => b.outerHTML.slice(0, 50)),
    )
    expect(clipped, width + '×' + height).toEqual([])
    const a = await page.locator('.glass').boundingBox()
    const b = await page.locator('.caption').boundingBox()
    expect(
      a && b && (a.y + a.height <= b.y || a.x + a.width <= b.x),
      width + '×' + height,
    ).toBeTruthy()
    await page.locator('.bypass').click()
    await expect(page.locator('.shop-image')).toBeVisible()
    if (await page.locator('.atelier h1').isVisible()) {
      const title = await page.locator('.atelier h1').boundingBox()
      const shop = await page.locator('.shop').boundingBox()
      expect(title && shop && title.y + title.height <= shop.y).toBeTruthy()
    }
    await page.locator('.entrance').click({ timeout: 2500 })
    await expect(page.getByRole('dialog')).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(page.getByRole('dialog')).toHaveCount(0)
    await button(page, 'English').click()
    await expect(button(page, 'Replay story')).toBeVisible()
  }
})

test('scrubbing resumes only when already playing, including on the final pullback', async ({
  page,
}) => {
  await page.goto('/story?t=23.5')
  await shot(page, 'score')
  const slider = page.getByRole('slider')
  await slider.focus()
  await slider.press('End')
  await shot(page, 'reveal')
  await expect(button(page, 'Play')).toBeVisible()
  expect(await time(page)).toBeCloseTo(49.49, 2)
  await slider.press('Home')
  await shot(page, 'chair')
  await button(page, 'Play').click()
  const r = (await slider.boundingBox())!
  await page.mouse.move(r.x + r.width * 0.16, r.y + r.height / 2)
  await page.mouse.down()
  await page.mouse.move(r.x + r.width * 0.49, r.y + r.height / 2, { steps: 3 })
  await shot(page, 'score')
  const held = await time(page)
  await expect(button(page, 'Play')).toBeVisible()
  await page.mouse.move(r.x + r.width * 0.49, r.y - 30)
  await page.mouse.up()
  await expect.poll(() => time(page)).toBeGreaterThan(held + 0.03)
  await button(page, 'Pause').click()
  await slider.click({ position: { x: r.width * 0.77, y: r.height / 2 } })
  await shot(page, 'duplicate')
  await expect(button(page, 'Play')).toBeVisible()
})

test('store deep links, Back and Forward, and direct story links', async ({ page }) => {
  await page.goto('/the-science')
  await expect(page.locator('dialog strong')).toHaveText('91/100')
  await expect(page.locator('dialog .factor')).toHaveCount(8)
  await button(page, 'Close').click()
  await expect(button(page, 'Replay story')).toBeVisible()
  await button(page, 'Plans').click()
  await expect(page).toHaveURL(/\/pricing$/)
  await page.getByRole('dialog').getByRole('button', { name: 'Get the app' }).click()
  await expect(page).toHaveURL(/\/download$/)
  await page.goBack()
  await expect(page.getByRole('dialog')).toHaveCount(0)
  await expect(button(page, 'Replay story')).toBeVisible()
  await page.goForward()
  await expect(page.getByRole('dialog')).toBeVisible()
  await button(page, 'Close').click()
  await expect(page.getByRole('dialog')).toHaveCount(0)
  await button(page, 'Shopping').click()
  await expect(page).toHaveURL(/should-i-buy$/)
  await expect(page.getByRole('dialog').getByText(/watch.*scene/i)).toHaveCount(0)
  await button(page, 'Close').click()
  await page.goto('/story?from=35')
  await shot(page, 'duplicate')
  await expect.poll(() => time(page)).toBeGreaterThan(35.1)
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await expect(page.getByRole('slider')).toHaveCount(0)
  await shot(page, 'duplicate')
  await button(page, 'Next shot').click()
  await shot(page, 'swap')
  await button(page, 'Enter the store').click()
  await expect(button(page, 'Replay story')).toBeVisible()
})
