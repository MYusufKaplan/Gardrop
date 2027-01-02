import { useState, type ReactNode, type RefObject } from 'react'
import { Check, ChevronLeft, ChevronRight, Maximize2, X } from 'lucide-react'
import { Duplicate, Factors, Piece, Swap } from './stage/Phone.tsx'
import looks from './story/looks.json'
import type { Copy, Locale } from './story/language.ts'
import { Header, Modal } from './ui.tsx'
import { Remark } from './Moments.tsx'
import { useMatch } from './story/useClock.ts'
import { trackEvent } from './analytics.ts'
import './feature.css'

export interface ShopProps {
  text: Copy
  language: Locale
  toggle: () => void
  zone: number
  open: (index: number) => void
  get: () => void
  replay: (time?: number) => void
}

function Gallery({ text, language, zone }: Pick<ShopProps, 'text' | 'language' | 'zone'>) {
  const [index, select] = useState(0)
  const [large, enlarge] = useState(false)
  const pages = zone === 0 ? [0, 1] : [2, 3, 4]
  const slide = pages[index]
  const label = text.gallery[slide]
  const image = ['closet', 'lookbook', 'check'][slide]
  const move = (step: number) => {
    const next = (index + pages.length + step) % pages.length
    select(next)
    trackEvent('landing_gallery_interacted', {
      action: step > 0 ? 'next' : 'prev',
      slide: pages[next],
    })
  }
  const gallery = (expanded: boolean) => (
    <div className="gallery">
      <div className="example-bar">
        <span aria-live="polite">{label}</span>
        <button onClick={() => move(-1)} aria-label={text.prevExample}>
          <ChevronLeft />
        </button>
        <button onClick={() => move(1)} aria-label={text.nextExample}>
          <ChevronRight />
        </button>
        <button
          className={expanded ? '' : 'magnify'}
          onClick={() => {
            if (!expanded) {
              trackEvent('landing_gallery_interacted', { action: 'enlarge', slide })
            }
            enlarge(!expanded)
          }}
          aria-label={expanded ? text.close : text.enlarge}
        >
          {expanded ? <X /> : <Maximize2 />}
        </button>
      </div>
      <div className="example" key={slide}>
        {image ? (
          <img
            src={'/_l/examples/' + image + '-' + language + '.webp'}
            width="720"
            height="1572"
            alt={text.galleryAlt[slide]}
          />
        ) : (
          <div className="glass">
            <div className="mast">
              <span>Ruella</span>
              <small>{text.demo}</small>
            </div>
            {slide === 3 ? <Duplicate text={text} t={3.8} /> : <Swap text={text} t={4.8} />}
          </div>
        )}
      </div>
    </div>
  )
  return (
    <>
      {gallery(false)}
      {large && (
        <Modal className="expanded" label={label} close={() => enlarge(false)}>
          {gallery(true)}
        </Modal>
      )}
    </>
  )
}

function Scoring({ text }: { text: Copy }) {
  const [index, select] = useState(0)
  const look = looks.su[index]
  return (
    <div className="bench docket">
      <div className="sample-total" aria-live="polite">
        {text.fit}
        <strong>
          {look.score}
          <small>/100</small>
        </strong>
      </div>
      <div className="outfit-sample">
        {look.items.map((name) => (
          <Piece key={name} name={name} />
        ))}
      </div>
      <div className="options" role="group" aria-label={text.sample}>
        {text.variants.map((name, i) => (
          <button
            key={i}
            onClick={() => {
              select(i)
              trackEvent('landing_scoring_variant_selected', {
                variant: i,
                score: looks.su[i]?.score ?? 0,
              })
            }}
            aria-pressed={index === i}
          >
            {name}
          </button>
        ))}
      </div>
      <Factors t={3} text={text} look={look} withWeights />
      <p>{text.scoreHelp}</p>
    </div>
  )
}

function Plans({ text }: { text: Copy }) {
  return (
    <div className="plans docket">
      {text.benefits.map((group, i) => (
        <div key={i}>
          <h3>{i ? 'Ruella Plus' : text.free}</h3>
          <ul>
            {group.map((item) => (
              <li key={item}>
                <Check />
                {item}
              </li>
            ))}
          </ul>
        </div>
      ))}
      <p>{text.credits}</p>
    </div>
  )
}

export function Feature({
  text,
  language,
  toggle,
  zone,
  open,
  get,
  frame,
  motionControl,
}: ShopProps & { frame: RefObject<HTMLDivElement | null>; motionControl: ReactNode }) {
  const location = [text.add, text.rail, text.bench, text.checkout][zone]
  const title = [text.addTitle, text.railTitle, text.scoreTitle, text.planTitle][zone]
  const body = [text.addText, text.railText, text.scoreText, text.planText][zone]
  const back = () => open(-1)
  const touch = useMatch('(hover: none)')
  return (
    <Modal label={location} className="feature" close={back}>
      <Header text={text} language={language} toggle={toggle} get={get} back={back} />
      <div className="spread" data-zone={zone}>
        <div className="explanation">
          <span>{location}</span>
          <h2>
            {title[0]} <em>{title[1]}</em>
          </h2>
          <p>{body}</p>
          {zone === 1 && <small>{text.fitNote}</small>}
        </div>
        <nav className="stops" aria-label={text.mapTitle}>
          {text.stops.map((name, i) => (
            <button key={i} aria-current={zone === i ? 'page' : undefined} onClick={() => open(i)}>
              {name}
            </button>
          ))}
        </nav>
        <div className="closeup" aria-hidden="true">
          <div ref={frame} />
        </div>
        {motionControl}
        {touch && <Remark text={text} zone={zone} touch />}
        <div className="proof" key={zone}>
          {zone < 2 && <Gallery text={text} language={language} zone={zone} />}
          {zone === 2 && <Scoring text={text} />}
          {zone === 3 && <Plans text={text} />}
        </div>
      </div>
    </Modal>
  )
}
