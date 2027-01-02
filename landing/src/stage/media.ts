import { art, assetsFor, clipFor, type Shot } from '../story/model.ts'

// Keep decoded inserts and at most two movie elements. Safari in particular
// can exhaust hardware decoders if we mount an entire film at startup.
const pictures = new Map<string, Promise<boolean>>()
export function imageReady(name: string): Promise<boolean> {
  const cached = pictures.get(name)
  if (cached) return cached
  const img = new Image()
  img.decoding = 'async'
  img.src = art(name)
  const loaded = img.decode().then(
    () => true,
    () => {
      pictures.delete(name)
      return false
    },
  )
  pictures.set(name, loaded)
  return loaded
}

type Movie = { video: HTMLVideoElement; loaded: Promise<boolean>; release: () => void }
const movies = new Map<string, Movie>()
// WebKit grants a tap to an individual media element. Reuse those elements
// across cuts, releasing the old source and decoder before a new preload.
const idle: HTMLVideoElement[] = []
export function movieFor(name: string) {
  const cached = movies.get(name)
  if (cached) return cached
  const video = idle.shift() ?? document.createElement('video')
  video.muted = true
  video.defaultMuted = true
  video.playsInline = true
  video.preload = 'auto'
  video.disablePictureInPicture = true
  video.setAttribute('aria-hidden', 'true')
  let finish: (ok: boolean) => void
  const loaded = new Promise<boolean>((resolve) => {
    finish = resolve
  })
  const success = () => finish(true)
  const error = () => finish(false)
  video.addEventListener('loadeddata', success, { once: true })
  video.addEventListener('error', error, { once: true })
  video.src = art(name, 'mp4')
  function release() {
    video.removeEventListener('loadeddata', success)
    video.removeEventListener('error', error)
    finish(false)
    const played = video.played.length > 0
    video.pause()
    video.removeAttribute('src')
    video.load()
    if (played) idle.unshift(video)
    else idle.push(video)
  }
  const movie = { video, loaded, release }
  movies.set(name, movie)
  return movie
}

export function releaseExcept(...names: (string | null)[]) {
  for (const [name, { release }] of movies) {
    if (!names.includes(name)) {
      release()
      movies.delete(name)
    }
  }
  if (names.length === 0) idle.length = 0
}

export function prepare(id: Shot, portrait: boolean, still: boolean) {
  const names = assetsFor(id, portrait)
  const clip = clipFor(id, portrait)
  const posters = names.map(imageReady)
  const film = !still && clip ? movieFor(clip).loaded : Promise.resolve(false)
  return Promise.all([film, Promise.all(posters)]).then(([playable, images]) => ({
    playable,
    available: playable || images.every(Boolean),
  }))
}
