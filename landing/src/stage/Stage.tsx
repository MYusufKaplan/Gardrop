import { useLayoutEffect, useRef, useState } from 'react'
import type { Copy } from '../story/language.ts'
import { useMatch, type Clock } from '../story/useClock.ts'
import { art, clamp, clipFor, ease, type Shot } from '../story/model.ts'
import { movieFor } from './media.ts'
import { Phone } from './Phone.tsx'
import { Welcome } from '../ui.tsx'
import './stage.css'

interface FrameProps {
  clock: Clock
  text: Copy
  portrait: boolean
  still: boolean
}

function Movie({ name, clock, separate }: { name: string; clock: Clock; separate: boolean }) {
  const host = useRef<HTMLDivElement>(null)
  const top = useRef<HTMLCanvasElement>(null)
  const bottom = useRef<HTMLCanvasElement>(null)
  const [blocked, setBlocked] = useState(false)
  const film = clock.playable && !blocked ? movieFor(name).video : null
  const { active, local, requestPlay } = clock
  useLayoutEffect(() => {
    const parent = host.current
    if (!parent || !film) return
    parent.append(film)
    function fail() {
      setBlocked(true)
    }
    film.addEventListener('error', fail)
    return () => {
      film.removeEventListener('error', fail)
      film.pause()
      film.remove()
    }
  }, [film])

  useLayoutEffect(() => {
    if (!film) return
    if (active) {
      let ignore = false
      void film.play().catch((error) => {
        if (ignore) return
        if (error.name === 'NotAllowedError' && requestPlay()) return
        setBlocked(true)
      })
      return () => {
        ignore = true
      }
    }
    film.pause()
  }, [active, film, requestPlay])
  // Let the hardware decoder play through in real time. Only seek on a
  // deliberate jump, single-frame review or substantial decoder drift.
  useLayoutEffect(() => {
    if (!film) return
    if (Math.abs(film.currentTime - local) > (active ? 0.115 : 0.008)) {
      film.currentTime = Math.min(local, film.duration - 0.001)
    }
  }, [active, local, film])
  useLayoutEffect(() => {
    if (!separate || !film) return
    const ela = top.current?.getContext('2d', { alpha: false })
    const su = bottom.current?.getContext('2d', { alpha: false })
    if (!ela || !su) return
    let handle = 0
    let cancelled = false
    const paint = () => {
      if (cancelled || film.readyState < 2) return
      ela.drawImage(film, 0, 0, 836, 940, 0, 0, 836, 940)
      su.drawImage(film, 836, 0, 836, 940, 0, 0, 836, 940)
    }
    const draw = () => {
      paint()
      if (!cancelled) handle = film.requestVideoFrameCallback(draw)
    }
    film.addEventListener('seeked', paint)
    if ('requestVideoFrameCallback' in film) draw()
    else {
      const tick = () => {
        paint()
        handle = requestAnimationFrame(tick)
      }
      tick()
    }
    return () => {
      cancelled = true
      film.removeEventListener('seeked', paint)
      if ('cancelVideoFrameCallback' in film) film.cancelVideoFrameCallback(handle)
      else cancelAnimationFrame(handle)
    }
  }, [film, separate])

  return (
    <>
      {separate ? (
        <div className="split-still">
          <img src={art(name)} alt="" />
          <img src={art(name)} alt="" />
        </div>
      ) : (
        <img className="movie-poster" src={art(name)} alt="" fetchPriority="high" />
      )}
      <div className="movie" ref={host} style={{ opacity: separate ? 0 : 1 }} />
      {separate && film && (
        <div className="split-call">
          <canvas width={836} height={940} ref={top} />
          <canvas width={836} height={940} ref={bottom} />
        </div>
      )}
    </>
  )
}

function camera(id: Shot, time: number, portrait: boolean) {
  switch (id) {
    case 'chair':
      return {
        scale: 1 + 0.038 * ease(time, 0, 3) + 0.061 * ease(time, 2.63, 3.12),
        origin: '60% 10%',
      }
    case 'snap':
      return {
        scale: 1 + 0.085 * ease(time, 0, 2.4) + 0.27 * ease(time, 2.6, 3.58),
        origin: portrait ? '43% 52%' : '37% 44%',
      }
    case 'closet':
      return {
        scale: 1 + 0.038 * ease(time, 0, 3.4) + 0.152 * ease(time, 3.5, 4.1),
        origin: portrait ? '66% 60%' : '43% 15%',
      }
    case 'call':
      return {
        scale: 1 + 0.019 * ease(time, 0, 2.83) + 0.21 * ease(time, 2.95, 3.54),
        origin: portrait ? '52% 49%' : '81% 26%',
      }
    case 'scan':
      return { scale: 1 + 0.067 * ease(time, 0, 2) + 0.11 * ease(time, 2, 2.7), origin: '51% 30%' }
    case 'decision':
      return { scale: 1.044 - 0.044 * ease(time, 0, 1.52), origin: '58% 9%' }
    default:
      return { scale: 1, origin: 'center' }
  }
}

function Performance({ clock, portrait, still }: FrameProps) {
  const {
    shot: { id },
    local: t,
  } = clock
  const clip = clipFor(id, portrait)!
  const { scale, origin } = camera(id, t, portrait)
  // Frame the two friends separately below 3:2. A centre crop of the
  // combined picture loses both faces on tablets and square windows.
  const separate = useMatch('(max-aspect-ratio: 3/2)') && id === 'call'
  const reveal = id === 'reveal'
  const closer = useMatch('(max-aspect-ratio: 4/5)')
  const pull = reveal ? 1 - ease(t, 0.33, closer ? 3.08 : 3.33) : 0
  const track = (14.4 - Math.min(16, t * 6.62)) * pull
  // Keep the opening close-up on Su when the portrait end frame is wider
  // than the viewport. The stage and the interactive shop share the crop.
  const pullScale = 1 + pull * (closer ? 2.38 : portrait ? 3.74 : 1.46)
  const transform = reveal
    ? 'translate(-50%, -50%) scale(' + pullScale + ') translate(' + track + '%,' + 13 * pull + '%)'
    : 'scale(' + (still ? 1 : scale) + ')'
  return (
    <div
      className={reveal ? 'shop-view negative' : 'negative'}
      style={{ transform, transformOrigin: origin }}
    >
      <Movie name={clip} key={clip} clock={clock} separate={separate} />
    </div>
  )
}

function Lining({ id, t }: { id: Shot; t: number }) {
  const off = id === 'decision' ? -1 + ease(t, 1.4, 2.02) : ease(t, -0.03, 0.77)
  return (
    <div className="lining" style={{ transform: 'translateX(' + -off * 111 + '%) rotate(4deg)' }} />
  )
}

function Caption({ clock, text, still }: FrameProps) {
  const { shot, local: t } = clock
  const { id } = shot
  if (id === 'reveal')
    return (
      <>
        <Welcome text={text} opacity={ease(t, 2.55, 3.05)} />
        <div className="end-signature" style={{ opacity: ease(t, 2.66, 3.18) }}>
          ruella.app
        </div>
      </>
    )
  const end = id === 'decision' ? 1.54 : shot.duration
  let line = id === 'scan' ? text.shopping : text.captions[id]
  let opacity = ease(t, 0, 0.27) * ease(t, end, end - 0.21)
  if (id === 'call') {
    line = t < 1.75 ? text.question : text.answer
    opacity *= Math.max(ease(t, 1.73, 1.51), ease(t, 1.75, 1.97))
  }
  if (id === 'chair') {
    const answer = still ? 1 : ease(t, 0.57, 1.13)
    return (
      <h1 className="caption opening" style={{ opacity: still ? 1 : ease(t, 3, 2.82) }}>
        {text.intro}{' '}
        <em style={{ opacity: answer, transform: 'translateY(' + (1 - answer) * 0.26 + 'em)' }}>
          {text.dilemma}
        </em>
      </h1>
    )
  }
  return (
    <p
      className={'caption ' + (id === 'call' ? 'conversation' : '')}
      style={{ opacity: still ? 1 : opacity }}
    >
      {line}
    </p>
  )
}

export function Stage(props: FrameProps) {
  const { portrait, clock, still, text } = props
  const {
    local,
    shot: { id },
  } = clock
  const clip = clipFor(id, portrait)
  return (
    <div className="stage" aria-hidden="true" data-shot={id} data-ready={clock.ready}>
      {clip ? <Performance {...props} /> : <Phone id={id} t={local} text={text} still={still} />}
      {(id === 'decision' || id === 'reveal') && !still && <Lining id={id} t={local} />}
      <div className="light" style={{ opacity: id === 'reveal' ? clamp(1 - local / 2.7) : 1 }} />
      {clock.available ? <Caption {...props} /> : <p className="caption">{text.missing}</p>}
    </div>
  )
}
