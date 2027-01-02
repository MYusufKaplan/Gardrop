import { useCallback, useEffect, useState } from 'react'
import { createRoot } from 'react-dom/client'
import { Atelier, routes } from './Atelier.tsx'
import { Story } from './Story.tsx'
import { Download, Header } from './ui.tsx'
import { copy, type Locale } from './story/language.ts'
import { clamp, duration } from './story/model.ts'
import { trackEvent, trackPageView } from './analytics.ts'
import './base.css'

const seenKey = 'ruella.seenIntro.v1'
const languageKey = 'ruella.language'
const session = new Map<string, string>()
function read(key: string) {
  try {
    return session.get(key) ?? localStorage.getItem(key)
  } catch {
    return session.get(key)
  }
}
function remember(key: string, value: string) {
  session.set(key, value)
  try {
    localStorage.setItem(key, value)
  } catch {
    /* session memory still works */
  }
}
function language(): Locale {
  const explicit = new URLSearchParams(location.search).get('lang') ?? read(languageKey)
  if (explicit === 'en' || explicit === 'tr') return explicit
  return navigator.language.toLowerCase().startsWith('tr') ? 'tr' : 'en'
}

function destination() {
  const query = new URLSearchParams(location.search)
  const at = query.get('t') ?? query.get('from')
  const timed = at !== null && at.trim() !== '' && Number.isFinite(+at)
  const path = location.pathname.replace(/\/$/, '') || '/'
  return {
    film: path === '/story' || (path === '/' && !history.state?.overview && !read(seenKey)),
    zone: routes.indexOf(path),
    download: path === '/download',
    at: timed ? clamp(+at, 0, duration - 0.01) : 0,
    paused: timed && query.has('t'),
  }
}
function App() {
  const [lang, setLang] = useState(language)
  const [screen, setScreen] = useState(destination)
  const [download, setDownload] = useState(false)
  const text = copy[lang]
  const finish = useCallback(() => {
    remember(seenKey, '1')
    history.replaceState({ overview: true }, '', '/')
    setScreen(destination())
  }, [])
  const navigate = (to: string, replace = false) => {
    if (replace) history.replaceState(to === '/' ? { overview: true } : history.state, '', to)
    else history.pushState({ fromOverview: true }, '', to)
    setScreen(destination())
  }
  // A zone entered from the map should close like a Back action. A shared
  // deep link has no in-app parent, so replace it with the store overview.
  const overview = () => {
    if (history.state?.fromOverview) history.back()
    else navigate('/', true)
  }
  useEffect(() => {
    const update = () => {
      setScreen(destination())
      setDownload(false)
    }
    window.addEventListener('popstate', update)
    return () => window.removeEventListener('popstate', update)
  }, [])
  useEffect(() => {
    document.documentElement.lang = lang
    const nextTitle = screen.film ? text.title + ' · Ruella' : text.mapTitle + ' · Ruella'
    document.title = nextTitle
    trackPageView(location.pathname || '/', nextTitle, lang)
    if (!screen.film && screen.zone < 0 && !screen.download) {
      trackEvent('landing_boutique_viewed', { language: lang }, { locale: lang })
    }
  }, [lang, screen.film, screen.zone, screen.download, text])
  const toggle = () => {
    const next = lang === 'en' ? 'tr' : 'en'
    remember(languageKey, next)
    setLang(next)
    trackEvent('landing_language_toggled', { from: lang, to: next }, { locale: next })
    const url = new URL(location.href)
    if (url.searchParams.has('lang')) {
      url.searchParams.set('lang', next)
      history.replaceState(history.state, '', url)
    }
  }
  const get = () => {
    trackEvent(
      'landing_download_opened',
      { source: screen.film ? 'story' : screen.zone >= 0 ? routes[screen.zone] : 'atelier' },
      { locale: lang },
    )
    if (screen.film) setDownload(true)
    else if (screen.zone >= 0) {
      history.replaceState(history.state, '', '/download')
      setScreen(destination())
    } else navigate('/download')
  }
  const close = () => {
    if (screen.download) overview()
    else setDownload(false)
  }
  return (
    <div className={screen.film ? 'watching' : 'visiting'}>
      <Header text={text} language={lang} toggle={toggle} get={get} />
      {screen.film ? (
        <Story
          text={text}
          blocked={download}
          initial={screen.at}
          paused={screen.paused}
          complete={finish}
        />
      ) : (
        <Atelier
          text={text}
          language={lang}
          toggle={toggle}
          blocked={screen.download}
          get={get}
          zone={screen.zone}
          replay={(time) => {
            trackEvent('landing_story_replayed', { from_sec: time ?? 0 }, { locale: lang })
            navigate('/story' + (time === undefined ? '' : '?from=' + time), true)
          }}
          open={(i) => (i < 0 ? overview() : navigate(routes[i], screen.zone >= 0))}
        />
      )}
      {(download || screen.download) && <Download text={text} language={lang} close={close} />}
    </div>
  )
}
if (
  (import.meta.env.DEV || import.meta.env.MODE === 'review') &&
  location.search.includes('review')
) {
  document.documentElement.classList.add('review')
}
createRoot(document.getElementById('root')!).render(<App />)
