import { useEffect, useRef, useState } from 'react'
import { ArrowRight, BookOpen, ChevronLeft, ChevronRight, Pause, Play } from 'lucide-react'
import { Stage } from './stage/Stage.tsx'
import { useClock, useMatch, useStillMode, type Clock } from './story/useClock.ts'
import type { Copy } from './story/language.ts'
import { boutique, clamp, cuts, duration, stills, timecode } from './story/model.ts'
import { trackEvent } from './analytics.ts'
import { Dialog } from './ui.tsx'

interface Props {
  text: Copy
  complete: () => void
  blocked: boolean
  initial: number
  paused: boolean
}

function Controls({
  clock,
  text,
  still,
  read,
  complete,
}: {
  clock: Clock
  text: Copy
  still: boolean
  read: () => void
  complete: () => void
}) {
  const { shot, time, move, toggle, stopped } = clock
  const list = still ? stills : cuts
  const current = list.indexOf(shot)
  const last = current === list.length - 1
  const dragging = useRef<{ pointer: number; resume: boolean } | null>(null)
  function scrub(event: React.PointerEvent<HTMLInputElement>) {
    if (event.pointerId !== dragging.current?.pointer) return
    const track = event.currentTarget.getBoundingClientRect()
    const fraction = clamp((event.clientX - track.left) / track.width)
    clock.jump(Math.min(fraction * duration, duration - 0.01))
  }
  function startScrub(event: React.PointerEvent<HTMLInputElement>) {
    if (!event.isPrimary || event.button !== 0) return
    // Track the full width of the visible timeline. The native range thumb
    // occupies a different inset in each engine and may steal the drag.
    event.preventDefault()
    event.currentTarget.focus({ preventScroll: true })
    event.currentTarget.setPointerCapture(event.pointerId)
    dragging.current = { pointer: event.pointerId, resume: !clock.stopped }
    if (dragging.current.resume) toggle()
    scrub(event)
  }
  function endScrub(event: React.PointerEvent<HTMLInputElement>) {
    if (event.pointerId !== dragging.current?.pointer) return
    if (event.type === 'pointerup') scrub(event)
    if (dragging.current.resume) toggle()
    dragging.current = null
  }
  return (
    <div className="player-controls" role="group" aria-label={text.controls}>
      <div className="buttons">
        {!still && (
          <button
            className="play"
            type="button"
            aria-label={stopped ? text.play : text.pause}
            title={stopped ? text.play : text.pause}
            onClick={toggle}
          >
            {stopped ? <Play fill="currentColor" /> : <Pause fill="currentColor" />}
          </button>
        )}
        <button
          aria-label={text.previous}
          title={text.previous}
          disabled={current === 0}
          onClick={() => move(-1)}
        >
          <ChevronLeft />
        </button>
        <button
          aria-label={last ? text.over : text.next}
          title={last ? text.over : text.next}
          onClick={() => move(1)}
        >
          <ChevronRight />
        </button>
        <span className="timer" aria-hidden="true">
          {still ? current + 1 : timecode(time)} <span>/</span>{' '}
          {still ? list.length : timecode(Math.ceil(duration))}
        </span>
      </div>
      <div className="timeline">
        <div className="segments">
          {list.map((s, i) => (
            <i key={s.id} style={{ flex: still ? 1 : s.duration }}>
              <b
                style={{
                  transform:
                    'scaleX(' +
                    (still ? Number(i <= current) : clamp((time - s.start) / s.duration)) +
                    ')',
                }}
              />
            </i>
          ))}
        </div>
        {still ? (
          <div className="still-index">{text.still}</div>
        ) : (
          <input
            type="range"
            min={0}
            max={duration}
            step=".01"
            value={time}
            aria-label={text.progress}
            aria-valuetext={timecode(time) + ' · ' + text.captions[shot.id]}
            onPointerDown={startScrub}
            onPointerMove={scrub}
            onPointerUp={endScrub}
            onPointerCancel={endScrub}
            onLostPointerCapture={endScrub}
            onChange={(e) => clock.jump(Math.min(e.currentTarget.valueAsNumber, duration - 0.01))}
          />
        )}
      </div>
      <button
        className="read"
        aria-label={text.transcript}
        title={text.transcript}
        onClick={() => {
          trackEvent('landing_story_transcript_opened', { shot: shot.id })
          read()
        }}
      >
        <BookOpen />
      </button>
      <button
        className="bypass"
        onClick={() => {
          trackEvent('landing_story_skipped', {
            shot: shot.id,
            time_sec: Math.round(time),
          })
          complete()
        }}
      >
        {text.skip}
        <ArrowRight />
      </button>
    </div>
  )
}

export function Story({ text, blocked, initial, paused, complete }: Props) {
  const portrait = useMatch('(max-aspect-ratio: 1/1)')
  const still = useStillMode()
  const [read, setRead] = useState(false)
  const startedRef = useRef(false)
  const milestonesRef = useRef(new Set<number>())
  const finishWithTracking = useRef(complete)
  finishWithTracking.current = complete
  const clock = useClock({
    portrait,
    still,
    blocked: blocked || read,
    complete: () => {
      trackEvent('landing_story_completed', { mode: still ? 'still' : 'video' })
      finishWithTracking.current()
    },
    initial,
    paused,
  })
  useEffect(() => {
    if (!startedRef.current) {
      startedRef.current = true
      trackEvent('landing_story_started', { mode: still ? 'still' : 'video' })
    }
  }, [still])
  useEffect(() => {
    const ratio = duration > 0 ? clock.time / duration : 0
    for (const mark of [25, 50, 75, 100]) {
      if (ratio * 100 >= mark && !milestonesRef.current.has(mark)) {
        milestonesRef.current.add(mark)
        trackEvent('landing_story_milestone', { percent: mark, shot: clock.shot.id })
      }
    }
  }, [clock.time, clock.shot.id])
  const { jump, move, toggle } = clock
  const show = still ? stills : cuts
  const inStore = clock.time >= boutique
  useEffect(() => {
    if (blocked || read) return
    function press(e: KeyboardEvent) {
      if (e.altKey || e.ctrlKey || e.metaKey) return
      if (e.key === 'Escape') complete()
      else if (e.target instanceof HTMLInputElement) return
      else if (e.key === 'ArrowRight') move(1)
      else if (e.key === 'ArrowLeft') move(-1)
      else if (e.key === ' ' && !(e.target instanceof HTMLButtonElement)) {
        if (still) move(1)
        else toggle()
      } else return
      e.preventDefault()
    }
    document.addEventListener('keydown', press)
    return () => document.removeEventListener('keydown', press)
  }, [move, toggle, complete, blocked, read, still])

  // A development-only hook for frame-accurate review exports.
  useEffect(() => {
    if (
      !(import.meta.env.DEV || import.meta.env.MODE === 'review') ||
      !location.search.includes('review')
    )
      return
    const seek = (e: Event) => jump((e as CustomEvent<number>).detail)
    window.addEventListener('review-time', seek)
    return () => window.removeEventListener('review-time', seek)
  }, [jump])

  return (
    <main
      ref={clock.stage}
      className={
        'film' +
        (clock.shot.id === 'reveal' && clock.local > (portrait ? 1.3 : 2.2) ? ' arriving' : '')
      }
      aria-label={text.title}
      data-clock={clock.time.toFixed(4)}
      data-paused={clock.stopped || still}
    >
      <Stage clock={clock} still={still} portrait={portrait} text={text} />
      {clock.needsPlay && !still && (
        <button className="start-story" onClick={toggle}>
          <Play fill="currentColor" />
          {text.playStory}
        </button>
      )}
      <span className="sr-only" aria-live="polite" aria-atomic="true">
        {text.captions[clock.shot.id]}
      </span>
      {clock.loading && (
        <div className="loading" role="status">
          {text.loading}…
        </div>
      )}
      <Controls
        clock={clock}
        text={text}
        still={still}
        complete={complete}
        read={() => setRead(true)}
      />
      {read && (
        <Dialog title={text.transcript} text={text} close={() => setRead(false)}>
          <div className="chapters">
            <button
              aria-current={!inStore}
              onClick={() => {
                clock.go('chair')
                setRead(false)
              }}
            >
              {text.home}
            </button>
            <button
              aria-current={inStore}
              onClick={() => {
                clock.go(still ? 'duplicate' : 'call')
                setRead(false)
              }}
            >
              {text.boutique}
            </button>
          </div>
          <ol aria-label={text.jump} className="transcript">
            {cuts.map((s) => (
              <li key={s.id}>
                {show.includes(s) ? (
                  <button
                    onClick={() => {
                      clock.go(s.id)
                      setRead(false)
                    }}
                    aria-current={s === clock.shot}
                  >
                    <small>{still ? '→' : timecode(s.start)}</small>
                    {text.captions[s.id]}
                  </button>
                ) : (
                  <span>{text.captions[s.id]}</span>
                )}
              </li>
            ))}
          </ol>
        </Dialog>
      )}
    </main>
  )
}
