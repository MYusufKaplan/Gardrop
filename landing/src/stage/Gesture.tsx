import { art, ease, type Shot } from '../story/model.ts'

// Contact coordinates are measured on the glass, in percent. The finger
// starts its stroke just before the carousel moves and lifts before reset.
const taps: Partial<Record<Shot, [number, number, number]>> = {
  studio: [54, 92, 0.68],
  suggest: [57, 92, 2.65],
  ring: [73, 75, 1.84],
  swap: [54, 82, 1.24],
}
export const swipes = [1.06, 2, 2.96, 3.96]

export function Gesture({ id, t }: { id: Shot; t: number }) {
  const swipe = id === 'mannequin'
  const tap = taps[id]
  if (!tap && !swipe) return null
  const [x, y, at] = tap ?? [84, 73, swipes[0]]
  const leave = id === 'suggest' ? 2.99 : at + 0.58
  const fly =
    1 - ease(t, at - 0.48, at - 0.048) + ease(t, swipe ? 4.28 : at + 0.088, swipe ? 4.84 : leave)
  if (fly >= 1) return null
  // The hand can still be on its way back from the previous stroke.
  // Sum complete strokes instead of switching to the nearest keyframe.
  const slide = swipe
    ? swipes.reduce((n, at) => n + ease(t, at - 0.05, at + 0.31) - ease(t, at + 0.34, at + 0.85), 0)
    : 0
  const returnArc = swipe
    ? swipes.reduce((n, at) => n + Math.sin(Math.PI * ease(t, at + 0.27, at + 0.84)), 0)
    : 0
  const press = swipe
    ? swipes.reduce((n, at) => n + ease(t, at - 0.12, at) - ease(t, at + 0.25, at + 0.4), 0)
    : ease(t, at - 0.13, at) - ease(t, at + 0.05, at + 0.17)
  const u = x + 38 * fly - slide * 41 + 6 * returnArc
  const v = y + 58 * fly + 12 * returnArc + 2 * slide - 4 * Math.sin(fly * Math.PI)
  const angle = swipe ? 12 - slide * 8 : 8
  const z = (1 - press) * 8 + fly * 28
  return (
    <div className="gesture" style={{ left: u + '%', top: v + '%' }}>
      <i style={{ opacity: 0.8 * press }} />
      <img
        alt=""
        src={art('pointer')}
        style={{
          transform:
            'perspective(700px) translate(-13.6%,-10.4%) translateZ(' +
            z +
            'px) rotateZ(' +
            angle +
            'deg) rotateX(' +
            (-11 + 10 * press) +
            'deg) rotateY(' +
            4 * slide +
            'deg)',
        }}
      />
    </div>
  )
}
