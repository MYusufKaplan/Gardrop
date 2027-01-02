declare global {
  interface Window {
    __RUELLA_GA_ID__?: string
    gtag?: (...args: unknown[]) => void
  }
}

export interface UtmAttribution {
  utm_source?: string
  utm_medium?: string
  utm_campaign?: string
  utm_content?: string
  utm_term?: string
  referrer?: string
}

export interface PublicEventPayload {
  eventName: string
  category: string
  anonId: string
  sessionId: string
  platform: 'landing'
  locale: string
  screen: string
  props: Record<string, string | number | boolean>
  utmSource: string
  utmMedium: string
  utmCampaign: string
  referrer: string
  createdAt: string
}

const anonKey = 'ruella.anonId.v1'
const sessionKey = 'ruella.sessionId.v1'
const utmKey = 'ruella.utm.v1'
const memStore = new Map<string, string>()

let queue: PublicEventPayload[] = []
let flushTimer: number | undefined
let listenersAttached = false
let cachedUtm: UtmAttribution | null = null

function safeGet(kind: 'local' | 'session', key: string): string | null {
  try {
    const store = kind === 'local' ? globalThis.localStorage : globalThis.sessionStorage
    return store?.getItem(key) ?? memStore.get(key) ?? null
  } catch {
    return memStore.get(key) ?? null
  }
}

function safeSet(kind: 'local' | 'session', key: string, value: string): void {
  memStore.set(key, value)
  try {
    const store = kind === 'local' ? globalThis.localStorage : globalThis.sessionStorage
    store?.setItem(key, value)
  } catch {
    /* storage blocked; memory fallback active */
  }
}

function makeId(): string {
  try {
    if (globalThis.crypto && typeof globalThis.crypto.randomUUID === 'function') {
      return globalThis.crypto.randomUUID()
    }
  } catch {
    /* fallback below */
  }
  return Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 10)
}

export function isTrackingAllowed(loc?: { hostname: string; search: string }): boolean {
  const target = loc ?? (typeof location !== 'undefined' ? location : undefined)
  if (!target) return false
  const host = target.hostname
  if (host === '127.0.0.1' || host === 'localhost') {
    return new URLSearchParams(target.search).get('debug_analytics') === '1'
  }
  return true
}

export function parseUtmFromSearch(search: string, referrer = ''): UtmAttribution {
  const params = new URLSearchParams(search)
  const out: UtmAttribution = {}
  for (const k of ['utm_source', 'utm_medium', 'utm_campaign', 'utm_content', 'utm_term'] as const) {
    const val = params.get(k)?.trim()
    if (val) out[k] = val.slice(0, 80).toLowerCase()
  }
  const ref = referrer.trim()
  if (ref) {
    try {
      const host = new URL(ref).hostname.toLowerCase()
      if (host && host !== 'ruella.app' && host !== 'www.ruella.app') {
        out.referrer = host.slice(0, 120)
      }
    } catch {
      out.referrer = ref.slice(0, 120)
    }
  }
  return out
}

function getAttribution(): UtmAttribution {
  if (cachedUtm) return cachedUtm
  const saved = safeGet('session', utmKey)
  if (saved) {
    try {
      cachedUtm = JSON.parse(saved) as UtmAttribution
      return cachedUtm
    } catch {
      /* ignore corrupt value */
    }
  }
  if (typeof location === 'undefined') return {}
  const parsed = parseUtmFromSearch(location.search, typeof document !== 'undefined' ? document.referrer : '')
  cachedUtm = parsed
  if (Object.keys(parsed).length > 0) {
    const serialized = JSON.stringify(parsed)
    safeSet('session', utmKey, serialized)
    try {
      document.cookie =
        'ruella_utm=' + encodeURIComponent(serialized) + '; Path=/; Max-Age=2592000; SameSite=Lax'
    } catch {
      /* cookie blocked */
    }
  }
  return parsed
}

function getAnonId(): string {
  let id = safeGet('local', anonKey)
  if (!id) {
    id = makeId()
    safeSet('local', anonKey, id)
  }
  return id
}

function getSessionId(): string {
  let id = safeGet('session', sessionKey)
  if (!id) {
    id = makeId()
    safeSet('session', sessionKey, id)
  }
  return id
}

export function buildEventPayload(
  eventName: string,
  props: Record<string, string | number | boolean> = {},
  meta?: {
    category?: string
    anonId?: string
    sessionId?: string
    locale?: string
    screen?: string
    utm?: UtmAttribution
    now?: Date
  },
): PublicEventPayload {
  const cleanProps: Record<string, string | number | boolean> = {}
  for (const [k, v] of Object.entries(props)) {
    const lk = k.trim().toLowerCase()
    if (!lk) continue
    if (typeof v === 'string') cleanProps[lk] = v.trim().slice(0, 160)
    else if (typeof v === 'number' || typeof v === 'boolean') cleanProps[lk] = v
  }
  const utm = meta?.utm ?? {}
  return {
    eventName: eventName.toLowerCase().trim(),
    category: (meta?.category ?? 'acquisition').toLowerCase(),
    anonId: meta?.anonId ?? '',
    sessionId: meta?.sessionId ?? '',
    platform: 'landing',
    locale: (meta?.locale ?? 'en').toLowerCase(),
    screen: meta?.screen ?? '',
    props: cleanProps,
    utmSource: utm.utm_source ?? '',
    utmMedium: utm.utm_medium ?? '',
    utmCampaign: utm.utm_campaign ?? '',
    referrer: utm.referrer ?? '',
    createdAt: (meta?.now ?? new Date()).toISOString(),
  }
}

export function flushEvents(): void {
  if (flushTimer !== undefined && typeof window !== 'undefined') {
    window.clearTimeout(flushTimer)
    flushTimer = undefined
  }
  if (queue.length === 0 || !isTrackingAllowed()) {
    queue = []
    return
  }
  const batch = queue.splice(0, 25)
  const body = JSON.stringify({ events: batch })
  try {
    if (typeof navigator !== 'undefined' && typeof navigator.sendBeacon === 'function') {
      const sent = navigator.sendBeacon(
        '/api/analytics/public',
        new Blob([body], { type: 'application/json' }),
      )
      if (sent) return
    }
    if (typeof fetch === 'function') {
      void fetch('/api/analytics/public', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body,
        keepalive: true,
      }).catch(() => {})
    }
  } catch {
    /* analytics never breaks UX */
  }
}

function ensureLifecycleListeners(): void {
  if (listenersAttached || typeof window === 'undefined') return
  listenersAttached = true
  window.addEventListener('pagehide', flushEvents)
  if (typeof document !== 'undefined') {
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') flushEvents()
    })
  }
}

function enqueue(payload: PublicEventPayload): void {
  queue.push(payload)
  if (queue.length >= 10) {
    flushEvents()
    return
  }
  if (flushTimer === undefined && typeof window !== 'undefined') {
    flushTimer = window.setTimeout(flushEvents, 5000)
  }
}

export function trackEvent(
  eventName: string,
  props: Record<string, string | number | boolean> = {},
  meta?: { category?: string; locale?: string; screen?: string },
): void {
  if (!isTrackingAllowed()) return
  ensureLifecycleListeners()
  const utm = getAttribution()
  const locale = meta?.locale ?? (typeof document !== 'undefined' ? document.documentElement.lang : 'en')
  const screen = meta?.screen ?? (typeof location !== 'undefined' ? location.pathname : '/')
  const payload = buildEventPayload(eventName, props, {
    category: meta?.category,
    anonId: getAnonId(),
    sessionId: getSessionId(),
    locale,
    screen,
    utm,
  })
  try {
    if (typeof window !== 'undefined' && typeof window.gtag === 'function') {
      window.gtag('event', payload.eventName, payload.props)
    }
  } catch {
    /* ignore gtag failure */
  }
  enqueue(payload)
}

export function trackPageView(path: string, title: string, locale: string): void {
  if (!isTrackingAllowed()) return
  ensureLifecycleListeners()
  const utm = getAttribution()
  try {
    if (typeof window !== 'undefined' && typeof window.gtag === 'function') {
      window.gtag('event', 'page_view', {
        page_path: path,
        page_title: title,
        language: locale,
      })
    }
  } catch {
    /* ignore gtag failure */
  }
  enqueue(
    buildEventPayload(
      'landing_page_view',
      { path, title, language: locale },
      {
        category: 'acquisition',
        anonId: getAnonId(),
        sessionId: getSessionId(),
        locale,
        screen: path,
        utm,
      },
    ),
  )
}
