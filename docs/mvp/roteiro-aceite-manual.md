# Roteiro de aceite manual (web e app)

Issue [#350](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/350). Verificação final antes de mesclar `dev` em `main`.

Este roteiro confere, pela interface, os requisitos do MVP nas duas frentes de uso: a web (`frontend/`) e o app Android (`mobile/`). Ele complementa os testes automatizados registrados na [matriz de rastreabilidade](matriz-rastreabilidade-evidencias.md): aqui o objetivo é ver o sistema funcionando de ponta a ponta, do jeito que o Gestor de Segurança e o Supervisor o usam.

## 1. Ambiente

| Item | Valor |
| --- | --- |
| Pilha | `docker-compose.yml` (PostgreSQL, backend e frontend), imagens reconstruídas com `docker compose up -d --build` |
| Versão | `dev` em `a2e75d4a` (06/12/2026) |
| Web | `http://localhost:5173`, Google Chrome, janela 1344 x 960 |
| App | Emulador Android (Medium Phone, API 37), APK de depuração com `--dart-define=API_URL=http://10.0.2.2:8080/api` |
| Contas | `gestor.demo@safeplace.com` e `supervisor.demo@safeplace.com`, senha no primeiro comentário da migração `V17` |
| Banco | Volume `safeplace_pgdata`, só com as contas de demonstração antes da execução. Os passos criam os próprios dados, na ordem abaixo |

Como ler a tabela:

- **Requisito** liga o passo ao RF/RNF, ao caso de uso (UC) e à história (US).
- **Resultado web** e **Resultado app** registram o que aconteceu: `OK`, `FALHA (#issue)` ou `N/A` com o motivo. `N/A pela tela` indica que o app não refez o passo pelo formulário; a célula cita o teste que cobre o comportamento.
- **Print** aponta para `evidencias/<frente>/<perfil>/<passo>.png`. Um passo pode ter mais de um print (`G17-triagem`, `G24-epis`).
- Os nomes do roteiro ("Luva ACE", "SET-ACE") são ilustrativos. Na execução de 07/12 a web cadastrou os dados com o sufixo `901oy` gerado pela jornada E2E (`Capacete E2E 901oy`, área `AR-901OY`, colaboradores `Carlos E2E 901oy` e `Marina E2E 901oy`, tarefa `Solda em altura E2E 901oy`). O app consultou e alterou esses mesmos registros.

## 2. Roteiro do Gestor de Segurança

A ordem importa: cada passo usa o que os anteriores cadastraram (setor, EPI, área, colaborador, capacitação, tarefa, ocorrência, plano, empréstimo).

| ID | Requisito | Ação e dados de entrada | Resultado esperado | Resultado web | Resultado app | Print |
| --- | --- | --- | --- | --- | --- | --- |
| G01 | RNF03; UC13 | Entrar com `gestor.demo@safeplace.com` | Tela inicial com o nome e o perfil "Gestor de Segurança"; menu com Usuários e Alertas | OK | OK | [web](evidencias/web/gestor/G01.png), [app](evidencias/app/gestor/G01.png), [menu](evidencias/app/gestor/G01-menu.png) |
| G02 | RF23; UC13; US23 | Cadastrar supervisor: nome "Supervisor ACE", CPF válido, nascimento 10/05/1990, e-mail `supervisor.ace@safeplace.test` | Cadastro salvo; a senha inicial aparece uma única vez | OK (senha mascarada no print) | OK na consulta da lista; cadastro N/A pela tela, coberto pela integração real (`integracao_real_test.dart`) | [web](evidencias/web/gestor/G02.png), [app](evidencias/app/gestor/G02-G03.png) |
| G03 | RF23; UC13; US24 | Cadastrar colaborador: nome "Colaborador ACE", CPF válido, nascimento 20/08/1995, sem e-mail | Colaborador na lista, sem campos de senha ou perfil | OK | N/A pela tela; coberto pela integração real (`integracao_real_test.dart`) | [web](evidencias/web/gestor/G03.png) |
| G04 | RF23; US24 | Repetir o cadastro com CPF `111.111.111-11` | Recusado com "CPF inválido: confira os dígitos."; nada é gravado | OK | N/A pela tela; coberto por `cpf_test.dart` e `validacao_pessoa_test.dart` | [web](evidencias/web/gestor/G04.png) |
| G05 | RF03; UC06; US03 | Cadastrar EPI "Luva ACE", CA válido por um ano, estoque mínimo 5 | EPI no catálogo, situação disponível | OK | OK | [web](evidencias/web/gestor/G05.png), [app](evidencias/app/gestor/G05.png) |
| G06 | RF03; UC06; US03 | Entrada de 20 unidades da "Luva ACE"; depois tentar saída de 100 | Saldo 20 com o operador no histórico; a saída acima do saldo é recusada por saldo insuficiente | OK: "A saída não pode superar o saldo disponível (15)." | OK na entrada (histórico de movimentações); saída acima do saldo N/A pela tela, coberta por `validacao_epis_test.dart` | [entrada](evidencias/web/gestor/G06.png), [saída recusada](evidencias/web/gestor/G06-saida.png), [app](evidencias/app/gestor/G06-G07.png) |
| G07 | RF04; UC01; US04 | Registrar manutenção da "Luva ACE" com descrição | Manutenção no histórico do EPI | OK | OK: manutenção feita na web aparece no histórico do app | [web](evidencias/web/gestor/G07.png), [app](evidencias/app/gestor/G07.png) |
| G08 | RF05; UC03; US05 | Cadastrar setor "Setor ACE" e área "SET-ACE" (perigo Alto, agente "Ruído", limites, EPI obrigatório "Luva ACE") | Área listada com o nível em texto e o EPI vinculado | OK | OK | [web](evidencias/web/gestor/G08.png), [app](evidencias/app/gestor/G08.png) |
| G09 | RF05; UC03 (RN1) | Cadastrar área sem EPI obrigatório | Recusado: área de risco exige ao menos um EPI obrigatório | OK: "A área de risco exige ao menos um EPI obrigatório para acesso." | N/A pela tela; coberto por `validacoes_test.dart` de áreas ("recusa cadastro quando falta campo obrigatório ou EPI") | [web](evidencias/web/gestor/G09.png) |
| G10 | RF09; US09 | Registrar inspeção da "SET-ACE" com um item conforme e um não conforme | Inspeção no histórico da área, com "1 não conformidade" | OK: 2 itens verificados, 1 não conformidade | OK: "1 não conformidade" no histórico da área | [web](evidencias/web/gestor/G10.png), [app](evidencias/app/gestor/G10.png) |
| G11 | RF06; UC11; US06 | Cadastrar tarefa "Tarefa ACE" e classificar como Alto | Tarefa na matriz com o nível em texto; histórico registra a classificação | OK | OK | [web](evidencias/web/gestor/G11.png), [app](evidencias/app/gestor/G11.png) |
| G12 | RF12; UC08; US12 | Associar "Luva ACE" como EPI obrigatório da "Tarefa ACE" | EPI listado nas exigências da tarefa | OK | OK | [web](evidencias/web/gestor/G12.png), [app](evidencias/app/gestor/G12.png) |
| G13 | RF10; UC02; US10 | Exigir a certificação na "Tarefa ACE"; tentar cadastrar para "Colaborador ACE" uma certificação já vencida | Colaborador sem a certificação aparece com pendência | OK: exigência definida; a certificação com vencimento passado é recusada ("A data de vencimento deve ser posterior a hoje."), então o caso testado é o da certificação ausente (ver observação 5) | OK: alertas de capacitação | [web](evidencias/web/gestor/G13.png), [recusa](evidencias/web/gestor/G13-vencida-recusada.png), [app](evidencias/app/gestor/G13.png) |
| G14 | RF10; UC02 (exceção I) | Alocar "Colaborador ACE" na "Tarefa ACE" | Alocação bloqueada, com o motivo da capacitação ausente ou vencida | OK: HTTP 422 e "Alocação impedida por capacitação" | OK: "Alocação bloqueada por pendências normativas de capacitação" | [web](evidencias/web/gestor/G14.png), [app](evidencias/app/gestor/G14.png) |
| G15 | RF01; RF02; RF13; UC05; US01; US02; US13 | Registrar acidente na "SET-ACE" com "Colaborador ACE", causa Falha de EPI, gravidade Alta | Acidente registrado com protocolo CAT gerado pelo servidor | OK: `CAT-2026-12-0001` | OK: acidente e protocolo na lista | [web](evidencias/web/gestor/G15.png), [app](evidencias/app/gestor/G15-G16.png) |
| G16 | RF16; UC05; US16 | Registrar incidente na "SET-ACE" com situação de risco e potencial de dano | Incidente registrado, sem protocolo CAT | OK | OK: incidente na lista | [web](evidencias/web/gestor/G16.png), [app](evidencias/app/gestor/G15-G16.png) |
| G17 | RF07; UC07; US07 | No acidente: enviar para triagem; criar ação preventiva com prazo em 10 dias e responsável "Colaborador ACE" | Situação "Em triagem"; ação aberta no plano | OK, com um setor como responsável em vez do colaborador (os dois tipos são aceitos) | OK: situação e plano no detalhe | [triagem](evidencias/web/gestor/G17-triagem.png), [web](evidencias/web/gestor/G17.png), [app](evidencias/app/gestor/G17-detalhe.png) |
| G18 | RF07; UC07 | Prorrogar a ação com justificativa; depois concluí-la | Prorrogação no histórico; ação concluída | OK | OK: ação concluída no plano | [conclusão](evidencias/web/gestor/G18.png), [prorrogação](evidencias/web/gestor/G18-prorrogacao.png), [app](evidencias/app/gestor/G17-G18.png) |
| G19 | UC05 | Arquivar o incidente (enviar para triagem antes) | Situação "Arquivada", sem opção de edição | OK (ver observação 2) | OK: sem "Editar dados" nem "Arquivar" | [web](evidencias/web/gestor/G19.png), [app](evidencias/app/gestor/G19.png) |
| G20 | RF11; UC12; US11 | Emprestar "Luva ACE" ao "Colaborador ACE" com termo de cautela; depois registrar a devolução em bom estado | Empréstimo em posse; após a devolução, saldo do estoque volta | OK: termo de cautela e devolução | OK na consulta da lista; entrega e devolução N/A pela tela, cobertas pela integração real | [entrega](evidencias/web/gestor/G20-entrega.png), [web](evidencias/web/gestor/G20.png), [app](evidencias/app/gestor/G20.png) |
| G21 | RF21; UC10; US21 | Consultar a projeção de substituição dos EPIs | Projeção da "Luva ACE" com data estimada, ou a pendência com o motivo | OK: "Análise concluída" | OK: lista de reposição vazia, sem EPI em alerta | [web](evidencias/web/gestor/G21.png), [app](evidencias/app/gestor/G21.png), [alertas](evidencias/app/gestor/G21-alertas.png) |
| G22 | RF18; US18 | Emitir o relatório de acidentes do ano corrente; baixar PDF e CSV | Pré-visualização com o acidente de G15; arquivos gerados | OK: PDF começa com `%PDF-`, CSV com o título | OK: pré-visualização | [web](evidencias/web/gestor/G22.png), [app](evidencias/app/gestor/G22.png) |
| G23 | RNF05 | Abrir "Meu perfil" | Ações recentes com os cadastros e alterações feitos neste roteiro | OK | OK: "Minhas ações recentes" com a emissão do relatório | [web](evidencias/web/gestor/G23.png), [app](evidencias/app/gestor/G23.png) |
| G24 | RNF08 | Com dados já consultados, desligar a rede e abrir EPIs e o detalhe do acidente | Dados da cópia local com aviso de modo offline; cadastros e alterações desabilitados | FALHA ([#357](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/357)): EPIs mostra "Não foi possível carregar o estoque de EPIs."; a lista de ocorrências funciona | OK: aviso offline, "Alterações no plano indisponíveis sem conexão" | [web EPIs](evidencias/web/gestor/G24-epis.png), [web ocorrências](evidencias/web/gestor/G24-ocorrencias.png), [app EPIs](evidencias/app/gestor/G24-epis.png), [app ocorrências](evidencias/app/gestor/G24-ocorrencias.png), [app detalhe](evidencias/app/gestor/G24-detalhe.png) |
| G25 | RNF03 | Sair | Volta ao login com o aviso de saída | OK | OK: confirmação e "Você saiu do SafePlace" | [web](evidencias/web/gestor/G25.png), [app confirmação](evidencias/app/gestor/G25-confirmacao.png), [app](evidencias/app/gestor/G25.png) |

## 3. Roteiro do Supervisor

Usa os dados criados pelo Gestor.

| ID | Requisito | Ação e dados de entrada | Resultado esperado | Resultado web | Resultado app | Print |
| --- | --- | --- | --- | --- | --- | --- |
| S01 | RNF03; UC13 | Entrar com `supervisor.demo@safeplace.com` | Tela inicial com o perfil "Supervisor"; menu com "Colaboradores" e sem Alertas | OK | OK | [web](evidencias/web/supervisor/S01.png), [app](evidencias/app/supervisor/S01.png), [menu](evidencias/app/supervisor/S01-menu.png) |
| S02 | RF23; UC13; US24 | Cadastrar colaborador "Colaborador ACE 2" | Colaborador salvo, sem conta | OK | OK na consulta da lista, sem conta nem senha; cadastro N/A pela tela, coberto pela integração real | [web](evidencias/web/supervisor/S02.png), [app](evidencias/app/supervisor/S02.png) |
| S03 | RNF03 | Tentar abrir a gestão de supervisores e as inspeções | Opções ausentes; acesso direto pelo endereço é recusado ou redirecionado | OK: `/usuarios` sem a aba Supervisores; `/areas-risco` sem Inspeções | OK: sem as abas | [usuários](evidencias/web/supervisor/S03-usuarios.png), [áreas](evidencias/web/supervisor/S03-areas.png), [app](evidencias/app/supervisor/S03-S08-areas.png) |
| S04 | RF16; UC09; US16 | Relatar incidente na "SET-ACE" envolvendo "Colaborador ACE 2" | Incidente registrado pelo Supervisor | OK | OK: "Registrada por Supervisor Demonstração" | [web](evidencias/web/supervisor/S04.png), [app](evidencias/app/supervisor/S04-S06.png) |
| S05 | UC09 | Abrir a lista de ocorrências | Só os relatos registrados pelo próprio Supervisor | OK | OK: 3 de 6 ocorrências | [web](evidencias/web/supervisor/S05.png), [app](evidencias/app/supervisor/S05.png) |
| S06 | RF07; UC07 | Abrir o detalhe de uma ocorrência com plano | Plano visível, sem botões de alteração | OK: sem "Enviar para triagem" | OK: sem botões do Gestor | [web](evidencias/web/supervisor/S06.png), [app](evidencias/app/supervisor/S04-S06.png) |
| S07 | RF11; UC12 | Emprestar "Luva ACE" ao "Colaborador ACE 2" e devolver | Empréstimo e devolução registrados pelo Supervisor | OK | OK na consulta da lista; entrega e devolução N/A pela tela, cobertas pela integração real | [web](evidencias/web/supervisor/S07.png), [app](evidencias/app/supervisor/S07.png) |
| S08 | RF05; RF06; UC03; UC11 | Consultar áreas de risco e tarefas | Consulta liberada, sem cadastrar nem editar | OK | OK | [áreas](evidencias/web/supervisor/S08-areas.png), [tarefas](evidencias/web/supervisor/S08-tarefas.png), [exigências](evidencias/web/supervisor/S08-exigencias.png), [app](evidencias/app/supervisor/S03-S08-areas.png) |
| S09 | RF10; UC02 | Consultar capacitações de um colaborador sem a certificação exigida | Situação das certificações e o impedimento para a tarefa visíveis | OK: "Sem certificações cadastradas", pendências e "Alocação impedida" | OK: situação das certificações | [web](evidencias/web/supervisor/S09.png), [app](evidencias/app/supervisor/S09.png) |
| S10 | RF18 | Emitir o relatório de treinamentos | Pré-visualização gerada | OK: relatório de treinamentos e certificações | OK: relatório de treinamentos e certificações | [web](evidencias/web/supervisor/S10.png), [app](evidencias/app/supervisor/S10.png) |
| S11 | RNF03 | Sair | Volta ao login | OK | OK | [web](evidencias/web/supervisor/S11.png), [app](evidencias/app/supervisor/S11.png) |

## 4. Acessibilidade no aparelho (RNF11, pendência da #335)

| ID | Requisito | Ação | Resultado esperado | Resultado app | Print |
| --- | --- | --- | --- | --- | --- |
| A01 | RNF11 | Fonte do sistema em 200% (`adb shell settings put system font_scale 2.0`): login, Início, menu, lista de ocorrências, detalhe com plano, formulário de nova ação | Nenhum texto cortado nem sobreposto; telas roláveis | FALHA ([#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356)): o selo de avisos cobre o sino. O resto das telas rola sem corte | [login](evidencias/app/acessibilidade/A01-login.png), [início](evidencias/app/acessibilidade/A01-inicio.png), [menu](evidencias/app/acessibilidade/A01-menu.png), [lista](evidencias/app/acessibilidade/A01-ocorrencias.png), [lista rolada](evidencias/app/acessibilidade/A01-ocorrencias-2.png), [detalhe](evidencias/app/acessibilidade/A01-detalhe.png), [plano](evidencias/app/acessibilidade/A01-detalhe-plano.png), [nova ação](evidencias/app/acessibilidade/A01-nova-acao.png) |
| A02 | RNF11 | TalkBack ligado: entrar no app | Campos anunciados com o rótulo; erro de login anunciado | Pendente: execução humana | `A02` |
| A03 | RNF11 | TalkBack: abrir o menu e navegar até Ocorrências | Cada item anunciado com o nome; item atual anunciado como selecionado | Pendente: execução humana | `A03` |
| A04 | RNF11 | TalkBack: percorrer a lista de ocorrências | Cada cartão anunciado com tipo, data e situação | Pendente: execução humana | `A04` |
| A05 | RNF11 | TalkBack: enviar a nova ação vazia | Erros dos campos anunciados | Pendente: execução humana | `A05` |
| A06 | RNF11 | TalkBack: abrir e cancelar a confirmação de arquivamento | Título e botões do diálogo anunciados; foco volta à tela | Pendente: execução humana | `A06` |
| A07 | RNF11 | TalkBack: sair | Botão "Sair" anunciado; aviso de saída lido no login | Pendente: execução humana | `A07` |

A02 a A07 dependem de ouvir o leitor de tela, o que a execução automatizada não faz. Para executar: no emulador de 07/12 o TalkBack já está instalado (num aparelho físico, instalar o "Android Accessibility Suite"); ligar o TalkBack em Configurações > Acessibilidade, seguir cada linha com gestos de deslizar e toque duplo e salvar o print em `evidencias/app/acessibilidade/<ID>.png`. A árvore de semântica que o TalkBack lê já foi conferida nos testes `test/app/acessibilidade_test.dart`: os rótulos usados acima aparecem como `content-desc` no dump do `uiautomator` desta execução (por exemplo, "Abrir menu de navegação" e "Notificações: 6 avisos pendentes").

## 5. Execução

| Item | Valor |
| --- | --- |
| Data | 07/12/2026 |
| Versão | `dev` em `a2e75d4a`, pilha do `docker-compose.yml` com imagens reconstruídas |
| Executado por | Claude Code, em sessão conduzida por Iuri da Silva Fernandes; cada print e cada texto da tela foram conferidos na sessão |
| Web | Jornada da suíte E2E real (`frontend/tests-e2e/jornada-completa.spec.ts`, 2 testes passaram) com prints em cada passo, mais duas rodadas para os passos que ela não cobre ou cobre de outro jeito (G04, G06 saída, G07, G09, G10, G13, G16, G18 prorrogação, G19, G23, G24, S03, S05, S09, S10). As specs de captura foram temporárias e não fazem parte do repositório |
| App, integração | `flutter test integration_test/integracao_real_test.dart -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:8080/api`: 5 testes passaram (Gestor, Supervisor, 401, 409 e 422) |
| App, telas | Navegação pelo APK de depuração no emulador, com prints por `adb exec-out screencap` e textos conferidos pelo `uiautomator dump`. Onde a célula diz `N/A pela tela`, o app não refez o cadastro pelo formulário |
| Prints | Reduzidos para paleta de 256 cores; os do app, para 540 px de largura |

Resumo:

| Roteiro | OK | FALHA | N/A pela tela (app) | Pendente |
| --- | --- | --- | --- | --- |
| Gestor, web (25 passos) | 24 | 1 (G24) | | |
| Gestor, app (25 passos) | 19 | | 6 (G02 cadastro, G03, G04, G06 saída, G09, G20 entrega e devolução) | |
| Supervisor, web (11 passos) | 11 | | | |
| Supervisor, app (11 passos) | 9 | | 2 (S02 cadastro, S07) | |
| Acessibilidade no app (7 passos) | | 1 (A01) | | 6 (A02 a A07) |

Falhas:

- [#356](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/356): selo de notificações cobre o sino com fonte em 200% (A01, baixa severidade).
- [#357](https://github.com/yIuriy/rp-iv-grupo03-safeplace/issues/357): na web, a consulta offline só cobre Áreas de risco e Ocorrências; EPIs mostra erro sem rede (G24).

Observações (não são falha diante dos requisitos, ficam para o grupo decidir):

1. A primeira execução da integração no emulador falhou porque o emulador fechou durante o build; depois de reiniciado, os 5 testes passaram. Antes disso, o Gradle não apagava o cache de CMake do pacote `jni` (`.cxx` no cache do pub) com um daemon antigo aberto; `./gradlew --stop` e a remoção da pasta resolveram.
2. O Gestor arquiva uma ocorrência que ainda tem ação aberta no plano (G19). Nenhum RF ou UC proíbe isso, e o aviso diz que o plano é preservado, mas a ação fica aberta numa ocorrência encerrada.
3. Na web offline (G24), além de EPIs, os filtros de setor e colaborador da lista de ocorrências mostram "Não foi possível carregar". Incluído na #357.
4. O app mostra a manutenção de G07 como "Tipo não informado": o formulário web não pede o tipo, e o app exibe o que o servidor devolve.
5. Não dá para cadastrar uma certificação já vencida (G13): o formulário exige vencimento posterior a hoje. Uma certificação só fica vencida com o passar do tempo, e o histórico de certificações antigas não entra. Se o UC02 previr o cadastro retroativo, isso vira ajuste.
6. A inspeção de G10 ficou registrada duas vezes, porque uma rodada de captura foi reexecutada depois de falhar em outro passo.

Lacunas:

- A02 a A07 (TalkBack) aguardam execução humana. O TalkBack está instalado no emulador e liga por `adb`, mas o texto falado não aparece no log, então a verificação depende de alguém ouvir os anúncios.
- Os passos do app marcados `N/A pela tela` (G02 cadastro, G03, G04, G06 saída, G09, G20, S02 cadastro, S07) não têm print do formulário no aparelho; o comportamento está coberto pelos testes citados em cada célula.
