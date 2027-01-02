import { Gesture, swipes } from './Gesture.tsx'
import {
  ArrowUpRight,
  Camera,
  Check,
  ChevronLeft,
  Diamond,
  Phone as CallIcon,
  PhoneOff,
  ScanLine,
  Sparkles,
} from 'lucide-react'
import type { CSSProperties } from 'react'
import { art, clamp, ease, pop, startOf, weights, type Shot } from '../story/model.ts'
import type { Copy } from '../story/language.ts'
import looks from '../story/looks.json'
import './phone.css'

const pieces = ['shirt', 'navy', 'loafers', 'trench', 'black', 'camel', 'knit', 'jeans', 'sneakers']
const colors = ['#F8F2E4', '#C89C70', '#293247', '#613823']
type Props = { t: number; text: Copy }
const enter = (k: number, d = 6): CSSProperties => ({
  opacity: clamp(k),
  transform: 'translateY(' + (1 - k) * d + 'cqw)',
})

export function Piece({ name }: { name: string }) {
  const index = pieces.indexOf(name)
  return (
    <span
      className="garment"
      data-item={name}
      style={{ backgroundPosition: (index % 3) * 50 + '% ' + Math.floor(index / 3) * 50 + '%' }}
    />
  )
}

function Cost({ action, amount, saving = 0 }: { action: string; amount: string; saving?: number }) {
  return (
    <div className="cost" style={{ transform: 'scale(' + (1 - saving * 0.052) + ')' }}>
      <Sparkles />
      {action}
      <small>
        <Diamond />
        {amount}
      </small>
    </div>
  )
}

function Clean({ text, t }: Props) {
  const clean = ease(t, 0.8, 1.64)
  const ready = ease(t, 1.54, 1.95)
  const done = ease(t, 2.52, 2.92)
  return (
    <div className="screen-page clean">
      <div className="clean-well">
        <div className="capture" style={{ opacity: 1 - clean }} />
        <div
          className="clean-shirt"
          style={{ opacity: clean, transform: 'scale(' + (1.07 - 0.07 * clean) + ')' }}
        >
          <Piece name="shirt" />
        </div>
        <div
          className="polish"
          style={{ top: -42 + 150 * clean + '%', opacity: Math.sin(clean * Math.PI) }}
        />
      </div>
      <div className="metadata" style={enter(ready)}>
        <h2>{text.item}</h2>
        <div className="tags">
          <span>{text.cotton}</span>
          <span>{text.stripe}</span>
          <div>
            {[colors[0], colors[2]].map((c) => (
              <i key={c} style={{ background: c }} />
            ))}
          </div>
        </div>
      </div>
      <div className="studio-foot">
        <div style={{ opacity: 1 - ease(t, 2.36, 2.57) }}>
          <Cost
            action={text.studio}
            amount={text.one}
            saving={Math.sin(Math.PI * ease(t, 0.43, 0.91))}
          />
        </div>
        <div className="saved" style={enter(done)}>
          <Check />
          {text.saved}
        </div>
      </div>
    </div>
  )
}

function Suggest({ text, t }: Props) {
  const start = ease(t, 0.74, 1.27)
  const end = ease(t, 1.86, 2.32)
  const library = ['shirt', 'trench', 'navy', 'loafers', 'knit', 'jeans']
  return (
    <div className="screen-page suggest">
      <div className="suggest-title">
        <h2 style={enter(1 - ease(t, 0.74, 0.99), -4)}>{text.closet}</h2>
        <h2 style={enter(ease(t, 0.99, 1.27), 4)}>{text.suggest}</h2>
      </div>
      <div className="outfit-grid">
        {library.map((name, i) => {
          const selected = i < 4
          const a = pop(t, i * 0.055, 0.37)
          const choose = ease(t, 0.85 + i * 0.096, 1.56 + i * 0.096)
          const row = Math.floor(i / 2)
          return (
            <div
              key={name}
              className="print"
              style={{
                opacity: clamp(a) * (selected ? 1 : 1 - start),
                transform:
                  'translateY(' +
                  (28 * (1 - a) + (selected ? (row ? 39 : 27) * choose : 42 * start)) +
                  '%) scale(' +
                  (1 + (selected ? 0.04 * choose : 0)) +
                  ')',
              }}
            >
              <Piece name={name} />
              <span className="approval" style={enter(selected ? choose : 0, 2)}>
                <Check />
              </span>
            </div>
          )
        })}
      </div>
      <div className="suggest-bottom">
        <div style={enter(1 - start)}>
          <span className="micro">{text.palette}</span>
          <div className="ribbon" style={{ transform: 'scaleX(' + ease(t, 0.1, 0.71) + ')' }}>
            {colors.slice(0, 4).map((c, i) => (
              <i key={c} style={{ background: c, flex: [3, 4, 5, 2][i] }} />
            ))}
          </div>
        </div>
        <div style={enter(end)}>
          <Cost
            action={text.preview}
            amount={text.two}
            saving={Math.sin(ease(t, 2.46, 2.84) * Math.PI)}
          />
        </div>
      </div>
    </div>
  )
}

export function Factors({
  text,
  t,
  withWeights = false,
  look = looks.ela,
}: Props & { withWeights?: boolean; look?: typeof looks.ela }) {
  return (
    <div className="factors">
      {(Object.keys(look.factors) as (keyof typeof weights)[]).map((name, i) => {
        const value = look.factors[name]
        const slide = ease(t, 0.76 + 0.115 * i, 1.48 + 0.115 * i)
        return (
          <div
            className="factor"
            key={name}
            style={{ opacity: ease(t, 0.6 + 0.115 * i, 1 + 0.115 * i) }}
          >
            <span>{text.factors[name]}</span>
            {withWeights && <small>{weights[name]}%</small>}
            <span className="track">
              <i style={{ transform: 'scaleX(' + (value * slide) / 100 + ')' }} />
            </span>
            <b>{Math.round(value * slide)}</b>
          </div>
        )
      })}
    </div>
  )
}

function Mannequin({
  text,
  t,
  score = false,
  still = false,
}: Props & { score?: boolean; still?: boolean }) {
  const view = score ? 0 : swipes.reduce((x, s) => x + ease(t, s, s + 0.43), 0)
  const index = Math.round(view) % 4
  const expanded = score ? ease(t, 0.13, 0.77) : 0
  const n = score ? Math.round(looks.ela.score * (1 - (1 - ease(t, 0.27, 1.54)) ** 2)) : 0
  return (
    <div className="screen-page look" data-view={index}>
      <div
        className="studio-window"
        style={{
          width: 87 - 58 * expanded + '%',
          height: 82 - 60 * expanded + '%',
          transform: 'translateY(' + (-1 + expanded) * -6 * (1 - ease(t, 0, 0.51)) + 'cqw)',
          opacity: score ? 1 : ease(t, 0, 0.41),
        }}
      >
        {(score ? [0] : [0, 1, 2, 3, 4]).map((i) => (
          <div className="turn" key={i} style={{ transform: 'translateX(' + (i - view) * 100 + '%)' }}>
            <img alt="" src={art('look-' + (i % 4))} />
          </div>
        ))}
      </div>
      <div className="views" style={{ opacity: 1 - expanded }}>
        <div>
          {text.views.map((v, i) => (
            <i key={v} className={i === index ? 'chosen' : ''} />
          ))}
        </div>
        <span className="micro">
          {text.views[index]} {still ? '' : '· ' + (index + 1) + ' / 4'}
        </span>
      </div>
      {score && (
        <>
          <div className="score-total" style={enter(expanded, 3)}>
            <span className="micro">{text.fit}</span>
            <div>
              <strong>{n}</strong>
              <small>/100</small>
            </div>
          </div>
          <Factors text={text} t={t} />
          <p className="note" style={enter(ease(t, 1.93, 2.42), 3)}>
            {text.note}
          </p>
        </>
      )}
    </div>
  )
}

function Ring({ text, t }: Props) {
  const picked = ease(t, 1.8, 2.13)
  const connected = picked > 0.5
  return (
    <div className="ring-screen" style={enter(ease(t, 0, 0.29), -8)}>
      <div className="portrait">
        {[0, 0.43, 0.85].map((phase) => {
          const k = ((t + phase) % 1.33) / 1.33
          return (
            <div
              key={phase}
              style={{ transform: 'scale(' + (1 + k * 0.6) + ')', opacity: (1 - k) * (1 - picked) }}
            />
          )
        })}
        <img alt="" src={art('su')} />
      </div>
      <h2>Su</h2>
      <p>{connected ? text.accept : text.call}</p>
      <div className="pickup">
        <div style={{ opacity: 1 - picked }}>
          <b>
            <PhoneOff />
          </b>
          {text.decline}
        </div>
        <div style={{ transform: 'translateX(' + -74 * picked + '%)' }}>
          <b
            className={connected ? 'connected' : ''}
            style={{ transform: 'scale(' + (1 - 0.1 * Math.sin(Math.PI * picked)) + ')' }}
          >
            {connected ? <PhoneOff /> : <CallIcon />}
          </b>
          <span style={{ opacity: Math.abs(2 * picked - 1) }}>
            {connected ? text.hangUp : text.pickUp}
          </span>
        </div>
      </div>
    </div>
  )
}

export function Duplicate({ text, t }: Props) {
  return (
    <div className="screen-page verdict">
      <div className="verdict-well">
        <Piece name="black" />
      </div>
      <div className="advice" style={enter(ease(t, 0.18, 0.62))}>
        <span className="micro">
          <Sparkles />
          {text.ai}
        </span>
        <h2>{text.verdict}</h2>
        <p>{text.twoBlack}</p>
      </div>
      <div className="owned">
        <span className="micro" style={enter(ease(t, 0.78, 1.06))}>
          {text.owned}
        </span>
        <div>
          {[0, 1].map((i) => (
            <div className="print" key={i} style={enter(pop(t, 0.94 + i * 0.29))}>
              <i style={{ backgroundPosition: i ? '100% 0' : '0 0' }} />
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}

export function Swap({ text, t }: Props) {
  const focus = ease(t, 0.22, 1.12)
  const result = ease(t, 1.48, 1.89)
  const tabs = ease(t, 2.17, 2.61)
  return (
    <div className="screen-page swap">
      <div className="rescan" style={{ opacity: 1 - result }}>
        <div className="scan-frame">
          <img src={art('rail')} alt="" style={{ transform: 'translateX(' + -28 * focus + '%)' }} />
          <ScanLine className="aim" style={{ opacity: 0.85 - result * 0.85 }} />
          <div className="shutter" style={{ opacity: 0.92 * Math.sin(ease(t, 1.2, 1.49) * Math.PI) }} />
        </div>
        <Camera />
        <h2>{text.camel}</h2>
      </div>
      <div className="result" style={enter(result)}>
        <div className="choice">
          <div>
            <Piece name="camel" />
          </div>
          <div>
            <span className="micro">
              <Sparkles />
              {text.ai}
            </span>
            <h2>{text.try}</h2>
          </div>
        </div>
        <div className="tabs">
          <span>{text.ai}</span>
          <span>{text.algorithm}</span>
          <i style={{ transform: 'translateX(' + tabs * 100 + '%)' }} />
        </div>
        <div className="matches">
          {looks.su.map((outfit, i) => (
            <div key={outfit.items.join()} style={enter(pop(t, 2.43 + 0.23 * i))}>
              {outfit.items.slice(0, 3).map((item) => (
                <Piece key={item} name={item} />
              ))}
              {i === 0 && (
                <strong style={{ opacity: ease(t, 3.14, 3.67) }}>
                  {outfit.score}
                  <small>/100</small>
                </strong>
              )}
            </div>
          ))}
        </div>
        <span className="micro outfit-label" style={{ opacity: ease(t, 3, 3.52) }}>
          {text.outfits}
          <ArrowUpRight />
        </span>
      </div>
    </div>
  )
}

export function Phone({ id, t, text, still }: Props & { id: Shot; still: boolean }) {
  const su = id === 'duplicate' || id === 'swap'
  const person = su ? 'su' : 'ela'
  const open = ['studio', 'suggest', 'duplicate'].includes(id) && !still ? 1 - ease(t, 0, 0.52) : 0
  const ring =
    id === 'ring' && !still ? Math.sin(t * 56) * Math.sin(t * 4) ** 2 * (1 - ease(t, 1.7, 2)) : 0
  const dock = id === 'studio' ? ease(t, 3.16, 3.61) : 0
  // Let the arm settle very slightly without moving the type during a read.
  // The phase is continuous across all adjacent inserts from the same POV.
  const phase = t + startOf(id)
  const breath = still ? 0 : Math.sin(phase * 2.65) * 0.32 + Math.sin(phase * 1.64) * 0.19
  const wobble = open * (su ? -6 : 5) + ring * 1.05 - dock * 5 + breath * 0.36
  return (
    <div className={'insert ' + person}>
      <img
        className="defocus"
        style={{ transform: 'scale(' + (1.015 + breath * 0.006) + ')' }}
        src={art(person + '-view')}
        alt=""
      />
      <div
        className="device"
        style={{
          transform:
            'perspective(1500px) translate(-50%,-50%) translateY(' +
            (open * 3.5 + dock * 4 + breath) +
            '%) rotateZ(' +
            wobble +
            'deg) rotateY(' +
            open * 8 +
            'deg)',
        }}
      >
        <img className="hand" src={art(person + '-grip')} alt="" />
        <div className="glass">
          <div className="mast">
            <ChevronLeft />
            <span>Ruella</span>
            <small>{text.demo}</small>
          </div>
          {id === 'studio' && <Clean text={text} t={t} />}
          {id === 'suggest' && <Suggest text={text} t={t} />}
          {id === 'mannequin' && <Mannequin text={text} t={t} still={still} />}
          {id === 'score' && <Mannequin text={text} t={t} score />}
          {id === 'ring' && (
            <>
              <Mannequin text={text} t={5} score />
              <Ring text={text} t={t} />
            </>
          )}
          {id === 'duplicate' && <Duplicate text={text} t={t} />}
          {id === 'swap' && <Swap text={text} t={t} />}
        </div>
        {!still && <Gesture id={id} t={t} />}
      </div>
    </div>
  )
}
