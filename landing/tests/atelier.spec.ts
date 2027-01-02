import { expect, test } from '@playwright/test'

test('the portrait movie lands on the boutique with no resize or lost faces', async ({ page }) => {
  for (const [width, height] of [
    [320, 568],
    [390, 844],
    [414, 736],
    [430, 932],
    [768, 1024],
  ]) {
    await page.setViewportSize({ width, height })
    await page.goto('/story?t=49.49')
    const end = page.locator('.stage[data-ready=true] .shop-view')
    await expect(end).toBeVisible()
    const frame = (await end.boundingBox())!
    const title = (await page.locator('.welcome').boundingBox())!
    expect(title.y + title.height).toBeLessThan(frame.y)
    expect(frame.x + (frame.width * 300) / 1672).toBeGreaterThan(0)
    expect(frame.x + (frame.width * 1420) / 1672).toBeLessThan(width)
    await page.locator('.bypass').click()
    const store = (await page.locator('.shop').boundingBox())!
    expect(store).toEqual(frame)
    const door = (await page.locator('.entrance').boundingBox())!
    const directory = (await page.locator('.directory').boundingBox())!
    const replay = (await page.locator('.replay').boundingBox())!
    expect(door.y + door.height).toBeLessThan(directory.y)
    expect(directory.y + directory.height).toBeLessThan(replay.y)
  }
})

test('one gesture at a time, with non-overlapping speech bubbles and a pause control', async ({
  page,
}) => {
  await page.goto('/atelier')
  const motion = page.locator('video.moment')
  const bubble = page.getByRole('tooltip')
  await page.locator('.guest-1.guest').hover()
  await expect(motion).toHaveAttribute('src', /coat\.mp4$/)
  await expect(bubble).toContainText('Ruella')
  const labels = page.locator('.markers .pin span')
  await expect(labels).toHaveText(['Closet', 'Shopping', 'Scoring', 'Plans'])
  for (const label of await labels.all()) {
    await expect(label).toHaveCSS('opacity', '1')
    const l = (await label.boundingBox())!
    const b = (await bubble.boundingBox())!
    expect(
      l.x + l.width <= b.x ||
        l.x >= b.x + b.width ||
        l.y + l.height <= b.y ||
        l.y >= b.y + b.height,
    ).toBeTruthy()
  }
  await page.keyboard.press('Escape')
  await expect(bubble).toHaveCount(0)
  await page.locator('.point-3').focus()
  await expect(motion).toHaveAttribute('src', /counter\.mp4$/)
  await page.locator('.pause-motion').click()
  await expect(motion).toHaveCount(0)
  await page.locator('.guest-0.guest').hover()
  await expect(bubble).toContainText('Ruella')
  await expect(motion).toHaveCount(0)
  await page.locator('.pause-motion').click()
  await page.locator('.swatches').hover()
  await expect(page.locator('.wheel')).toBeVisible()
  await page.locator('.swatches').click()
  await expect(page.locator('.wheel')).toBeVisible()
  await expect(page.locator('.feature')).toBeVisible()
})

test('desktop examples can be enlarged, navigated and dismissed without losing the selected stop', async ({
  page,
}) => {
  await page.goto('/atelier')
  await page.locator('.point-0').click()
  const feature = page.locator('.feature')
  await expect(feature.locator('.example img')).toHaveAttribute('src', /closet-en.webp/)
  await feature.locator('.magnify').click()
  const zoom = page.locator('.expanded')
  await expect(zoom).toBeVisible()
  await zoom.getByRole('button', { name: 'Next example' }).click()
  await expect(zoom.locator('.example img')).toHaveAttribute('src', /lookbook-en.webp/)
  await page.keyboard.press('Escape')
  await expect(zoom).toHaveCount(0)
  await expect(feature.locator('.example img')).toHaveAttribute('src', /lookbook-en.webp/)
  await feature.locator('.stops button').nth(1).click()
  await expect(page).toHaveURL(/should-i-buy$/)
  await expect(feature.locator('.example img')).toHaveAttribute('src', /check-en.webp/)
  await feature.getByRole('button', { name: 'Next example' }).click()
  await expect(feature.locator('.example .advice')).toContainText('I’d skip this one.')
  await feature.getByRole('button', { name: 'Next example' }).click()
  await expect(feature.locator('.example .result')).toContainText('navy trousers')
  await feature.locator('.language').click()
  await expect(feature.locator('.example .result')).toContainText('Lacivert')
  await feature.locator('.stops button').nth(2).click()
  await expect(page.locator('.bench strong')).toHaveText('91/100')
  await page.locator('.options button').last().click()
  await expect(page.locator('.bench strong')).toHaveText('86/100')
  await expect(page.locator('.factor')).toHaveCount(8)
  await page.goBack()
  await expect(feature).toHaveCount(0)
  await expect(page).toHaveURL(/atelier$/)
})

test.describe('touch', () => {
  test.use({ hasTouch: true, viewport: { width: 320, height: 568 } })
  test('Turkish touch targets and stacked, scrollable examples work without motion', async ({
    page,
  }) => {
    const clips: string[] = []
    page.on('request', (r) => {
      if (r.url().endsWith('.mp4')) clips.push(r.url())
    })
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/atelier?lang=tr')
    for (const [target, route] of [
      ['.guest-0.guest', 'fitting-rooms'],
      ['.guest-2.guest', 'pricing'],
      ['.customer', 'pricing'],
      ['.swatches', 'the-science'],
    ]) {
      await page.locator(target).tap()
      await expect(page).toHaveURL(new RegExp('/' + route + '$'))
      await page.locator('.feature .back').tap()
    }
    await page.locator('.guest-1.guest').tap()
    const feature = page.locator('.feature')
    await expect(feature.locator('.example img')).toHaveAttribute('src', /check-tr.webp/)
    await expect(feature.getByRole('note')).toContainText('Ruella')
    const prop = (await feature.locator('.closeup').boundingBox())!
    const example = (await feature.locator('.example').boundingBox())!
    expect(example.y).toBeGreaterThan(prop.y + prop.height)
    expect(await feature.evaluate((node) => node.scrollWidth)).toBe(320)
    await feature.locator('.example').scrollIntoViewIfNeeded()
    const target = (await feature.locator('.example').boundingBox())!
    await page.touchscreen.tap(target.x + target.width / 2, target.y + target.height / 2)
    await expect(page.locator('.expanded')).toBeVisible()
    await page.locator('.expanded .example-bar button').last().tap()
    await feature.locator('.back').tap()
    await expect(feature).toHaveCount(0)
    expect(clips).toEqual([])
  })
})
test('each character and prop opens its shared stop with a continuous camera', async ({ page }) => {
  await page.setViewportSize({ width: 1366, height: 768 })
  await page.goto('/atelier')
  const hall = page.locator('.shop')
  const camera = page.locator('.camera')
  const scale = () => camera.evaluate((node) => new DOMMatrix(getComputedStyle(node).transform).a)
  const store = (await hall.boundingBox())!
  const scene = await camera.elementHandle()
  for (const [x, y, route, gesture] of [
    [22, 32, 'fitting-rooms', 'mirror'],
    [34, 10, 'fitting-rooms', 'mirror'],
    [42, 35, 'should-i-buy', 'coat'],
    [56, 43, 'should-i-buy', 'coat'],
    [68, 15, 'the-science', 'wheel'],
    [68, 30, 'the-science', 'wheel'],
    [82, 40, 'pricing', 'counter'],
    [87, 54, 'pricing', 'counter'],
    [70, 57, 'pricing', 'counter'],
  ] as const) {
    const mouseX = store.x + (store.width * x) / 100
    const mouseY = store.y + (store.height * y) / 100
    // Start a fresh gesture even when successive targets share the same clip.
    const other = gesture === 'wheel' ? '.guest-0.guest' : '.swatches'
    await page.locator(other).hover()
    await page.mouse.move(mouseX, mouseY)
    const performance = page.locator(
      gesture === 'wheel' ? '.wheel' : 'video.moment[src$="/' + gesture + '.mp4"]',
    )
    await expect(performance).toBeVisible()
    const source = await performance.elementHandle()
    await page.mouse.click(mouseX, mouseY)
    await expect(page).toHaveURL(new RegExp('/' + route + '$'))
    expect(await scene!.evaluate((node) => node.isConnected)).toBe(true)
    expect(await source!.evaluate((node) => node.isConnected)).toBe(true)
    await expect.poll(scale).toBeGreaterThan(1.05)
    await page.locator('.feature .back').click()
    await expect.poll(scale).toBeCloseTo(1, 3)
  }
})

test('the scoring wheel repeats in close-up and pauses on request', async ({ page }) => {
  await page.goto('/the-science')
  await expect(page.locator('.wheel')).toBeVisible()
  await expect(page.locator('.wheel')).toHaveCount(0)
  await expect(page.locator('.wheel')).toBeVisible()
  await page.locator('.pause-motion').click()
  await expect(page.locator('.wheel')).toHaveCount(0)
})

test('the store links to Apple and the account screens in both languages', async ({ page }) => {
  for (const lang of ['tr', 'en']) {
    await page.goto('/atelier?lang=' + lang)
    await expect(page.locator('.signin')).toHaveAttribute('href', '/login?lang=' + lang)
    await expect(page.locator('.signup')).toHaveAttribute('href', '/login?mode=signup&lang=' + lang)
    await page.locator('.get').click()
    await expect(page.locator('.store-link')).toHaveAttribute(
      'href',
      'https://apps.apple.com/app/id6853576351',
    )
    await expect(page.locator('.store-link img')).toHaveAttribute(
      'src',
      '/_l/app-store-' + lang + '.svg',
    )
    await expect(page.locator('.web-link')).toHaveAttribute('href', '/app/')
  }
})
