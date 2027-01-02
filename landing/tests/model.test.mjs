import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, statSync } from 'node:fs'
import { execFileSync, spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import {
  art,
  assetsFor,
  boutique,
  clipFor,
  cutAt,
  cuts,
  duration,
  ease,
  sample,
  stepAt,
  stillAt,
  stills,
  weights,
} from '../src/story/model.ts'
import { copy } from '../src/story/language.ts'

test(
  'the silent performance clips match the clock in both orientations',
  {
    skip: spawnSync('ffprobe', ['-version']).error ? 'Install FFmpeg for the media check' : false,
  },
  () => {
    const checked = new Set()
    for (const { id, duration } of cuts) {
      for (const portrait of [false, true]) {
        const name = clipFor(id, portrait)
        if (!name || checked.has(name)) continue
        const path = fileURLToPath(new URL('../public' + art(name, 'mp4'), import.meta.url))
        const { streams } = JSON.parse(
          execFileSync(
            'ffprobe',
            [
              '-v',
              'error',
              '-of',
              'json',
              '-show_entries',
              'stream=codec_name,width,height,duration,nb_frames,avg_frame_rate',
              path,
            ],
            { encoding: 'utf8' },
          ),
        )
        assert.equal(streams.length, 1, name)
        const [clip] = streams
        assert.equal(clip.codec_name, 'h264', name)
        assert.equal(clip.avg_frame_rate, '60/1', name)
        assert.equal(Number(clip.duration), duration, name)
        assert.equal(Number(clip.nb_frames), duration * 60, name)
        assert.deepEqual(
          [clip.width, clip.height],
          name.endsWith('-tall') ? [940, 1672] : [1672, 940],
          name,
        )
        checked.add(name)
      }
    }
    assert.equal(checked.size, 12)
  },
)

test('the 14 scenes cover one uninterrupted timeline with a single chapter cut', () => {
  assert.equal(cuts.length, 14)
  assert.equal(duration, 49.5)
  assert.equal(boutique, 29)
  assert.equal(new Set(cuts.map((c) => c.id)).size, 14)
  cuts.forEach(({ start, end, index }) => {
    assert.equal(cutAt(start).index, index)
    assert.equal(cutAt(end - 0.0001).index, index)
    assert.equal(stepAt(start, 1, false), end)
    assert.equal(stepAt(start, -1, false), cuts[Math.max(0, index - 1)].start)
  })
})

test('still mode reaches the same store in six manual advances', () => {
  let t = sample('chair')
  const visits = []
  while (t < duration && visits.length <= 6) {
    visits.push(cutAt(t).id)
    t = stepAt(t, 1, true)
  }
  assert.deepEqual(visits, ['chair', 'snap', 'mannequin', 'score', 'duplicate', 'swap'])
  assert.equal(t, duration)
  assert.equal(stepAt(sample('mannequin'), -1, true), sample('snap'))
  assert.equal(stills.length, 6)
  for (const c of cuts) {
    const panel = cutAt(stillAt(c.start))
    assert.ok(stills.includes(panel))
    if (c.start >= boutique) assert.ok(panel.start >= boutique)
  }
  assert.equal(stillAt(22.3), sample('score'))
  assert.equal(stillAt(48), sample('swap'))
})

test('both locales describe every scene, including the direct boutique chapter', () => {
  for (const lang of Object.values(copy)) {
    assert.deepEqual(
      Object.keys(lang.captions),
      cuts.map((c) => c.id),
    )
    assert.equal(lang.views.length, 4)
  }
  assert.equal(ease(0, 1, 0), 1)
  assert.equal(ease(5, 1, 0), 0)
  assert.equal(ease(1.5, 1, 2), 0.5)
})

test('all declared sources ship locally, including both H1 images under 350 KB', () => {
  const bytes = (id, type = 'webp') =>
    statSync(new URL('../public' + art(id, type), import.meta.url)).size
  for (const portrait of [true, false]) {
    for (const { id } of cuts) {
      const clip = clipFor(id, portrait)
      if (clip) {
        assert.ok(bytes(clip, 'mp4') > 0)
        if (id === 'chair') assert.ok(bytes(clip) < 350_000)
      }
      for (const name of assetsFor(id, portrait)) assert.ok(bytes(name) > 0, name)
    }
  }
  assert.ok(bytes('reveal') < 600_000)
})

test('demo data exposes the eight Dart factors and distinguishes the three suggestions', () => {
  const { ela, su } = JSON.parse(readFileSync(new URL('../src/story/looks.json', import.meta.url)))
  assert.equal(ela.score, 91)
  assert.equal(ela.total, 91.256)
  assert.equal(
    Object.values(weights).reduce((a, b) => a + b),
    100,
  )
  assert.equal(new Set(su.map((s) => s.items.join())).size, 3)
  for (const s of [ela, ...su]) {
    assert.equal(s.score, Math.round(s.total))
    const total = Object.entries(weights).reduce((sum, [k, w]) => sum + (s.factors[k] * w) / 100, 0)
    assert.equal(Number(total.toFixed(4)), s.total)
    assert.deepEqual(Object.keys(s.factors), Object.keys(copy.en.factors))
    assert.ok(s.items.includes('camel') === (s !== ela))
  }
})
