// All the acting, camera moves, screen transitions and captions use seconds
// on one clock. The time inside a cut is independent of the display rate.
export const sequence = [
  ['chair', 3],
  ['snap', 3.5],
  ['studio', 3.5],
  ['closet', 4],
  ['suggest', 3],
  ['mannequin', 5],
  ['score', 4.5],
  ['ring', 2.5],
  ['call', 3.5],
  ['scan', 2.5],
  ['duplicate', 4],
  ['swap', 5],
  ['decision', 2],
  ['reveal', 3.5],
] as const

export type Shot = (typeof sequence)[number][0]
export interface Cut {
  id: Shot
  index: number
  start: number
  duration: number
  end: number
}
let cursor = 0
export const cuts: Cut[] = sequence.map(([id, duration], index) => {
  const start = cursor
  cursor += duration
  return { id, index, duration, start, end: cursor }
})
export const duration = cursor
export const startOf = (id: Shot) => cuts.find((c) => c.id === id)!.start
export const boutique = startOf('call')
// Shown at the bench. A test checks these percentages against every
// unpersonalized total exported by the Flutter scoring service.
export const weights = {
  harmony: 30,
  proportion: 13,
  formality: 13,
  pattern: 11,
  silhouette: 10,
  fabric: 8,
  season: 8,
  elongation: 7,
}
export const frames: Partial<Record<Shot, number>> = {
  chair: 1.4,
  snap: 1.7,
  mannequin: 1.1,
  score: 4,
  duplicate: 3,
  swap: 4.7,
}
export const stills = cuts.filter((c) => c.id in frames)

export function cutAt(time: number): Cut {
  return cuts.find((c) => time < c.end) ?? cuts[cuts.length - 1]
}

export function stepAt(time: number, direction: 1 | -1, still: boolean) {
  const list = still ? stills : cuts
  const index = list.indexOf(cutAt(time)) + direction
  if (index >= list.length) return duration
  const dest = list[Math.max(0, index)]
  return dest.start + (still ? frames[dest.id]! : 0)
}

export function clamp(n: number, low = 0, high = 1) {
  return Math.min(high, Math.max(low, n))
}
export function ease(n: number, a = 0, b = 1) {
  const u = clamp((n - a) / (b - a))
  return u * u * (3 - 2 * u)
}
export function pop(n: number, start: number, length = 0.5) {
  const x = clamp((n - start) / length) - 1
  return 1 + 2.15 * x ** 3 + 1.15 * x ** 2
}
export function timecode(s: number) {
  return Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0')
}

const performances: Shot[] = ['chair', 'snap', 'closet', 'call', 'scan', 'decision', 'reveal']
export function clipFor(id: Shot, portrait: boolean) {
  if (!performances.includes(id)) return null
  return id + (portrait && id !== 'call' && id !== 'reveal' ? '-tall' : '')
}
export function assetsFor(id: Shot, portrait: boolean): string[] {
  const clip = clipFor(id, portrait)
  if (clip) return id === 'decision' || id === 'reveal' ? [clip, 'lining'] : [clip]
  if (id === 'duplicate' || id === 'swap') {
    return ['su-view', 'su-grip', 'pieces', 'pointer', id === 'duplicate' ? 'owned' : 'rail']
  }
  const home = ['ela-view', 'ela-grip', 'pointer']
  switch (id) {
    case 'studio':
      return [...home, 'capture', 'pieces']
    case 'suggest':
      return [...home, 'pieces']
    case 'ring':
      return [...home, 'su', 'look-0']
    case 'score':
      return [...home, 'look-0']
    default:
      return [...home, 'pieces', 'look-0', 'look-1', 'look-2', 'look-3']
  }
}
export const art = (name: string, ext = 'webp') => '/_l/intro/' + name + '.' + ext

// Local, deterministic six-panel version for reduced motion or Data Saver.
export function sample(id: Shot) {
  const c = cuts.find((cut) => cut.id === id)!
  return c.start + (frames[id] ?? c.duration * 0.55)
}

// Follow a chapter link or a system preference change without sending a
// reader halfway through the film back to the opening panel.
export function stillAt(time: number) {
  const panel = stills.find((c) => time < c.end) ?? stills[stills.length - 1]
  return sample(panel.id)
}
