// Suíte E2E real do SafePlace (#348): executa sem `page.route` contra a pilha real do `docker-compose.yml`
// (PostgreSQL 16 + Backend Spring Boot + Frontend Vite com proxy `/api`), usando as contas de demonstração.
// Cobre o fluxo principal de todos os módulos nos dois perfis (Gestor de Segurança e Supervisor),
// fechando as lacunas RF12 (vínculo de EPIs à tarefa) e RF18 (pré-visualização e download de relatórios).

import { readFile } from 'node:fs/promises'
import { expect, test } from '@playwright/test'
import {
  aguardarPilhaPronta,
  credenciais,
  criarSufixo,
  dataIso,
  entrar,
  gerarCpfValido,
  navegarPara,
  sair,
} from './helpers/dados'

const sufixo = criarSufixo()
const semente = Number.parseInt(sufixo, 36)

const massa = {
  colaboradorGestor: {
    nome: `Carlos E2E ${sufixo}`,
    cpf: gerarCpfValido(semente + 11),
    nascimento: '1991-05-14',
    email: `carlos.e2e.${sufixo}@safeplace.test`,
  },
  colaboradorSupervisor: {
    nome: `Marina E2E ${sufixo}`,
    cpf: gerarCpfValido(semente + 29),
    nascimento: '1993-08-22',
  },
  supervisorNovo: {
    nome: `Sup E2E ${sufixo}`,
    cpf: gerarCpfValido(semente + 47),
    nascimento: '1987-03-10',
    email: `sup.e2e.${sufixo}@safeplace.test`,
  },
  setor: {
    nome: `Setor Caldeira ${sufixo}`,
    localizacao: `Bloco ${sufixo}`,
  },
  area: {
    codigo: `AR-${sufixo.toUpperCase()}`,
    nome: `Area Solda ${sufixo}`,
  },
  epi: {
    nome: `Capacete E2E ${sufixo}`,
    ca: String(10_000 + (semente % 89_999)),
    validadeCa: dataIso(365),
  },
  tarefa: {
    descricao: `Solda em altura E2E ${sufixo}`,
    certificacaoExigida: `NR-35 E2E ${sufixo}`,
    treinamentoNome: `Treinamento E2E ${sufixo}`,
  },
  ocorrencia: {
    descricaoAcidente: `Acidente de teste E2E ${sufixo} durante solda.`,
    descricaoIncidente: `Incidente de teste E2E ${sufixo} com piso molhado.`,
  },
}

test.describe.serial('Verificação E2E real contra a pilha Docker Compose (#348)', () => {
  test.beforeAll(async ({ request }) => {
    await aguardarPilhaPronta(request)
  })

  test('Gestor de Segurança percorre todos os módulos ponta a ponta', async ({ page }) => {
    const errosPagina: string[] = []
    page.on('pageerror', erro => errosPagina.push(erro.message))

    // 1. Login
    await entrar(page, credenciais.gestor.email, credenciais.gestor.senha)
    await expect(page.getByRole('heading', { name: 'Usuários', exact: true })).toBeVisible()

    // 2. Usuários: cadastra Supervisor e Colaborador
    await page.getByRole('button', { name: 'Novo supervisor' }).click()
    const dialogoSup = page.getByRole('dialog', { name: 'Novo supervisor' })
    await dialogoSup.getByLabel('Nome completo').fill(massa.supervisorNovo.nome)
    await dialogoSup.getByLabel('CPF').fill(massa.supervisorNovo.cpf)
    await dialogoSup.getByLabel('Data de nascimento').fill(massa.supervisorNovo.nascimento)
    await dialogoSup.getByLabel('E-mail corporativo').fill(massa.supervisorNovo.email)
    await dialogoSup.getByRole('button', { name: 'Cadastrar supervisor' }).click()

    const resultadoSup = page.getByRole('dialog', { name: 'Supervisor cadastrado' })
    await expect(resultadoSup).toBeVisible()
    await expect(resultadoSup.getByText('não é exibida novamente')).toBeVisible()
    await resultadoSup.getByRole('button', { name: 'Concluir' }).click()
    await expect(
      page.getByRole('table', { name: 'Supervisores cadastrados' }).getByRole('cell', { name: massa.supervisorNovo.nome, exact: true })
    ).toBeVisible()

    await page.getByRole('tab', { name: 'Colaboradores' }).click()
    await page.getByRole('button', { name: 'Novo colaborador' }).click()
    const dialogoColab = page.getByRole('dialog', { name: 'Novo colaborador' })
    await dialogoColab.getByLabel('Nome completo').fill(massa.colaboradorGestor.nome)
    await dialogoColab.getByLabel('CPF').fill(massa.colaboradorGestor.cpf)
    await dialogoColab.getByLabel('Data de nascimento').fill(massa.colaboradorGestor.nascimento)
    await dialogoColab.getByLabel('E-mail de contato (opcional)').fill(massa.colaboradorGestor.email)
    await dialogoColab.getByRole('button', { name: 'Cadastrar colaborador' }).click()
    await expect(page.getByText(`${massa.colaboradorGestor.nome} cadastrado sem conta de acesso.`)).toBeVisible()
    await expect(
      page.getByRole('table', { name: 'Colaboradores cadastrados' }).getByRole('cell', { name: massa.colaboradorGestor.nome, exact: true })
    ).toBeVisible()

    // 3. EPIs e Estoque: cadastra EPI (aba Manutenção) e registra entrada no estoque (aba Catálogo e estoque)
    await navegarPara(page, 'EPIs', /\/epis/)
    await page.getByRole('tab', { name: 'Manutenção' }).click()
    await page.getByRole('button', { name: 'Cadastrar EPI' }).click()
    const dialogoEpi = page.getByRole('dialog', { name: 'Cadastrar EPI' })
    await dialogoEpi.getByLabel('Nome do EPI').fill(massa.epi.nome)
    await dialogoEpi.getByLabel('Número do CA').fill(massa.epi.ca)
    await dialogoEpi.getByLabel('Quantidade inicial').fill('10')
    await dialogoEpi.getByLabel('Estoque mínimo').fill('3')
    await dialogoEpi.getByLabel('Validade do CA').fill(massa.epi.validadeCa)
    await dialogoEpi.getByLabel('Vida útil estimada (dias)').fill('180')
    await dialogoEpi.getByLabel('Classificação').selectOption('PROTECAO_DE_CABECA')
    await dialogoEpi.getByLabel('Localização').fill(massa.setor.nome)
    await dialogoEpi.getByRole('button', { name: 'Cadastrar EPI' }).click()
    await expect(page.getByRole('status').filter({ hasText: 'EPI cadastrado' })).toBeVisible()

    await page.getByRole('tab', { name: 'Catálogo e estoque' }).click()
    const tabelaEpis = page.getByRole('table', { name: 'Catálogo de EPIs em estoque' })
    const linhaEpi = tabelaEpis.getByRole('row', { name: new RegExp(massa.epi.nome) })
    await expect(linhaEpi).toBeVisible()

    await page.getByRole('button', { name: `Movimentar estoque de ${massa.epi.nome}` }).click()
    const dialogoMov = page.getByRole('dialog', { name: 'Registrar movimentação' })
    await dialogoMov.getByLabel('Quantidade').fill('5')
    await dialogoMov.getByLabel('Motivo').fill('Reposição inicial E2E')
    await dialogoMov.getByRole('button', { name: 'Registrar' }).click()
    await expect(dialogoMov).not.toBeVisible()
    await expect(linhaEpi.getByRole('cell', { name: '15', exact: true })).toBeVisible()

    // 4. Áreas de risco, Setores físicos e Inspeções
    await navegarPara(page, 'Áreas de risco', /\/areas-risco/)
    await page.getByRole('tab', { name: 'Setores físicos' }).click()
    const painelSetores = page.getByRole('tabpanel', { name: 'Setores físicos' })
    await painelSetores.getByRole('button', { name: 'Cadastrar setor' }).click()
    const dialogoSetor = page.getByRole('dialog', { name: 'Cadastrar setor físico' })
    await dialogoSetor.getByLabel('Nome do setor').fill(massa.setor.nome)
    await dialogoSetor.getByLabel('Grau de perigo').selectOption('ALTO')
    await dialogoSetor.getByLabel('Localização na planta (opcional)').fill(massa.setor.localizacao)
    await dialogoSetor.getByRole('button', { name: 'Cadastrar setor' }).click()
    await expect(dialogoSetor).not.toBeVisible()
    await expect(painelSetores.getByRole('row', { name: new RegExp(massa.setor.nome) })).toBeVisible()

    await page.getByRole('tab', { name: 'Áreas de risco' }).click()
    await page.getByRole('button', { name: 'Cadastrar área' }).click()
    const dialogoArea = page.getByRole('dialog', { name: 'Cadastrar área de risco' })
    await dialogoArea.getByLabel(/Código da área/).fill(massa.area.codigo)
    await dialogoArea.getByLabel(/Nome da área/).fill(massa.area.nome)
    await dialogoArea.getByLabel(/Grau de perigo/).selectOption('ALTO')
    await dialogoArea.getByLabel('Setor físico (opcional)').selectOption({ label: `${massa.setor.nome} (${massa.setor.localizacao})` })
    await dialogoArea.getByLabel('Limites físicos ou operacionais *').fill('Galpão principal - linha norte')
    await dialogoArea.getByLabel('Agentes de risco identificados *').fill('Fumos metálicos, Ruído')
    await dialogoArea.getByLabel(new RegExp(massa.epi.nome)).check()
    await dialogoArea.getByRole('button', { name: 'Cadastrar área' }).click()
    await expect(dialogoArea).not.toBeVisible()
    await expect(page.getByText(`${massa.area.codigo} - ${massa.area.nome}`)).toBeVisible()

    await page.getByRole('tab', { name: 'Inspeções' }).click()
    await page.getByLabel('Área de risco inspecionada').selectOption({ label: `${massa.area.codigo} - ${massa.area.nome}` })
    await page.getByRole('button', { name: 'Registrar inspeção' }).click()
    const dialogoInspecao = page.getByRole('dialog', { name: `Registrar inspeção: ${massa.area.codigo}` })
    const item1 = dialogoInspecao.getByRole('group', { name: 'Item verificado 1' })
    await item1.getByLabel('Norma ou referência avaliada').fill('NR-12: proteções fixas verificadas')
    await item1.getByLabel('Conformidade', { exact: true }).check()
    await dialogoInspecao.getByRole('button', { name: 'Registrar inspeção' }).click()
    await expect(dialogoInspecao).not.toBeVisible()
    await expect(page.getByText('NR-12: proteções fixas verificadas')).toBeVisible()

    // 5. Tarefas: cadastro, classificação, histórico e vínculo de EPIs (RF12)
    await navegarPara(page, 'Tarefas', /\/tarefas/)
    await page.getByRole('button', { name: 'Nova tarefa' }).click()
    const dialogoTarefa = page.getByRole('dialog', { name: 'Cadastrar nova tarefa' })
    await dialogoTarefa.getByLabel(/Descrição da atividade operacional/).fill(massa.tarefa.descricao)
    await dialogoTarefa.getByRole('button', { name: 'Cadastrar tarefa' }).click()
    await expect(dialogoTarefa).not.toBeVisible()

    const tabelaTarefas = page.getByRole('table', { name: 'Matriz de tarefas e classificação de periculosidade' })
    const linhaTarefa = tabelaTarefas.getByRole('row', { name: new RegExp(massa.tarefa.descricao) })
    await expect(linhaTarefa).toBeVisible()

    await linhaTarefa.getByRole('button', { name: /Classificar/ }).click()
    const dialogoClassif = page.getByRole('dialog', { name: 'Classificar tarefa' })
    await dialogoClassif.getByLabel('Grau de periculosidade *').selectOption('ALTO')
    await dialogoClassif.getByRole('button', { name: 'Salvar classificação' }).click()
    await expect(dialogoClassif).not.toBeVisible()
    await expect(linhaTarefa.getByText('Alto', { exact: true })).toBeVisible()

    // RF12: vincula EPI obrigatório à tarefa e confirma nas Exigências
    await linhaTarefa.getByRole('button', { name: `Vincular EPIs à tarefa: ${massa.tarefa.descricao}` }).click()
    const dialogoVinculo = page.getByRole('dialog', { name: 'Vincular EPIs obrigatórios' })
    await dialogoVinculo.getByLabel(new RegExp(massa.epi.nome)).check()
    await dialogoVinculo.getByRole('button', { name: 'Salvar EPIs' }).click()
    await expect(dialogoVinculo).not.toBeVisible()
    await expect(page.getByText('EPIs da tarefa atualizados com sucesso (1 vinculado).')).toBeVisible()

    await linhaTarefa.getByRole('button', { name: `Ver exigências da tarefa: ${massa.tarefa.descricao}` }).click()
    const dialogoExig = page.getByRole('dialog', { name: 'Exigências da Atividade' })
    await expect(dialogoExig.getByText('EPIs Obrigatórios (1)')).toBeVisible()
    await expect(dialogoExig.getByRole('cell', { name: massa.epi.nome })).toBeVisible()
    await dialogoExig.getByRole('button', { name: 'Fechar' }).click()

    // 6. Capacitações + Alocação na tarefa (bloqueio HTTP 422 real e liberação 201)
    await navegarPara(page, 'Capacitações', /\/capacitacoes/)
    await page.getByRole('tab', { name: 'Cadastro' }).click()

    const regiaoExigencia = page.getByRole('region', { name: 'Definir exigência' })
    await regiaoExigencia.getByLabel('Certificação ou treinamento exigido').fill(massa.tarefa.certificacaoExigida)
    await regiaoExigencia.getByLabel('Tipo').selectOption('CERTIFICACAO')
    await regiaoExigencia.getByLabel('Exigida para').selectOption('TAREFA')
    await regiaoExigencia.getByLabel('Tarefa', { exact: true }).selectOption({ label: massa.tarefa.descricao })
    await regiaoExigencia.getByRole('button', { name: 'Definir exigência' }).click()
    await expect(regiaoExigencia.getByText(`Exigência "${massa.tarefa.certificacaoExigida}" definida.`)).toBeVisible()

    // Tenta alocar colaborador SEM a certificação -> deve receber HTTP 422 do backend real
    await page.getByRole('tab', { name: 'Colaboradores' }).click()
    await page.getByRole('button', { name: `Consultar capacitações de ${massa.colaboradorGestor.nome}` }).click()

    const dialogoCap = page.getByRole('dialog', { name: 'Capacitações do colaborador' })
    await dialogoCap.getByLabel('Tarefa pretendida').selectOption({ label: `${massa.tarefa.descricao} (Alto)` })
    await dialogoCap.getByRole('button', { name: 'Verificar aptidão' }).click()
    await expect(dialogoCap.getByText(`Alocação impedida em "${massa.tarefa.descricao}"`)).toBeVisible()

    const resposta422Promise = page.waitForResponse(
      resp => resp.request().method() === 'POST' && /\/api\/tarefas\/\d+\/alocacoes$/.test(new URL(resp.url()).pathname)
    )
    await dialogoCap.getByRole('button', { name: new RegExp(`Alocar ${massa.colaboradorGestor.nome}`) }).click()
    const resposta422 = await resposta422Promise
    expect(resposta422.status()).toBe(422)
    await expect(dialogoCap.getByText('Alocação impedida por capacitação')).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(dialogoCap).not.toBeVisible()

    // Cadastra certificação válida + treinamento para o colaborador e aloca com sucesso (201)
    await page.getByRole('tab', { name: 'Cadastro' }).click()
    const regiaoCert = page.getByRole('region', { name: 'Cadastrar certificação' })
    await regiaoCert.getByLabel('Colaborador').selectOption({ label: massa.colaboradorGestor.nome })
    await regiaoCert.getByLabel('Certificação', { exact: true }).fill(massa.tarefa.certificacaoExigida)
    await regiaoCert.getByLabel('Data de emissão').fill(dataIso(-10))
    await regiaoCert.getByLabel('Data de vencimento').fill(dataIso(365))
    await regiaoCert.getByRole('button', { name: 'Cadastrar certificação' }).click()
    await expect(regiaoCert.getByText(`Certificação "${massa.tarefa.certificacaoExigida}" cadastrada.`)).toBeVisible()

    const regiaoTrein = page.getByRole('region', { name: 'Cadastrar treinamento' })
    await regiaoTrein.getByLabel('Treinamento', { exact: true }).fill(massa.tarefa.treinamentoNome)
    await regiaoTrein.getByLabel('Data de realização').fill(dataIso(-5))
    await regiaoTrein.getByLabel('Validade em meses (opcional)').fill('12')
    await regiaoTrein.getByRole('checkbox', { name: massa.colaboradorGestor.nome }).check()
    await regiaoTrein.getByRole('button', { name: 'Cadastrar treinamento' }).click()
    await expect(regiaoTrein.getByText(`Treinamento "${massa.tarefa.treinamentoNome}" cadastrado.`)).toBeVisible()

    await page.getByRole('tab', { name: 'Colaboradores' }).click()
    await page.getByRole('button', { name: `Consultar capacitações de ${massa.colaboradorGestor.nome}` }).click()
    const dialogoCapApto = page.getByRole('dialog', { name: 'Capacitações do colaborador' })
    await dialogoCapApto.getByLabel('Tarefa pretendida').selectOption({ label: `${massa.tarefa.descricao} (Alto)` })
    await dialogoCapApto.getByRole('button', { name: 'Verificar aptidão' }).click()
    await expect(dialogoCapApto.getByText(`Sem impedimentos para "${massa.tarefa.descricao}"`)).toBeVisible()

    const resposta201Promise = page.waitForResponse(
      resp => resp.request().method() === 'POST' && /\/api\/tarefas\/\d+\/alocacoes$/.test(new URL(resp.url()).pathname)
    )
    await dialogoCapApto.getByRole('button', { name: new RegExp(`Alocar ${massa.colaboradorGestor.nome}`) }).click()
    expect((await resposta201Promise).status()).toBe(201)
    await expect(dialogoCapApto.getByText('Alocação confirmada')).toBeVisible()
    await page.keyboard.press('Escape')

    // 7. Empréstimos de EPIs: entrega, devolução e análise de projeções
    await navegarPara(page, 'Empréstimos de EPIs', /\/emprestimos/)
    await page.getByRole('button', { name: 'Novo empréstimo' }).click()
    const dialogoEntrega = page.getByRole('dialog', { name: 'Novo empréstimo' })
    const selectColab = dialogoEntrega.getByLabel('Colaborador', { exact: true })
    const opcaoColab = await selectColab.locator('option', { hasText: massa.colaboradorGestor.nome }).first().getAttribute('value')
    expect(opcaoColab).toBeTruthy()
    await selectColab.selectOption(opcaoColab!)

    const selectEpi = dialogoEntrega.getByLabel('EPI disponível')
    const opcaoEpi = await selectEpi.locator('option', { hasText: massa.epi.nome }).first().getAttribute('value')
    expect(opcaoEpi).toBeTruthy()
    await selectEpi.selectOption(opcaoEpi!)
    await dialogoEntrega.getByLabel('Data prevista de devolução').fill(dataIso(10))
    await dialogoEntrega.getByRole('button', { name: 'Confirmar entrega' }).click()

    await expect(dialogoEntrega.getByText('Entrega registrada', { exact: true })).toBeVisible()
    await expect(dialogoEntrega.getByText(/Termo de cautela:/)).toBeVisible()
    await dialogoEntrega.getByRole('button', { name: 'Fechar' }).click()

    await page
      .getByRole('button', { name: new RegExp(`^Registrar devolução de ${massa.epi.nome} por ${massa.colaboradorGestor.nome}`) })
      .first()
      .click()
    const dialogoDev = page.getByRole('dialog', { name: 'Registrar devolução' })
    await dialogoDev.getByRole('radio', { name: 'Apto para uso' }).check()
    await dialogoDev.getByRole('button', { name: 'Confirmar devolução' }).click()
    await expect(dialogoDev).not.toBeVisible()
    await expect(page.getByRole('status').filter({ hasText: `Devolução registrada: ${massa.epi.nome}` })).toBeVisible()

    await page.getByRole('tab', { name: 'Projeções de substituição' }).click()
    await page.getByRole('button', { name: 'Solicitar análise de projeção' }).click()
    await expect(page.getByText(/Análise concluída/)).toBeVisible()

    // 8. Ocorrências e Planos de Ação: registra acidente (CAT), triagem e cria/conclui ação
    await navegarPara(page, 'Ocorrências', /\/ocorrencias/)
    await page.getByRole('button', { name: 'Relatar ocorrência' }).click()
    const formRelato = page.getByRole('form', { name: 'Relatar ocorrência' })
    await formRelato.getByRole('radio', { name: /^Acidente/ }).check()
    await formRelato.getByLabel('Data e hora do fato *').fill(`${dataIso(-1)}T10:30`)
    await formRelato.getByLabel('Colaborador envolvido *').selectOption({ label: massa.colaboradorGestor.nome })
    await formRelato.getByLabel('Setor *').selectOption({ label: `${massa.setor.nome} (${massa.setor.localizacao})` })
    await formRelato.getByLabel('Área de risco *').selectOption({ label: massa.area.nome })
    await formRelato.getByLabel('Descrição dos fatos *').fill(massa.ocorrencia.descricaoAcidente)
    await formRelato.getByLabel('Causa *').selectOption({ label: 'Falha de EPI' })
    await formRelato.getByLabel('Gravidade *').selectOption({ label: 'Alto' })
    await formRelato.getByRole('button', { name: 'Enviar relato' }).click()

    const confirmacaoRelato = page.getByRole('dialog', { name: 'Relato registrado' })
    await expect(confirmacaoRelato.getByText('Protocolo de acompanhamento (CAT)')).toBeVisible()
    await expect(confirmacaoRelato.locator('.sp-protocolo-numero')).toHaveText(/^CAT-/)
    await confirmacaoRelato.getByRole('button', { name: 'Acompanhar relato' }).click()

    const detalheOcorrencia = page.getByRole('dialog', { name: /^Ocorrência #\d+$/ })
    await expect(detalheOcorrencia).toBeVisible()
    await detalheOcorrencia.getByRole('button', { name: 'Enviar para triagem' }).click()
    await expect(detalheOcorrencia.getByText('Ocorrência enviada para triagem.')).toBeVisible()

    await detalheOcorrencia.getByRole('tab', { name: 'Plano de ação' }).click()
    await detalheOcorrencia.getByRole('button', { name: 'Nova ação' }).click()
    const formAcao = detalheOcorrencia.getByRole('form', { name: 'Nova ação do plano' })
    await formAcao.getByLabel('Medida corretiva').fill('Substituir lote do EPI danificado.')
    await formAcao.getByLabel('Medida preventiva').fill('Reforçar inspeção pré-uso do EPI.')
    await formAcao.getByLabel('Prazo *').fill(dataIso(5))
    await formAcao.getByRole('radio', { name: 'Setor' }).check()
    await formAcao.getByLabel('Setor responsável *').selectOption({ label: `${massa.setor.nome} (${massa.setor.localizacao})` })
    await formAcao.getByRole('button', { name: 'Cadastrar ação' }).click()

    const acaoCriada = detalheOcorrencia.getByRole('article', { name: /^Ação #\d+$/ }).first()
    await expect(acaoCriada).toBeVisible()
    await acaoCriada.getByRole('button', { name: 'Concluir' }).click()
    await acaoCriada.getByRole('button', { name: 'Confirmar conclusão' }).click()
    await expect(acaoCriada.getByText('Concluída')).toBeVisible()
    await page.keyboard.press('Escape')

    // 9. Relatórios (RF18): pré-visualização + download real CSV e PDF
    await navegarPara(page, 'Relatórios', /\/relatorios/)
    await page.getByRole('button', { name: 'Pré-visualizar' }).click()
    const previa = page.getByRole('article', { name: 'Relatório de acidentes e incidentes' })
    await expect(previa).toBeVisible()
    await expect(previa.getByText(massa.area.codigo)).toBeVisible()

    const downloadCsvPromise = page.waitForEvent('download')
    await page.getByRole('button', { name: 'Baixar CSV' }).click()
    const downloadCsv = await downloadCsvPromise
    expect(downloadCsv.suggestedFilename()).toMatch(/^relatorio-acidentes-.*\.csv$/)
    const caminhoCsv = await downloadCsv.path()
    expect(caminhoCsv).toBeTruthy()
    const conteudoCsv = await readFile(caminhoCsv!, 'utf8')
    expect(conteudoCsv.length).toBeGreaterThan(20)
    expect(conteudoCsv).toContain('Relatório de acidentes e incidentes')

    const downloadPdfPromise = page.waitForEvent('download')
    await page.getByRole('button', { name: 'Baixar PDF' }).click()
    const downloadPdf = await downloadPdfPromise
    expect(downloadPdf.suggestedFilename()).toMatch(/^relatorio-acidentes-.*\.pdf$/)
    const caminhoPdf = await downloadPdf.path()
    expect(caminhoPdf).toBeTruthy()
    const bytesPdf = await readFile(caminhoPdf!)
    expect(bytesPdf.subarray(0, 5).toString('ascii')).toBe('%PDF-')

    // 10. Logout
    await sair(page)
    expect(errosPagina).toEqual([])
  })

  test('Supervisor percorre todos os módulos respeitando a matriz de permissões', async ({ page }) => {
    const errosPagina: string[] = []
    page.on('pageerror', erro => errosPagina.push(erro.message))

    // 1. Login como Supervisor
    await entrar(page, credenciais.supervisor.email, credenciais.supervisor.senha)
    await expect(page.getByRole('heading', { name: 'Usuários', exact: true })).toBeVisible()
    await expect(page.getByRole('navigation', { name: 'Navegação principal' }).getByRole('link', { name: 'Colaboradores', exact: true })).toBeVisible()
    await expect(page.getByRole('button', { name: /Notificações/ })).toHaveCount(0)
    await expect(page.getByRole('tab', { name: 'Supervisores' })).toHaveCount(0)

    // 2. Usuários (Colaboradores): cadastra colaborador sem senha/perfil
    await page.getByRole('button', { name: 'Novo colaborador' }).click()
    const dialogoColab = page.getByRole('dialog', { name: 'Novo colaborador' })
    await dialogoColab.getByLabel('Nome completo').fill(massa.colaboradorSupervisor.nome)
    await dialogoColab.getByLabel('CPF').fill(massa.colaboradorSupervisor.cpf)
    await dialogoColab.getByLabel('Data de nascimento').fill(massa.colaboradorSupervisor.nascimento)
    await dialogoColab.getByRole('button', { name: 'Cadastrar colaborador' }).click()
    await expect(page.getByText(`${massa.colaboradorSupervisor.nome} cadastrado sem conta de acesso.`)).toBeVisible()

    // 3. EPIs e Estoque: apenas consulta (sem botão de cadastrar/movimentar)
    await navegarPara(page, 'EPIs', /\/epis/)
    await expect(page.getByRole('row', { name: new RegExp(massa.epi.nome) })).toBeVisible()
    await expect(page.getByRole('button', { name: 'Cadastrar EPI' })).toHaveCount(0)
    await expect(page.getByRole('button', { name: /Movimentar estoque/ })).toHaveCount(0)

    // 4. Áreas de risco: consulta áreas e setores; sem cadastro e sem aba Inspeções
    await navegarPara(page, 'Áreas de risco', /\/areas-risco/)
    await expect(page.getByText(`${massa.area.codigo} - ${massa.area.nome}`)).toBeVisible()
    await expect(page.getByRole('button', { name: 'Cadastrar área' })).toHaveCount(0)
    await expect(page.getByRole('tab', { name: 'Inspeções' })).toHaveCount(0)

    // 5. Tarefas (RF12 consulta): vê a tarefa e os EPIs obrigatórios nas Exigências, sem edição
    await navegarPara(page, 'Tarefas', /\/tarefas/)
    const tabelaTarefas = page.getByRole('table', { name: 'Matriz de tarefas e classificação de periculosidade' })
    const linhaTarefa = tabelaTarefas.getByRole('row', { name: new RegExp(massa.tarefa.descricao) })
    await expect(linhaTarefa).toBeVisible()
    await expect(page.getByRole('button', { name: 'Nova tarefa' })).toHaveCount(0)
    await linhaTarefa.getByRole('button', { name: `Ver exigências da tarefa: ${massa.tarefa.descricao}` }).click()
    const dialogoExig = page.getByRole('dialog', { name: 'Exigências da Atividade' })
    await expect(dialogoExig.getByRole('cell', { name: massa.epi.nome })).toBeVisible()
    await expect(dialogoExig.getByRole('cell', { name: massa.tarefa.certificacaoExigida })).toBeVisible()
    await dialogoExig.getByRole('button', { name: 'Fechar' }).click()

    // 6. Capacitações + Tentativa de alocação bloqueada (422) para colaborador sem certificação
    await navegarPara(page, 'Capacitações', /\/capacitacoes/)
    await expect(page.getByRole('tab', { name: 'Cadastro' })).toHaveCount(0)
    await page.getByRole('button', { name: `Consultar capacitações de ${massa.colaboradorSupervisor.nome}` }).click()

    const dialogoCap = page.getByRole('dialog', { name: 'Capacitações do colaborador' })
    await dialogoCap.getByLabel('Tarefa pretendida').selectOption({ label: `${massa.tarefa.descricao} (Alto)` })
    await dialogoCap.getByRole('button', { name: 'Verificar aptidão' }).click()
    const resposta422Promise = page.waitForResponse(
      resp => resp.request().method() === 'POST' && /\/api\/tarefas\/\d+\/alocacoes$/.test(new URL(resp.url()).pathname)
    )
    await dialogoCap.getByRole('button', { name: new RegExp(`Alocar ${massa.colaboradorSupervisor.nome}`) }).click()
    expect((await resposta422Promise).status()).toBe(422)
    await expect(dialogoCap.getByText('Alocação impedida por capacitação')).toBeVisible()
    await page.keyboard.press('Escape')

    // 7. Empréstimos: entrega e devolução (sem aba Projeções)
    await navegarPara(page, 'Empréstimos de EPIs', /\/emprestimos/)
    await expect(page.getByRole('tab', { name: 'Projeções de substituição' })).toHaveCount(0)
    await page.getByRole('button', { name: 'Novo empréstimo' }).click()
    const dialogoEntrega = page.getByRole('dialog', { name: 'Novo empréstimo' })
    const selectColab = dialogoEntrega.getByLabel('Colaborador', { exact: true })
    const opcaoColab = await selectColab.locator('option', { hasText: massa.colaboradorSupervisor.nome }).first().getAttribute('value')
    await selectColab.selectOption(opcaoColab!)
    const selectEpi = dialogoEntrega.getByLabel('EPI disponível')
    const opcaoEpi = await selectEpi.locator('option', { hasText: massa.epi.nome }).first().getAttribute('value')
    await selectEpi.selectOption(opcaoEpi!)
    await dialogoEntrega.getByLabel('Data prevista de devolução').fill(dataIso(7))
    await dialogoEntrega.getByRole('button', { name: 'Confirmar entrega' }).click()
    await expect(dialogoEntrega.getByText('Entrega registrada', { exact: true })).toBeVisible()
    await dialogoEntrega.getByRole('button', { name: 'Fechar' }).click()

    await page
      .getByRole('button', { name: new RegExp(`^Registrar devolução de ${massa.epi.nome} por ${massa.colaboradorSupervisor.nome}`) })
      .first()
      .click()
    const dialogoDev = page.getByRole('dialog', { name: 'Registrar devolução' })
    await dialogoDev.getByRole('radio', { name: 'Apto para uso' }).check()
    await dialogoDev.getByRole('button', { name: 'Confirmar devolução' }).click()
    await expect(dialogoDev).not.toBeVisible()

    // 8. Ocorrências: registra incidente e abre detalhe sem ações de Gestor
    await navegarPara(page, 'Ocorrências', /\/ocorrencias/)
    await page.getByRole('button', { name: 'Relatar ocorrência' }).click()
    const formRelato = page.getByRole('form', { name: 'Relatar ocorrência' })
    await formRelato.getByRole('radio', { name: /^Incidente/ }).check()
    await formRelato.getByLabel('Data e hora do fato *').fill(`${dataIso(-1)}T15:00`)
    await formRelato.getByLabel('Colaborador envolvido *').selectOption({ label: massa.colaboradorSupervisor.nome })
    await formRelato.getByLabel('Setor *').selectOption({ label: `${massa.setor.nome} (${massa.setor.localizacao})` })
    await formRelato.getByLabel('Área de risco *').selectOption({ label: massa.area.nome })
    await formRelato.getByLabel('Descrição dos fatos *').fill(massa.ocorrencia.descricaoIncidente)
    await formRelato.getByLabel('Situação de risco *').fill('Água acumulada no piso')
    await formRelato.getByLabel('Potencial de dano *').fill('Queda de mesmo nível')
    await formRelato.getByRole('button', { name: 'Enviar relato' }).click()

    const confirmacaoInc = page.getByRole('dialog', { name: 'Relato registrado' })
    await expect(confirmacaoInc.getByText('Incidentes não recebem protocolo CAT')).toBeVisible()
    await confirmacaoInc.getByRole('button', { name: 'Acompanhar relato' }).click()
    const detalheInc = page.getByRole('dialog', { name: /^Ocorrência #\d+$/ })
    await expect(detalheInc).toBeVisible()
    await expect(detalheInc.getByRole('button', { name: 'Enviar para triagem' })).toHaveCount(0)
    await page.keyboard.press('Escape')

    // 9. Relatórios (RF18): Supervisor pré-visualiza e baixa CSV
    await navegarPara(page, 'Relatórios', /\/relatorios/)
    await page.getByLabel('Relatório', { exact: true }).selectOption('areas-risco')
    await page.getByRole('button', { name: 'Pré-visualizar' }).click()
    await expect(page.getByRole('article')).toBeVisible()

    const downloadCsvSupPromise = page.waitForEvent('download')
    await page.getByRole('button', { name: 'Baixar CSV' }).click()
    const downloadCsvSup = await downloadCsvSupPromise
    expect(downloadCsvSup.suggestedFilename()).toMatch(/^relatorio-areas-risco-.*\.csv$/)

    // 10. Logout
    await sair(page)
    expect(errosPagina).toEqual([])
  })
})
