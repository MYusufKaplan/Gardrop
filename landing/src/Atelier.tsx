import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import {
  ChevronRight,
  Download,
  Pause,
  Play,
  Ruler,
  ScanLine,
  Shirt,
  Tags,
  RotateCcw,
} from 'lucide-react'
import { art } from './story/model.ts'
import { useStillMode } from './story/useClock.ts'
import { Feature, type ShopProps } from './Feature.tsx'
import { Welcome } from './ui.tsx'
import { Moments, Remark } from './Moments.tsx'
import { trackEvent } from './analytics.ts'
import './shop.css'

export const routes = ['/fitting-rooms', '/should-i-buy', '/the-science', '/pricing']
const symbols = [Shirt, ScanLine, Ruler, Tags]
const targets = [
  ['prop curtains', 'guest guest-0'],
  ['prop rack', 'guest guest-1'],
  ['prop workbench', 'swatches'],
  ['prop counter', 'guest guest-2', 'customer'],
]

// The dialog supplies a destination rectangle, never a second photograph.
// Map the untransformed shop to it so even an in-flight gesture stays intact.
function useCamera(zone: number) {
  const shop = useRef<HTMLDivElement>(null)
  const frame = useRef<HTMLDivElement>(null)
  useLayoutEffect(() => {
    const scene = shop.current!
    const target = frame.current
    if (!target) {
      scene.style.removeProperty('--pose')
      scene.style.removeProperty('--scroll')
      return
    }
    const dialog = target.closest('dialog')!
    const crop = target.parentElement!
    // On small phones the navigation can be a screen below the prop.
    dialog.scrollTop = 0
    const scroll = () => scene.style.setProperty('--scroll', -dialog.scrollTop + 'px')
    const fit = () => {
      const from = scene.getBoundingClientRect()
      const to = target.getBoundingClientRect()
      const mask = crop.getBoundingClientRect()
      const x = to.left - from.left
      const y = to.top - from.top + dialog.scrollTop
      scene.style.setProperty('--pose', `translate(${x}px, ${y}px) scale(${to.width / from.width})`)
      scene.style.setProperty('--crop-x', mask.left - from.left + 'px')
      scene.style.setProperty('--crop-y', mask.top - from.top + dialog.scrollTop + 'px')
      scene.style.setProperty('--crop-w', mask.width + 'px')
      scene.style.setProperty('--crop-h', mask.height + 'px')
      scroll()
    }
    fit()
    const observer = new ResizeObserver(fit)
    for (const node of [scene, target, crop, crop.parentElement!, dialog]) observer.observe(node)
    dialog.addEventListener('scroll', scroll)
    return () => {
      observer.disconnect()
      dialog.removeEventListener('scroll', scroll)
    }
  }, [zone])
  return { shop, frame }
}

export function Atelier(props: ShopProps & { blocked: boolean }) {
  const { text, zone, open, get, replay, blocked } = props
  const ref = useRef<HTMLElement>(null)
  const { shop, frame } = useCamera(zone)
  const names = [text.add, text.rail, text.bench, text.checkout]
  const [pause, setPause] = useState(false)
  const [hover, setHover] = useState(-1)
  const noMotion = useStillMode()
  const focused = zone >= 0
  useEffect(() => {
    ref.current?.focus({ preventScroll: true })
    const dismiss = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setHover(-1)
    }
    document.addEventListener('keydown', dismiss)
    return () => document.removeEventListener('keydown', dismiss)
  }, [])
  const highlight = (i: number, source: 'map' | 'directory') => ({
    onPointerEnter: (e: React.PointerEvent) => {
      if (e.pointerType !== 'touch') setHover(i)
    },
    onPointerLeave: () => setHover(-1),
    onFocus: (e: React.FocusEvent) => {
      if (e.target.matches(':focus-visible')) setHover(i)
    },
    onBlur: () => setHover(-1),
    onClick: () => {
      setHover(-1)
      trackEvent('landing_room_opened', {
        room: routes[i]?.replace(/^\//, '') || String(i),
        source,
      })
      open(i)
    },
  })
  const motionControl = !noMotion && (
    <button
      className="pause-motion"
      aria-label={pause ? text.resumeMotion : text.pauseMotion}
      title={pause ? text.resumeMotion : text.pauseMotion}
      onClick={() => setPause(!pause)}
    >
      {pause ? <Play /> : <Pause />}
    </button>
  )
  return (
    <main
      className="atelier"
      data-zoomed={focused}
      data-still={noMotion}
      ref={ref}
      tabIndex={-1}
      aria-label={text.mapTitle}
    >
      <Welcome text={text} opacity={focused ? 0 : 1} />
      <div className="shop-view shop" ref={shop}>
        <div className="camera">
          <img className="shop-image" src={art('reveal')} alt={text.mapDesc} fetchPriority="high" />
          <Moments paused={pause || noMotion || blocked} zone={zone} hover={hover} />
        </div>
        <div className="markers">
          {names.map((name, i) => (
            <button
              className={'pin point-' + i}
              key={i}
              aria-label={name}
              aria-describedby={hover === i && i !== 2 ? 'remark' : undefined}
              {...highlight(i, 'map')}
            >
              {targets[i].map((target) => (
                <b key={target} className={target} aria-hidden="true" />
              ))}
              <i />
              <span>{name}</span>
            </button>
          ))}
        </div>
        {!focused && hover >= 0 && <Remark text={text} zone={hover} />}
        <button className="entrance" onClick={get}>
          <span>
            <Download />
            {text.get}
          </span>
        </button>
      </div>
      <nav className="directory" aria-label={text.mapTitle}>
        {symbols.map((Icon, i) => (
          <button
            key={i}
            {...highlight(i, 'directory')}
            aria-label={
              text.stops[i] +
              ' · ' +
              [text.addTitle, text.railTitle, text.scoreTitle, text.planTitle][i].join(' ')
            }
          >
            <Icon />
            {text.stops[i]}
            <ChevronRight />
          </button>
        ))}
      </nav>
      <button className="replay" onClick={() => replay()}>
        <RotateCcw /> {text.replay}
      </button>
      {focused ? <Feature {...props} frame={frame} motionControl={motionControl} /> : motionControl}
    </main>
  )
}
