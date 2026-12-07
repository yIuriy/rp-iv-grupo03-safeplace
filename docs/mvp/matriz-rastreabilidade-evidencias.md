# Matriz de Rastreabilidade com Evidências do MVP

Complementa a [matriz documental da seção 9](especificacao-mvp-arquitetura.md#9-matriz-de-rastreabilidade) da especificação do MVP, que descreve cobertura de documentação. Esta matriz liga cada requisito `Deve ter` do MVP à história ou caso de uso, ao modelo aprovado, à API ou tela e à evidência de teste existente no repositório. Responde à [issue #129](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/129).

## 1. Regras de leitura

- **Evidência** é um teste automatizado ou uma execução registrada na seção 3. Existir um teste não significa que o requisito esteja concluído.
- **Pendência** aparece sempre que falta tela, API, decisão ou evidência. Pendência não é marcada como atendida.
- **Teste isolado** exercita domínio ou controlador com dependências simuladas (`*Test`, `*ControllerTest`, `*UseCaseTest`).
- **Teste de integração** conecta componentes reais, como PostgreSQL real (`*IntegracaoTest`, `*PersistenciaTest`). Testes Playwright (`frontend/tests`) exercitam a interface no navegador, mas grande parte deles (`ocorrencias*.spec.ts`, `capacitacoes.spec.ts`, `tarefas.spec.ts`, `setores.spec.ts`, `areas-risco.spec.ts`, `historico.spec.ts`) simula a API via `page.route` — funcionando como testes de interface isolados, e não integração ponta a ponta com o backend real.
- RF09 e RF12 entraram no MVP em 17/10/2026 e têm linhas próprias na matriz. RF18 entrou em 11/11/2026, após a v1.0.0 ([#299](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/299)), e também tem linha própria. Nenhuma linha depende de RF19, que está fora do MVP.
- Todas as linhas são `Deve ter`, exceto as marcadas com a prioridade ao lado do código (RF09 e RF12 `Deveria ter`, RF18 `Poderia ter`).
- **Evidência mobile** lista os testes do app Flutter em `mobile/test/` (pelo nome do arquivo) e a suíte de integração real `mobile/integration_test/integracao_real_test.dart`, que roda no emulador contra o backend do `docker-compose.yml` ([#349](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/349)).
- **Aceite manual** aponta os passos do [roteiro de aceite](roteiro-aceite-manual.md) que verificam o requisito pela tela, na web e no app, com prints em `evidencias/` ([#350](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/350)).

## 2. Matriz

### 2.1. Requisitos funcionais

| Req. | UC / US | Modelo aprovado | API e tela | Evidência | Evidência mobile | Aceite manual | Pendência |
| --- | --- | --- | --- | --- | --- | --- | --- |
| RF01 | UC05; US13 | [DS09](../arquitetura/correspondencia-classes-ds09.md) | `POST/GET/PUT /api/ocorrencias`, `/{id}/triagem`, `/{id}/arquivar`; tela `/ocorrencias` | `AcidenteTest`, `OcorrenciaServiceTest`, `OcorrenciaControllerTest` (isolados); `OcorrenciaConsultaPersistenciaIntegracaoTest`, `OcorrenciaPersistenciaIntegracaoTest`; `ocorrencias.spec.ts`, `ocorrencias-acompanhamento.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `ocorrencias_page_test`, `formulario_ocorrencia_test`, `estado_ocorrencia_test`, `ocorrencias_ii_test`; integração real no emulador (`integracao_real_test.dart`) | [Roteiro](roteiro-aceite-manual.md): G15, G17, G19 | Nenhuma (testes de persistência corrigidos em 3.2). |
| RF02 | UC05 | DS09 | Mesma API; causa de falha de equipamento em `Acidente.causaRaiz` | `CausaRaizAcidenteTest` (isolado); `jornada-completa.spec.ts` (E2E real, #348) | `formulario_ocorrencia_test`, `modelos_test` (ocorrências) | [Roteiro](roteiro-aceite-manual.md): G15 | Não há teste de integração específico para a causa por equipamento. Sem relação direta com `EPI` no modelo. |
| RF03 | UC06; US03 | Decisão #124 | `GET /api/epis`, `POST /api/epis/{id}/movimentacoes`; tela `/epis` (`/estoque` redireciona) | `EpiTest`, `MovimentacaoEstoqueTest`, `EpiServiceTest`, `EpiControllerTest` (isolados); `EpiEstoqueConcorrenciaIntegracaoTest`, `EstoqueCriticoPersistenciaIntegracaoTest`; `estoque.spec.ts`; `jornada-completa.spec.ts` (E2E real, #348) | `epis_page_test`, `formulario_cadastro_epi_test`, `formulario_movimentacao_test`, `validacao_epis_test`, `epis_api_test`; integração real no emulador (`integracao_real_test.dart`) | [Roteiro](roteiro-aceite-manual.md): G05, G06 | Nenhuma (responsavel_id criado nas migrações V9/V10 e operador exibido na tela de movimentações). |
| RF04 | UC01; US04 | Decisão #124 | `POST/GET /api/epis/{id}/manutencoes`; tela de EPIs | `ManutencaoEpiTest`, `ControlarManutencaoEpiServiceTest` (isolados); `epis.spec.ts` | `formulario_manutencao_test`, `epi_detalhe_page_test` | [Roteiro](roteiro-aceite-manual.md): G07 | Sem teste de integração específico em PostgreSQL para manutenção. |
| RF05 | UC03; US05 | `AreaRisco` e `Setor` | `/api/areas-risco`, `/api/setores`; tela `/areas-risco` | `AreaRiscoServiceTest`, `AreaRiscoControllerTest` (isolados); `SetorAreaRiscoPersistenciaIntegracaoTest`, `AreaRiscoTarefaApiIntegracaoTest`; `areas-risco.spec.ts`, `setores.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `areas_risco_page_test`, `formulario_area_risco_test`, `setores_test`, `validacoes_test`, `areas_risco_api_test` | [Roteiro](roteiro-aceite-manual.md): G08, G09, S08 | Nenhuma (`setores.spec.ts:96` corrigido em 17/10/2026; ver 3.3). |
| RF06 | UC11; US06 | [UC11](../arquitetura/correspondencia-classes-tarefa-uc11.md) | `PATCH /api/tarefas/{id}/classificacao`, `/historico`; tela `/tarefas` | `NivelPerigoTest`, `TarefaTest`, `TarefaServiceTest` (isolados); `AreaRiscoTarefaPersistenciaTest`; `tarefas.spec.ts`, `historico.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `classificacao_test`, `tarefas_page_test`, `formulario_tarefa_test`, `tarefa_test` | [Roteiro](roteiro-aceite-manual.md): G11, S08 | Exigências normativas fora da relação. |
| RF07 | UC07; US07 | [UC07](../arquitetura/correspondencia-classes-plano-de-acao.md) | `/api/ocorrencias/{id}/planos-acao`, `/api/planos-acao/{id}/*`, `GET /api/notificacoes/acoes`; rotina `AlertaPrazoAcaoAgendador` (alertas de prazo, #196); painel de plano em `/ocorrencias` | `PlanoDeAcaoTest`, `NotificacaoAcaoTest`, `PlanoDeAcaoServiceTest`, `NotificacaoAcaoServiceTest`, `AlertaPrazoAcaoAgendadorTest`, `PlanoDeAcaoControllerTest`, `SegurancaOcorrenciaPlanoRbacTest` (isolados); `PlanoDeAcaoPersistenciaIntegracaoTest`, `OcorrenciaPersistenciaIntegracaoTest`; `ocorrencias-acompanhamento.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `plano_modelos_test`, `ocorrencias_ii_test`, `alertas_page_test` | [Roteiro](roteiro-aceite-manual.md): G17, G18, S06 | A tela não mostra os avisos de prazo e de reatribuição; o Gestor só os consulta em `GET /api/notificacoes/acoes`. |
| RF09 (Deveria ter) | US09 | [RF09](../arquitetura/correspondencia-classes-inspecao-rf09.md) | `GET` e `POST /api/areas-risco/{id}/inspecoes`; aba "Inspeções" em `/areas-risco` (Gestor) | `InspecaoTest`, `InspecaoServiceTest`, `InspecaoControllerTest` (isolados); `InspecaoPersistenciaIntegracaoTest`; `inspecoes.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `inspecoes_test` | [Roteiro](roteiro-aceite-manual.md): G10, S03 | Consulta pelo Supervisor, periodicidade e critérios pendentes. |
| RF10 | UC02; US10 | [UC02](../arquitetura/correspondencia-classes-capacitacao-uc02.md) | `GET` e `POST /api/capacitacoes/*`; tela `/capacitacoes` | `CertificacaoTest`, `TreinamentoTest`, `ValidadorAptidaoColaboradorServiceTest`, `AcompanharCapacitacoesServiceTest`, `CadastrarCapacitacaoServiceTest`, `CapacitacaoControllerTest` (isolados); `CapacitacaoApiIntegracaoTest`, `CapacitacaoPersistenciaIntegracaoTest`; `capacitacoes.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `capacitacoes_page_test`, `colaborador_page_test`, `validacao_capacitacao_test`, `alocacao_test`; integração real no emulador (`integracao_real_test.dart`) (422) | [Roteiro](roteiro-aceite-manual.md): G13, G14, S09 | Cadastro de novas capacitações no catálogo não existe na API nem na interface (restringe-se a vincular certificações/treinamentos existentes a colaboradores). |
| RF11 | UC12; US11 | Empréstimo | `/api/emprestimos`, `/{id}/devolucao`, `/epis-disponiveis`; tela `/emprestimos` | `EmprestimoTest`, `EmprestimoServiceTest` (isolados); `EmprestimoApiIntegracaoTest`, `EmprestimoPersistenciaIntegracaoTest`; `emprestimos.spec.ts`; `jornada-completa.spec.ts` (E2E real, #348) | `emprestimos_page_test`, `formulario_entrega_test`, `dialogo_devolucao_test`, `validacao_emprestimo_test`; integração real no emulador (`integracao_real_test.dart`) | [Roteiro](roteiro-aceite-manual.md): G20, S07 | Recorte limitado a colaboradores. |
| RF12 (Deveria ter) | UC08; US12 | [RF12](../arquitetura/correspondencia-classes-tarefa-rf12.md) | `PUT` e `GET /api/tarefas/{id}/epis`, `GET /api/tarefas/{id}/exigencias`; botão "EPIs" em `/tarefas` (Gestor) | `TarefaTest`, `TarefaServiceTest`, `TarefaControllerTest` (isolados); `TarefaEpiApiIntegracaoTest`; `jornada-completa.spec.ts` (E2E real, #348) | `epis_tarefa_test`, `tarefa_detalhe_widgets_test` | [Roteiro](roteiro-aceite-manual.md): G12, S08 | Sugestão automática no empréstimo fora do MVP. |
| RF13 | UC09, UC05 | DS09 | `POST /api/ocorrencias`; formulário de relato em `/ocorrencias` | `AcidenteTest`, `NumeroProtocoloCATTest` (isolados); `OcorrenciaPersistenciaIntegracaoTest`; `ocorrencias.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `formulario_ocorrencia_test`, `ocorrencias_page_test`; integração real no emulador (`integracao_real_test.dart`) | [Roteiro](roteiro-aceite-manual.md): G15 | Envio offline não implementado (protocolo CAT gerado e testado sob concorrência). |
| RF16 | UC09, UC05 | DS09 | `POST /api/ocorrencias` | `IncidenteTest`, `OcorrenciaTest` (isolados); `ocorrencias.spec.ts` (Playwright simulado); `jornada-completa.spec.ts` (E2E real, #348) | `formulario_ocorrencia_test`, `ocorrencias_page_test` | [Roteiro](roteiro-aceite-manual.md): G16, S04, S05 | Gravidade de incidente pendente (seção 11.1 do MVP). |
| RF18 (Poderia ter) | US18 | [Bridge e Template Method](../arquitetura/padroes-de-projeto.md#bridge--relatórios-estatísticos-e-formatos-de-arquivo) | `GET /api/relatorios/{tipo}` (pré-visualização) e `GET /api/relatorios/{tipo}/arquivo?formato=CSV|PDF`; tela `/relatorios` (Gestor e Supervisor) | `RelatorioAcidentesTest`, `RelatorioTreinamentosTest`, `RelatorioAreasRiscoTest`, `RelatorioServiceTest`, `FormatosRelatorioTest`, `PeriodoRelatorioValidadorTest` (isolados); `jornada-completa.spec.ts` (E2E real, #348: pré-visualização e download de CSV e PDF) | `relatorios_page_test`, `relatorios_api_test`, `validacao_periodo_test` | [Roteiro](roteiro-aceite-manual.md): G22, S10 | Consulta offline de relatórios já gerados (RNF08) não implementada. |
| RF21 | UC10; US21 | [DS10/DS10.1](../arquitetura/correspondencia-classes-ds10.md) | `POST /api/projecoes/analise`, `/epi/{id}`, `/alertas`; tela `/emprestimos` (aba `ProjecoesPainel.tsx`) | `ProjecaoSubstituicaoTest`, `PlanejarSubstituicaoUseCaseTest`, `SubstituicaoInteligenteServiceTest` (isolados); `ProjecaoApiIntegracaoTest`, `ProjecaoSubstituicaoPersistenciaIntegracaoTest`; `emprestimos.spec.ts`; `jornada-completa.spec.ts` (E2E real, #348) | `alertas_page_test`, `notificacoes_api_test` | [Roteiro](roteiro-aceite-manual.md): G21 | Requisições de compra e parâmetros pendentes fora do MVP. Tela de projeções implementada em `ProjecoesPainel`. |
| RF23 | UC13; US23, US24 | Usuários | `/api/usuarios/supervisores`, `/colaboradores`; tela `/usuarios` | `UsuarioCasoDeUsoCadastroPorPapelTest`, `ColaboradorSemCredenciaisTest`, `UsuarioCasoDeUsoAuditoriaTest` (isolados); `UsuarioIntegracaoTest`; `users.spec.ts`; `jornada-completa.spec.ts` (E2E real, #348) | `usuarios_page_test`, `validacao_pessoa_test`, `usuarios_api_test`, `cpf_test`; integração real no emulador (`integracao_real_test.dart`) (409) | [Roteiro](roteiro-aceite-manual.md): G02, G03, G04, S02 | Desativação e alteração de CPF fora do MVP (UC13). Primeiro Gestor provisionado por seed. Autoria das alterações implementada em `UsuarioService` (#121). |

### 2.2. Requisitos não funcionais

| Req. | Evidência esperada pelo MVP | Evidência existente | Evidência mobile | Aceite manual | Pendência |
| --- | --- | --- | --- | --- | --- |
| RNF03 | Testes de permissão para Gestor e Supervisor; Colaborador sem credenciais | `SegurancaRbacIntegrationTest`, `SegurancaControleAcessoIntegracaoTest`, `SegurancaOcorrenciaPlanoRbacTest`, `ColaboradorSemCredenciaisTest`, `TratamentoDeErroHttpTest`; `jornada-completa.spec.ts` (E2E real, #348) | `login_page_test`, `autenticacao_api_test`, `navegacao_test`, `controlador_sessao_test`; integração real no emulador (`integracao_real_test.dart`) (dois perfis e 401) | [Roteiro](roteiro-aceite-manual.md): G01, G25, S01, S03, S11 | Cobertura por perfil de todos os endpoints não conferida. |
| RNF05 | Log imutável e retenção mínima de 5 anos | `AuditoriaEvidenciaIntegracaoTest` (alteração seguida de consulta do log para área de risco, colaborador, estoque e classificação de tarefa), `LogAuditoriaTest`, `LogAuditoriaJpaAdapterTest`, `UsuarioCasoDeUsoAuditoriaTest` | `minha_conta_test`, `perfil_page_test` | [Roteiro](roteiro-aceite-manual.md): G23 | Nenhuma proteção de imutabilidade no banco nem política de retenção de 5 anos foram encontradas no código. Evidência parcial: o registro existe, a garantia não. |
| RNF08 | Consulta sem conexão | `frontend/tests/offline.spec.ts` (5 testes): cópia local sinalizada até o servidor confirmar, nova consulta ao voltar a rede, falha de atualização, sem cópia sem sessão, isolamento por conta | `cache_offline_test` | [Roteiro](roteiro-aceite-manual.md): G24 | Recorte provisório somente leitura nas telas existentes. Envio offline de relatos e dados de indicadores e relatórios seguem pendentes. Decisão da #105 não registrada. Na web, só Áreas de risco e Ocorrências usam a cópia local; EPIs falha sem rede ([#357](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/357)). |
| RNF11 | Verificação desktop, tablet, móvel e WCAG 2.1 AA | `frontend/tests/acessibilidade.spec.ts` (111 testes): regras WCAG 2.1 A e AA do axe nas 8 telas do MVP e em 7 formulários com erros, reflow sem rolagem horizontal e foco visível com Tab, nos perfis Gestor e Supervisor, em 320, 768 e 1344 px; 0 violações. Teclado, contraste e árvore de acessibilidade registrados na [avaliação do RNF11](avaliacao-acessibilidade-rnf11.md) | `acessibilidade_test`, `fontes_test` | [Roteiro](roteiro-aceite-manual.md): A01 (falha [#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356)); A02 a A07 pendentes | Teste com leitor de tela real (NVDA ou Orca na web, TalkBack no app) não realizado. No app, fonte em 200% verificada no aparelho com uma falha ([#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356)). Diálogos secundários sem execução do axe. Ampliação de texto (1.4.4) e espaçamento de texto (1.4.12) não verificados. |
| RNF15 | Arquitetura, API e modelo de dados versionados | `docs/`, 33 migrações Flyway, `OpenApiConfig` com anotações `@Tag` e `@Operation` nos 17 controladores REST | Não se aplica | Não se aplica | Nenhuma na documentação interativa OpenAPI (17 controladores documentados). Manter sincronismo dos demais documentos de arquitetura. |

## 3. Execuções registradas

Medições feitas em 4 e 5 de outubro de 2026 na branch `Sidnei`, a partir do commit `81a9371`. Os números de PR #149 (456 testes de backend, 9 de integração PostgreSQL, 34 de Playwright) vieram de comentário de colaborador e **não coincidem** com as medições abaixo; ficam como referência secundária, não verificada, para RF23 e RNF03.

### 3.1. Frontend

| Verificação | Resultado |
| --- | --- |
| `npm run lint` | 4 erros `react-hooks/set-state-in-effect` (por exemplo `VincularEpisTarefaDialog.tsx:37`). Preexistentes. |
| `tsc -b` / `npm run build` | 1 erro em `EpiPage.tsx:244` (tipo de `aoSalvar`). Preexistente. |
| Playwright | 144 testes: 143 passam, 1 falha (`setores.spec.ts:96`, seletor ambíguo em modo estrito). Preexistente. Executado com Chromium completo, pois o headless shell não estava instalado. |

### 3.2. Backend

Compilação exige JDK 25 (`JAVA_HOME=/usr/lib/jvm/java-25-openjdk`); o JDK 27 padrão da máquina quebra a compilação.

- `./mvnw test` com Testcontainers: 899 testes, 0 falhas, **109 ignorados**. Todos os ignorados são testes de integração PostgreSQL, porque o Testcontainers 1.20.4 não alcança o daemon Docker 29. Sem alteração do ambiente, esses testes não rodam.
- Contorno: contêiner `postgres:16` descartável e `-Dsafeplace.test.datasource.url`, com `-Duser.timezone=America/Sao_Paulo` (o fuso padrão `Brazil/East` é recusado pelo PostgreSQL).
- Suíte completa em um único banco: 25 erros, todos por dependência de ordem na limpeza dos testes (`DELETE FROM ocorrencias/epis` bloqueado por chaves estrangeiras de dados deixados por outras classes).
- Uma classe por vez, com esquema novo e as 27 migrações: 20 classes de integração, 0 ignorados, todas as 20 passam por inteiro após correções:

| Classe | Situação | Causa identificada e correção realizada |
| --- | --- | --- |
| `PlanoDeAcaoPersistenciaIntegracaoTest` | Corrigido (5 de 5 passam) | `limparDados` falhava devido à referência circular V1 + V22 entre `ocorrencias` e `planos_de_acao`, além de `acidentes`/`incidentes` não serem apagados. Corrigido desvinculando as chaves estrangeiras com `UPDATE ... SET ... = NULL` antes da exclusão. |
| `OcorrenciaPersistenciaIntegracaoTest` | Corrigido (10 de 10 passam) | `limparDados` tinha a mesma pendência de ciclo circular; testes de protocolo CAT falhavam porque `registrarAcidente` já emite o protocolo no cadastro, tornando `consolidarCAT` redundante. Corrigido com desvinculação circular e teste concorrente disparando registros simultâneos via CyclicBarrier. |

Com essas correções, todos os fluxos de persistência possuem **evidência de integração verde**.

### 3.3. Execução de 17 de outubro de 2026

Medições na branch `amanda-201`, a partir da `dev` em `64599af`, depois de atualizar os testes desatualizados por mudanças de 10/10 e 15/10 (perfil nulo para Colaborador, agentes de risco e limites obrigatórios na área, devolução que grava manutenção).

| Verificação | Resultado |
| --- | --- |
| Backend, `TESTCONTAINERS_RYUK_DISABLED=true ./mvnw test -Dapi.version=1.44` (PostgreSQL 16 novo por execução) | 987 testes, 0 falhas, 0 erros, 0 ignorados. |
| `npm run lint` | 0 erros, 0 avisos. |
| `npm run build` | Sem erros. |
| Playwright (`--workers=2`) | 162 testes, 162 passam. Inclui a largura de 320 px em `/capacitacoes`, corrigida no cabeçalho comum (`layout.css`). |

### 3.4. Execução de 18 de outubro de 2026

Medições na branch `amanda-189-202`, a partir da `dev` em `1de52b2`, depois de incluir a verificação de acessibilidade da issue #202. O backend não foi alterado.

| Verificação | Resultado |
| --- | --- |
| `npm run lint` | 0 erros, 0 avisos. |
| `npm run build` | Sem erros. |
| Playwright (`--workers=2`) | 274 testes, 274 passam: os 163 anteriores e os 111 de `acessibilidade.spec.ts`. |

### 3.5. Execução de 6 e 7 de dezembro de 2026 (aceite, #350)

Linha de base: `dev` em `a2e75d4a` (06/12/2026), com as entregas de verificação já mescladas: CI do GitHub Actions ([#345](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/345), PR #351), suíte E2E real da web ([#348](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/348), PR #353) e integração real do app ([#349](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/349), PR #355). As três issues seguem abertas porque as PRs foram para `dev`, e as palavras de fechamento só agem ao chegar em `main`.

| Verificação | Resultado |
| --- | --- |
| CI, execução 47714595918 sobre `a2e75d4a`, job "Backend (verify + cobertura)" | 1508 testes, 0 falhas, 0 erros, 0 ignorados. |
| CI, job "E2E real (Docker Compose + Playwright)" | 2 testes, 2 passam (`jornada-completa.spec.ts`, Gestor e Supervisor). |
| CI, job "Mobile (analyze, test)" | 602 testes, 602 passam. |
| CI, job "Frontend (lint, build, Playwright)" | 329 testes, 329 passam. |
| Local, `docker compose up -d --build` e jornada E2E real com prints | 2 testes, 2 passam, contra `http://localhost:5173`. |
| Local, integração real do app no emulador (Android API 37) | 5 testes, 5 passam (Gestor, Supervisor, 401, 409 e 422). |
| [Roteiro de aceite manual](roteiro-aceite-manual.md), web e app | Web: 35 de 36 passos OK, G24 falhou ([#357](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/357)). App: 28 de 36 OK e 8 verificados por teste em vez da tela (`N/A pela tela`). Acessibilidade no app: A01 falhou ([#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356)); A02 a A07 (TalkBack) pendentes de execução humana. |

O log do CI não traz o percentual de cobertura do backend: o relatório do JaCoCo fica no artefato da execução.

## 4. Resumo das lacunas

1. Testes de persistência de ocorrências e planos de ação corrigidos (3.2).
2. A integração PostgreSQL não roda no ambiente padrão com Docker 29 (Testcontainers 1.20.4); requer contorno via `-Dsafeplace.test.datasource.url`, daemon compatível ou `-Dapi.version=1.44` com `TESTCONTAINERS_RYUK_DISABLED=true` (3.3).
3. RNF05: imutabilidade no banco e retenção de 5 anos sem evidência física de infraestrutura. RNF11: verificação WCAG automatizada sem violações (3.4), com teste em leitor de tela real pendente. RNF08: escopo offline somente leitura.
4. RF21 possui tela no painel do gestor (`ProjecoesPainel.tsx` em `/emprestimos`). RF07 possui modelo UC07 aprovado (#97). RF23 grava autoria via `LogAuditoria` em `UsuarioService` (#121); primeiro Gestor (seed) permanece fora do escopo MVP.
5. Lint, build e Playwright do frontend passam desde 17/10/2026 (3.3).
6. Aceite de 07/12/2026 (3.5): todos os RF `Deve ter` passaram pela tela na web. Ficam abertos a consulta offline de EPIs na web (RNF08, [#357](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/357)), o selo de notificações em 200% no app (RNF11, [#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356)) e o TalkBack no aparelho (RNF11, A02 a A07 do roteiro).
7. Parte dos passos do app foi verificada por teste, e não pelo formulário no aparelho (G02 cadastro, G03, G04, G06 saída, G09, G20, S02 cadastro e S07 no roteiro): pela integração real ou por testes de validação e de widget.
