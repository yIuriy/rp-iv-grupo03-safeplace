// Configuração Playwright dedicada à suíte E2E real (sem page.route) contra a pilha do docker-compose.yml (#348).
// Executa em série (workers: 1) sobre PostgreSQL + Backend + Frontend reais em http://localhost:5173.

import { defineConfig, devices } from '@playwright/test'

export default defineConfig({
  testDir: './tests-e2e',
  fullyParallel: false,
  workers: 1,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  timeout: 120_000,
  expect: {
    timeout: 15_000,
  },
  reporter: 'list',
  use: {
    baseURL: process.env.E2E_BASE_URL ?? 'http://localhost:5173',
    acceptDownloads: true,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
  },
  projects: [
    {
      name: 'e2e-real',
      use: { ...devices['Desktop Chrome'], viewport: { width: 1344, height: 960 } },
    },
  ],
})
