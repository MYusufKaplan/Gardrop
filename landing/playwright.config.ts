import { defineConfig } from '@playwright/test'

const browserName = process.env.PW_BROWSER || 'chromium'
if (!['chromium', 'firefox', 'webkit'].includes(browserName)) throw Error('Unknown PW_BROWSER')

export default defineConfig({
  testDir: './tests',
  testMatch: '**/*.spec.ts',
  use: {
    baseURL: 'http://127.0.0.1:4197',
    browserName: browserName as 'chromium' | 'firefox' | 'webkit',
    channel: browserName === 'chromium' ? process.env.PW_CHANNEL || 'chrome' : undefined,
    locale: 'en-US',
    trace: 'retain-on-failure',
  },
  workers: 2,
  webServer: {
    command: 'npm run build && npm run preview -- --port 4197 --strictPort',
    url: 'http://127.0.0.1:4197/story',
    reuseExistingServer: false,
  },
})
