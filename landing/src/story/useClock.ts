import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import {
  clipFor,
  cuts,
  cutAt,
  duration,
  sample,
  startOf,
  stepAt,
  stillAt,
  type Shot,
} from './model.ts'
import { prepare, releaseExcept } from '../stage/media.ts'

export function useMatch(query: string) {
  const [match, setMatch] = useState(() => matchMedia(query).matches)
  useEffect(() => {
    const mq = matchMedia(query)
    const update = () => setMatch(mq.matches)
    update()
    mq.addEventListener('change', update)
    return () => mq.removeEventListener('change', update)
  }, [query])
  return match
}

export function useStillMode() {
  const reduce = useMatch('(prefers-reduced-motion: reduce)')
  const connection = (navigator as Navigator & { connection?: { saveData?: boolean } }).connection
  return reduce || !!connection?.saveData
}

interface ClockOptions {
  initial: number
  portrait: boolean
  still: boolean
  blocked: boolean
  complete: () => void
  paused: boolean
}
export function useClock({ initial, still, portrait, blocked, complete, paused }: ClockOptions) {
  const [time, setTime] = useState(() => (still ? stillAt(initial) : initial))
  const [stopped, setStopped] = useState(paused)
  const [needsPlay, setNeedsPlay] = useState(false)
  const askedToPlay = useRef(false)
  const [hidden, setHidden] = useState(document.hidden)
  type Media = Awaited<ReturnType<typeof prepare>>
  const [cache, setCache] = useState<Record<string, Media>>({})
  const [slow, setSlow] = useState(false)
  const stage = useRef<HTMLDivElement>(null)
  const wasStill = useRef(still)
  const position = useRef(time)
  const current = cutAt(time)
  const key = current.id + portrait + still
  const ready = cache[key]
  const waiting = !ready
  const active = !hidden && !stopped && !blocked && !still && !waiting
  const jump = useCallback(
    (seconds: number) => {
      if (seconds >= duration) {
        complete()
        return
      }
      position.current = Math.max(seconds, 0)
      setTime(position.current)
    },
    [complete],
  )
  const move = useCallback((by: 1 | -1) => jump(stepAt(position.current, by, still)), [jump, still])
  const go = (id: Shot) => jump(still ? sample(id) : startOf(id))
  const toggle = useCallback(() => {
    setNeedsPlay(false)
    setStopped((v) => !v)
  }, [])
  // Some browsers require a user gesture even for muted, inline clips.
  // Offer it once. If unavailable after a tap, keep the still fallback.
  const requestPlay = useCallback(() => {
    if (askedToPlay.current) return false
    askedToPlay.current = true
    setStopped(true)
    setNeedsPlay(true)
    return true
  }, [])

  useLayoutEffect(() => {
    if (wasStill.current !== still) {
      setNeedsPlay(false)
      if (still) jump(stillAt(position.current))
      else setStopped(true)
      wasStill.current = still
    }
  }, [jump, still])
  useEffect(() => {
    const elem = stage.current
    let inside = true
    const check = () => setHidden(document.hidden || !inside)
    document.addEventListener('visibilitychange', check)
    const io = new IntersectionObserver(([entry]) => {
      inside = entry.isIntersecting
      check()
    })
    if (elem) io.observe(elem)
    return () => {
      document.removeEventListener('visibilitychange', check)
      io.disconnect()
      releaseExcept()
    }
  }, [])

  useLayoutEffect(() => {
    let live = true
    let queued = false
    const next = cuts[current.index + 1]?.id
    // Keep the prepared result as well as its media. A warm cut can mount
    // the first video frame immediately, without flashing its still poster.
    setCache((prev) => (prev[key] ? { [key]: prev[key] } : {}))
    setSlow(false)
    const notice = setTimeout(() => setSlow(true), current.index === 0 ? 1400 : 520)
    const finish = (result: Media) => {
      if (!live) return
      clearTimeout(notice)
      clearTimeout(timeout)
      setCache((prev) => ({ ...prev, [key]: result }))
      if (still || !next || queued) return
      queued = true
      void prepare(next, portrait, false).then((media) => {
        if (live) setCache((prev) => ({ ...prev, [next + portrait + still]: media }))
      })
    }
    // A bad movie or flaky connection must never lock the controls.
    const timeout = setTimeout(() => finish({ playable: false, available: true }), 3800)
    releaseExcept(
      still ? null : clipFor(current.id, portrait),
      !still && next ? clipFor(next, portrait) : null,
    )
    void prepare(current.id, portrait, still).then(finish)
    return () => {
      live = false
      clearTimeout(notice)
      clearTimeout(timeout)
    }
  }, [key, current, portrait, still])

  useEffect(() => {
    if (!active) return
    let last = performance.now()
    let raf = 0
    const tick = (now: number) => {
      // Discard a long blocked frame instead of skipping the next line.
      const delta = Math.max(0, Math.min(80, now - last)) / 1000
      last = now
      const next = Math.min(current.end, position.current + delta)
      jump(next)
      if (next < current.end) raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(raf)
  }, [active, current, jump])

  return {
    stage,
    time,
    shot: current,
    local: time - current.start,
    active,
    stopped,
    needsPlay,
    requestPlay,
    ready: !waiting,
    playable: ready?.playable ?? false,
    loading: waiting && slow,
    available: ready?.available ?? true,
    jump,
    move,
    go,
    toggle,
  }
}
export type Clock = ReturnType<typeof useClock>
