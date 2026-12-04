// Apoio à suíte E2E real (#348): credenciais de demonstração (migrações V17/V18/V20),
// geração de CPFs válidos e dados únicos por execução para suportar banco zerado e reexecuções.

import { expect, type APIRequestContext, type Page } from '@playwright/test'

export const credenciais = {
  gestor: {
    email: process.env.E2E_GESTOR_EMAIL ?? 'gestor.demo@safeplace.com',
    senha: process.env.E2E_GESTOR_SENHA ?? 'Senha@123',
  },
  supervisor: {
    email: process.env.E2E_SUPERVISOR_EMAIL ?? 'supervisor.demo@safeplace.com',
    senha: process.env.E2E_SUPERVISOR_SENHA ?? 'Senha@123',
  },
}

/** Sufixo curto e único por execução para evitar colisão em reexecuções locais. */
export function criarSufixo(): string {
  return Date.now().toString(36).slice(-5)
}

/** Gera um CPF válido (11 dígitos, nunca repetidos) aceito pelo `CpfValidador` do backend. */
export function gerarCpfValido(semente: number): string {
  const base = String(100_000_000 + (Math.abs(semente) % 899_999_999))
    .slice(0, 9)
    .split('')
    .map(Number)
  if (base.every(d => d === base[0])) base[8] = (base[8] + 1) % 10

  const calcularDigito = (digitos: number[], pesoInicial: number) => {
    const soma = digitos.reduce((acc, d, idx) => acc + d * (pesoInicial - idx), 0)
    const resto = soma % 11
    return resto < 2 ? 0 : 11 - resto
  }

  const d1 = calcularDigito(base, 10)
  const d2 = calcularDigito([...base, d1], 11)
  return [...base, d1, d2].join('')
}

/** Data local no formato `aaaa-mm-dd` com deslocamento opcional em dias. */
export function dataIso(deslocamentoDias = 0): string {
  const data = new Date()
  data.setDate(data.getDate() + deslocamentoDias)
  const dois = (valor: number) => String(valor).padStart(2, '0')
  return `${data.getFullYear()}-${dois(data.getMonth() + 1)}-${dois(data.getDate())}`
}

/**
 * Aguarda o frontend e o backend (via proxy `/api`) responderem antes de iniciar a jornada,
 * evitando falso negativo quando `npm run test:e2e` é disparado logo após `docker compose up -d`.
 */
export async function aguardarPilhaPronta(request: APIRequestContext, timeoutMs = 90_000) {
  await expect
    .poll(
      async () => {
        try {
          const [front, api] = await Promise.all([
            request.get('/', { timeout: 3_000 }),
            request.get('/api/usuarios', { timeout: 3_000 }),
          ])
          return front.ok() && api.status() > 0 && api.status() < 500
        } catch {
          return false
        }
      },
      {
        message: 'Frontend e backend não responderam a tempo via proxy /api.',
        timeout: timeoutMs,
        intervals: [1_000, 2_000],
      }
    )
    .toBe(true)
}

/** Autentica pelo formulário real `/login` contra `POST /api/auth/login`. */
export async function entrar(page: Page, email: string, senha: string) {
  await page.goto('/login')
  await expect(page.getByRole('heading', { name: 'Entrar no SafePlace' })).toBeVisible()
  await page.getByLabel('E-mail').fill(email)
  await page.getByLabel('Senha').fill(senha)
  await page.getByRole('button', { name: 'Entrar' }).click()
  await expect(page).toHaveURL(/\/usuarios$/)
}

/** Encerra a sessão pelo cabeçalho e confirma retorno à tela de login. */
export async function sair(page: Page) {
  await page.getByRole('button', { name: 'Sair' }).click()
  await expect(page).toHaveURL(/\/login$/)
  await expect(page.getByRole('status')).toContainText('Você saiu do SafePlace')
}

/** Navega para um item do menu lateral principal sem recarregar a página. */
export async function navegarPara(page: Page, rotulo: string, caminhoEsperado: RegExp) {
  await page
    .getByRole('navigation', { name: 'Navegação principal' })
    .first()
    .getByRole('link', { name: rotulo, exact: true })
    .click()
  await expect(page).toHaveURL(caminhoEsperado)
}
