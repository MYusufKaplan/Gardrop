import test from 'node:test'
import assert from 'node:assert/strict'
import { buildEventPayload, isTrackingAllowed, parseUtmFromSearch } from '../src/analytics.ts'

test('parseUtmFromSearch extracts normalized UTM parameters and external referrer host', () => {
  const res = parseUtmFromSearch(
    '?utm_source=Instagram&utm_medium=Social&utm_campaign=Winter_Launch&utm_content=reel1',
    'https://www.instagram.com/p/abc123',
  )
  assert.deepEqual(res, {
    utm_source: 'instagram',
    utm_medium: 'social',
    utm_campaign: 'winter_launch',
    utm_content: 'reel1',
    referrer: 'www.instagram.com',
  })

  const internal = parseUtmFromSearch('', 'https://ruella.app/atelier')
  assert.deepEqual(internal, {})
})

test('isTrackingAllowed disables tracking on localhost unless debug_analytics=1', () => {
  assert.equal(isTrackingAllowed({ hostname: '127.0.0.1', search: '' }), false)
  assert.equal(isTrackingAllowed({ hostname: 'localhost', search: '' }), false)
  assert.equal(isTrackingAllowed({ hostname: 'localhost', search: '?debug_analytics=1' }), true)
  assert.equal(isTrackingAllowed({ hostname: 'ruella.app', search: '' }), true)
})

test('buildEventPayload sanitizes fields and produces expected schema', () => {
  const now = new Date('2027-01-02T10:00:00.000Z')
  const payload = buildEventPayload(
    ' Landing_CTA_Clicked ',
    { target: 'app_store', count: 2, active: true },
    {
      anonId: 'anon-1',
      sessionId: 'sess-1',
      locale: 'TR',
      screen: '/pricing',
      utm: { utm_source: 'tiktok', utm_medium: 'paid', utm_campaign: 'jan', referrer: 'tiktok.com' },
      now,
    },
  )
  assert.equal(payload.eventName, 'landing_cta_clicked')
  assert.equal(payload.platform, 'landing')
  assert.equal(payload.locale, 'tr')
  assert.equal(payload.screen, '/pricing')
  assert.equal(payload.utmSource, 'tiktok')
  assert.equal(payload.utmMedium, 'paid')
  assert.equal(payload.utmCampaign, 'jan')
  assert.equal(payload.referrer, 'tiktok.com')
  assert.equal(payload.createdAt, '2027-01-02T10:00:00.000Z')
  assert.deepEqual(payload.props, { target: 'app_store', count: 2, active: true })
})
