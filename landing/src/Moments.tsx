import { useEffect, useRef, useState } from 'react'
import type { Copy } from './story/language.ts'
import { art } from './story/model.ts'
import './moments.css'

// Each performance starts and ends on the shop's resting pose. The renderer
// outputs only the moving rectangle, measured on the 1672 × 940 master.
const clips = [
  { name: 'mirror', x: 288, y: 160, width: 208, height: 336 },
  { name: 'coat', x: 832, y: 232, width: 256, height: 320 },
  { name: 'counter', x: 1088, y: 272, width: 384, height: 320 },
]
const wheel = clips.length
const order = [1, wheel, 2, 0]

function Performance({ index, done }: { index: number; done: () => void }) {
  const [playing, setPlaying] = useState(false)
  if (index === wheel) {
    return (
      <div className="wheel" aria-hidden="true">
        <div onAnimationEnd={done}>
          <img alt="" src={art('reveal')} />
        </div>
      </div>
    )
  }
  const { name, x, y, width, height } = clips[index]
  return (
    <video
      className={'moment' + (playing ? ' playing' : '')}
      aria-hidden="true"
      style={{
        left: (x / 1672) * 100 + '%',
        top: (y / 940) * 100 + '%',
        width: (width / 1672) * 100 + '%',
        height: (height / 940) * 100 + '%',
      }}
      src={'/_l/ambient/' + name + '.mp4'}
      muted
      autoPlay
      playsInline
      disablePictureInPicture
      onPlaying={() => setPlaying(true)}
      onEnded={done}
      onError={done}
    />
  )
}

// Scoring uses the wheel. Plans uses the third character clip.
const byZone = [0, 1, wheel, 2]

export function Moments({ paused, zone, hover }: { paused: boolean; zone: number; hover: number }) {
  const [hidden, setHidden] = useState(document.hidden)
  const [active, setActive] = useState<number | null>(null)
  const next = useRef(0)
  const rest = paused || hidden
  const selected = byZone[zone >= 0 ? zone : hover]

  useEffect(() => {
    const update = () => setHidden(document.hidden)
    document.addEventListener('visibilitychange', update)
    return () => document.removeEventListener('visibilitychange', update)
  }, [])

  useEffect(() => {
    if (rest) setActive(null)
    else if (selected !== undefined) setActive(selected)
  }, [selected, rest, zone])

  useEffect(() => {
    if (rest) return
    // A blocked or stalled video must not prevent the next performance.
    if (active !== null) {
      const watchdog = setTimeout(() => setActive(null), 5500)
      return () => clearTimeout(watchdog)
    }
    const timer = setTimeout(
      () => {
        setActive(selected ?? order[next.current++ % order.length])
      },
      zone >= 0 ? 3300 : 1900,
    )
    return () => clearTimeout(timer)
  }, [active, selected, rest, zone])

  return !rest && active !== null ? (
    <Performance key={active} index={active} done={() => setActive(null)} />
  ) : null
}

export function Remark({
  text,
  zone,
  touch = false,
}: {
  text: Copy
  zone: number
  touch?: boolean
}) {
  const index = byZone[zone]
  if (index === wheel) return null
  return (
    <div
      id="remark"
      role={touch ? 'note' : 'tooltip'}
      aria-label={text.placeholder}
      className={touch ? 'speech' : 'speech remark guest-' + index}
    >
      <b>{text.moments[index]}</b>
      {text.quotes[index]}
    </div>
  )
}
