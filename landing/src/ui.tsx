import { useLayoutEffect, useRef, type ReactNode } from 'react'
import { ArrowLeft, ArrowUpRight, UserRound, X } from 'lucide-react'
import type { Copy, Locale } from './story/language.ts'
import { trackEvent } from './analytics.ts'

const site = import.meta.env.DEV ? 'https://ruella.app' : ''
const appStore = 'https://apps.apple.com/app/id6853576351'

export function Welcome({ text, opacity = 1 }: { text: Copy; opacity?: number }) {
  return (
    <h1 className="welcome" style={{ opacity }}>
      {text.welcome[0]} <em>{text.welcome[1]}</em>
    </h1>
  )
}

export function Header({
  text,
  language,
  toggle,
  get,
  back,
}: {
  text: Copy
  language: Locale
  toggle: () => void
  get?: () => void
  back?: () => void
}) {
  return (
    <header className="bar">
      {back && (
        <button className="back" onClick={back} aria-label={text.close} title={text.mapTitle}>
          <ArrowLeft />
        </button>
      )}
      <span className="wordmark">Ruella</span>
      <button className="language" aria-label={text.switchLanguage} onClick={toggle}>
        <span className={language === 'en' ? 'on' : ''}>EN</span>
        <i />
        <span className={language === 'tr' ? 'on' : ''}>TR</span>
      </button>
      <div className="account">
        <a
          className="signin"
          href={site + '/login?lang=' + language}
          onClick={() => trackEvent('landing_cta_clicked', { target: 'login' }, { locale: language })}
        >
          <span>{text.login}</span>
        </a>
        <i />
        <a
          className="signup"
          href={site + '/login?mode=signup&lang=' + language}
          onClick={() =>
            trackEvent('landing_cta_clicked', { target: 'signup' }, { locale: language })
          }
        >
          {text.signup}
        </a>
        <a
          className="account-compact"
          href={site + '/login?lang=' + language}
          aria-label={text.login + ' / ' + text.signup}
          title={text.login + ' / ' + text.signup}
          onClick={() =>
            trackEvent('landing_cta_clicked', { target: 'login_compact' }, { locale: language })
          }
        >
          <UserRound />
        </a>
      </div>
      {get && (
        <button className="get" onClick={get}>
          {text.get} <ArrowUpRight />
        </button>
      )}
    </header>
  )
}

export function Modal({
  label,
  close,
  className,
  children,
}: {
  label: string
  close: () => void
  className?: string
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  useLayoutEffect(() => {
    const dialog = ref.current!
    dialog.showModal()
    // Announce the page label before reaching controls.
    if (className) dialog.focus({ preventScroll: true })
    return () => dialog.close()
  }, [className])
  return (
    <dialog
      ref={ref}
      onCancel={(e) => {
        // React also delivers a nested gallery's Escape to its parent.
        e.stopPropagation()
        e.preventDefault()
        close()
      }}
      onClick={(e) => {
        if (e.target === e.currentTarget) close()
      }}
      aria-label={label}
      className={className}
    >
      {children}
    </dialog>
  )
}

export function Dialog({
  title,
  close,
  text,
  children,
}: {
  title: string
  close: () => void
  text: Copy
  children: ReactNode
}) {
  return (
    <Modal label={title} close={close}>
      <section>
        <button className="close" aria-label={text.close} onClick={close}>
          <X />
        </button>
        <h2>{title}</h2>
        {children}
      </section>
    </Modal>
  )
}

export function Download({
  text,
  close,
  language,
}: {
  text: Copy
  close: () => void
  language: Locale
}) {
  return (
    <Dialog title={text.downloadTitle} close={close} text={text}>
      <div className="download">
        <img src="/_l/icon.png" alt="Ruella" width={72} height={72} />
        <p>{text.downloadText}</p>
        <a
          className="store-link"
          href={appStore}
          target="_blank"
          rel="noopener noreferrer"
          onClick={() =>
            trackEvent('landing_cta_clicked', { target: 'app_store' }, { locale: language })
          }
        >
          <img src={'/_l/app-store-' + language + '.svg'} alt={text.store} height="52" />
        </a>
        <a
          className="web-link"
          href={import.meta.env.VITE_WEB_APP_URL || site + '/app/'}
          onClick={() =>
            trackEvent('landing_cta_clicked', { target: 'web_app' }, { locale: language })
          }
        >
          {text.app}
          <ArrowUpRight />
        </a>
        <small>{text.soon}</small>
        <nav className="legal">
          <a href={site + '/privacy'}>{text.privacy}</a>
          <a href={site + '/terms'}>{text.terms}</a>
          <a href={site + '/delete-account'}>{text.deleteAccount}</a>
        </nav>
      </div>
    </Dialog>
  )
}
