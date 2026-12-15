# SafePlace mobile (Flutter)

Cliente Android e iOS do SafePlace. Usa o mesmo backend do projeto (`/api`), sem alterações nele. Preparação da máquina (Flutter SDK, Android Studio, emulador e Docker): `docs/flutter/configuracao-ambiente.md`.

## Como rodar

1. Suba o banco e o backend na raiz do repositório, com o `.env` da `JWT_SECRET` criado como manda o `README.md` da raiz: `docker compose up -d postgres` e `docker compose up -d --build backend`. A API fica em `http://localhost:8080/api` (Swagger em `/docs`).
2. Abra um emulador Android (Android Studio, Device Manager) ou conecte um celular com a depuração USB ligada; confira com `flutter devices`.
3. Em `mobile/`, instale as dependências e rode o app:

```bash
flutter pub get
flutter run                                                   # emulador Android, API em 10.0.2.2:8080
flutter run --dart-define=API_URL=http://localhost:8080/api   # celular por USB, após adb reverse tcp:8080 tcp:8080
flutter run --dart-define=API_URL=http://192.168.0.10:8080/api # celular no mesmo Wi-Fi: IP da máquina, porta 8080 liberada no firewall
```

`API_URL` é lida em `lib/core/config.dart` no build (`--dart-define`), não em tempo de execução: para trocar o servidor, rode ou gere o APK de novo. O padrão `10.0.2.2` é o `localhost` da máquina visto de dentro do emulador Android. iOS só compila em macOS com Xcode.

Antes de abrir o PR:

```bash
dart format . && flutter analyze && flutter test
```

### Contas de demonstração

A migração V17 do backend cria as contas locais. A senha, a mesma para os dois perfis com acesso, está no primeiro comentário de `backend/src/main/resources/db/migration/V17__inserir_usuarios_demonstracao.sql`, como no `frontend/README.md` (seção "Primeiro acesso").

| Perfil | E-mail | No app |
| --- | --- | --- |
| Gestor de Segurança | `gestor.demo@safeplace.com` | Todos os módulos, cadastros e alertas |
| Supervisor | `supervisor.demo@safeplace.com` | Consulta, relatos, colaboradores, empréstimos, alocações e relatórios; sem alertas nem cadastros exclusivos do Gestor |
| Colaborador | `colaborador.demo@safeplace.com` | Sem acesso (não tem senha, RF23) |

## Estrutura

```
lib/
  app/        composição: router, menu por perfil, casca e ligações (dependencias.dart)
  core/       config, cliente HTTP, erros, sessão; não importa nenhuma feature
  shared/     widgets e cache offline (#316)
  features/<modulo>/
    domain/        interfaces (portas) e validação local
    data/          modelos (X.ler) e implementações que chamam a API
    presentation/  telas e diálogos
```

Regras de dependência: `features` → `core`; `core` nunca → `features`; só `app/` junta as features. Só `core/api/dio_api_client.dart` conhece o dio.

## Interfaces para as features

**Cliente HTTP** (`core/api/api_client.dart`): dependa da interface `ApiClient`, lida pelo `apiClientProvider` (`core/api/api_client_provider.dart`). Os métodos (`get`, `post`, `put`, `patch`, `delete`) recebem caminhos relativos a `/api`, devolvem o corpo JSON sem tipo e lançam `FalhaApi` (`status`, `corpo`; `status` nulo = sem resposta). `baixar` faz o GET de um arquivo e devolve `ArquivoBaixado` (`bytes`, `nome` do `Content-Disposition`, `tipoConteudo`); no erro, o corpo em bytes volta a ser o JSON do backend, para o mapeador de erros ler o `message`. O token vai sozinho; um 401 fora do login encerra a sessão e volta ao login, então a tela não trata 401. Se a feature precisar de algo novo, acrescente o método na interface e no `DioApiClient`.

Cada feature declara a sua porta em `domain/` e a implementa em `data/`, como `Autenticador` e `AutenticacaoApi`:

```dart
// domain/epis_repositorio.dart
abstract interface class EpisRepositorio {
  Future<List<Epi>> listar();
}

// data/epis_api.dart
class EpisApi implements EpisRepositorio {
  const EpisApi(this._client);
  final ApiClient _client;

  @override
  Future<List<Epi>> listar() async =>
      lista(await _client.get('/epis'), Epi.ler, 'Lista de EPIs inválida');
}

final episRepositorioProvider =
    Provider<EpisRepositorio>((ref) => EpisApi(ref.read(apiClientProvider)));
```

**Leitura das respostas** (`core/api/leitura.dart`): `objeto`, `lista`, `listaOuVazia`, `texto`, `textoOuNulo`, `numeroOuNulo`, `dataOuNula` (`LocalDate` ou `LocalDateTime` do backend). Cada modelo tem um `factory X.ler(Object? dado)` que usa essas funções; campo opcional ausente não derruba a tela.

**Mensagens de erro** (`core/api/erros.dart`): cada tela cria o seu descritor e sobrescreve só os status que precisa. 400, 404, 409 e 422 já usam o `message` do backend; falha de rede vira aviso de conexão. Para os campos extras de um 409 ou 422, leia `(erro as FalhaApi).corpo`.

```dart
final _descrever = criarDescritorDeFalha(
  porStatus: {409: usarMensagemDaApi('Já existe um colaborador com esse CPF.')},
  padrao: 'Não foi possível salvar o colaborador.',
);
// catch (erro) { setState(() => _falha = _descrever(erro)); }
```

**Sessão** (`core/sessao/`): `ref.watch(controladorSessaoProvider).value?.sessao` devolve `Sessao` (`token`, `email`, `nome`, `perfil`, `ehGestor`) ou `null`. Use `perfil` para mostrar ou esconder ações; o backend continua sendo quem autoriza. `iniciar(sessao)` abre a sessão (o login chama depois de autenticar) e `sair()` a encerra. O cache offline registra a limpeza da conta sobrescrevendo `limpezaDaContaProvider`.

## Tema e componentes compartilhados (#316)

**Tema** (`shared/tema/`): `AppTheme.claro()` monta o `ThemeData` a partir de `tokens.g.dart`, gerado do `frontend/design-system/tokens.json`. Depois de mudar o `tokens.json`, rode `dart run tool/gerar_tokens.dart`; um teste falha se esquecer. Não use cor nem medida solta nas telas:

- cores do Material: `Theme.of(context).colorScheme` (`primary` é o pinho, `error` o vermelho);
- cores que o Material não tem: `context.cores` (`alerta`, `perigoFundo`, `destaque`, `textoSecundario`...);
- medidas: `TokensDimensoes.space16`, `radius8`, `sizeControl`...;
- texto: `Theme.of(context).textTheme` (`headlineMedium` = Heading MD em Manrope, `bodyLarge` = Body MD em Inter, `labelLarge` = Label MD).

Botões, como no web: `FilledButton` (Primary, confirma), `OutlinedButton` (Secondary), `TextButton` (Quiet, cancela) e `FilledButton(style: AppTheme.botaoPerigo)` (Danger, operação destrutiva).

**Componentes** (`shared/widgets/` e `shared/formularios/`):

| Widget | Para quê |
| --- | --- |
| `Aviso(tom:, titulo:, mensagem:, anunciar:, rotuloAcao:, aoAgir:)` | Resultado de operação, falha com "Tentar novamente", alerta fixo (`TomAviso.info`, `sucesso`, `alerta`, `perigo`) |
| `AvisoOffline(sincronizadoEm:)` | Faixa de modo offline no topo da tela que mostra cache |
| `confirmar(context, titulo:, descricao:, rotuloConfirmar:, aoConfirmar:, descreverFalha:)` | Confirmação antes de descartar, remover ou arquivar; com `aoConfirmar`, executa a operação mostrando carregando e o erro dentro do diálogo |
| `CampoTexto(rotulo:, validador:, erroDoServidor:, linhas:, somenteLeitura:, habilitado:)` | Texto e área de texto; `erroDoServidor` mostra o erro de um 409/422 no campo certo e some quando a pessoa edita |
| `CampoSelecao<T>(rotulo:, opcoes: [(valor:, rotulo:)], aoMudar:)` | Poucas opções fixas (nível de perigo, status) |
| `SeletorComBusca<T>(rotulo:, opcoes:, descrever:, aoMudar:, validator:, carregando:, falha:, termosDeBusca:)` | Listas longas (colaborador, EPI, área): abre uma lista com busca que ignora acentos; `termosDeBusca` busca também o que não aparece na lista (dígitos de um CPF oculto) |
| `ConteudoAssincrono<T>(valor: ref.watch(provider), construir:, vazio:, falha:, aoTentarDeNovo:)` | Os quatro estados de uma consulta: carregando, falha, vazia e com dados |
| `EstadoVazio`, `EstadoCarregando` | Lista sem resultado (com ação opcional) e carregamento com texto |
| `MascaraCpf`, `validarCpf`, `digitosDoCpf`, `ocultarCpf` | CPF `000.000.000-00` na tela, 11 dígitos no envio, mesmas mensagens do web |
| `MascaraData`, `lerData`, `formatarData`, `dataIso`, `hoje` (`shared/formularios/data.dart`) | Data `dd/mm/aaaa` na tela (com máscara e recusa de 31/02), `aaaa-mm-dd` no envio |

**Navegação por perfil** (`app/navegacao.dart`, `app/casca.dart`): o menu é a lista `itensDoMenu`. Cada item tem a rota, o rótulo (com `rotuloSupervisor` quando muda, como "Colaboradores"), os `perfis` que o veem e a issue que entrega a tela. A casca monta o menu lateral pelo perfil, e o router manda ao início quem abre pelo endereço uma rota de outro perfil. Para entregar o seu módulo, troque a `PaginaEmConstrucao` pela sua tela em `_telaDo` (`app/router.dart`); sub-rotas (`/ocorrencias/:id`) entram como `routes:` do `GoRoute` do item.

**Cache offline somente leitura** (`shared/offline/`, RNF08): declare a consulta com `consultarComCache` e mostre com `ConteudoComCache`:

```dart
final episProvider = FutureProvider(
  (ref) => consultarComCache(
    ref,
    chave: 'epis',
    buscar: (api) => api.get('/epis'),
    ler: (json) => lista(json, Epi.ler, 'Lista de EPIs inválida'),
  ),
  retry: (_, _) => null,
);

ConteudoComCache(
  valor: ref.watch(episProvider),
  falha: 'Não foi possível carregar os EPIs.',
  aoTentarDeNovo: () => ref.invalidate(episProvider),
  construir: (epis, somenteLeitura) => ..., // somenteLeitura: desabilite cadastrar/editar
)
```

A resposta é guardada por conta (e-mail + chave) no armazenamento seguro e apagada ao sair ou expirar a sessão. Só quando o servidor **não responde** a tela recebe a cópia, com `somenteLeitura: true` e o `AvisoOffline` em cima. Um 4xx ou 5xx continua sendo erro. Escritas não são guardadas para enviar depois. A tela Início é o exemplo: em modo avião, mostra os dados da conta em cache e desabilita os atalhos de cadastro.

**Catálogo**: em debug, `flutter run --route=/catalogo` abre todos os componentes e seus estados, sem precisar de login. No Git Bash, use `MSYS_NO_PATHCONV=1 flutter run --route=/catalogo`, senão o `/catalogo` vira caminho do Windows. Para testar uma tela com o tema, use `montarComTema(tester, widget)` de `test/shared/apoio_tema.dart`.

**Testes**: `test/apoio.dart` tem `sessaoGestor`, `falhaHttp(status, corpo)` e `ArmazenamentoSessaoEmMemoria`. Teste a classe de `data/` com um mock de `ApiClient` e as telas sobrescrevendo o provider da porta da feature com um mock (`mocktail`), mais `armazenamentoSessaoProvider` com `ArmazenamentoSessaoEmMemoria(sessao)`. `AdaptadorFalso` serve só para testar o `DioApiClient`.

## Usuários, perfil e `ColaboradorPicker` (#317)

`features/usuarios/` entrega o item "Usuários" do menu (rótulo "Colaboradores" para o Supervisor) e "Meu perfil":

- `/usuarios`: o Gestor vê as abas Supervisores (`GET /api/usuarios`, filtrado para `SUPERVISOR`) e Colaboradores; o Supervisor vê só Colaboradores (`GET /api/usuarios/colaboradores?nome=&cpf=`) e não tem como listar nem cadastrar supervisores. A busca por CPF pede os 11 dígitos, porque o backend compara o CPF inteiro.
- Cadastro e edição em tela cheia (`FormularioPessoaPage`), com validação local em `domain/validacao_pessoa.dart` (mesmas mensagens do web). O Colaborador vai sem senha nem perfil; a edição envia só nome, data de nascimento e e-mail, com o CPF somente leitura. O cadastro de Supervisor termina mostrando a `senhaInicial` uma única vez; ela não vai para listas nem para o cache.
- 409 de CPF ou e-mail duplicado e 400 de validação (`campo: mensagem`) aparecem no campo certo (`erroDeCampo`); o resto vai para o aviso do formulário.
- `/perfil`: dados da conta (`GET /api/usuarios/me`) e ações recentes (`GET /api/usuarios/me/historico?limite=`, 20 de início e "Ver mais ações" até 100).
- Todas as leituras usam o cache offline da conta; sem conexão, "Novo" e "Editar" ficam desabilitados com o aviso.

**`ColaboradorPicker`** (`features/usuarios/presentation/colaborador_picker.dart`) é o campo para vincular um colaborador nos formulários de ocorrências (#318), empréstimos (#320), alocações (#324) e capacitações (#325). Carrega os colaboradores uma vez (com cópia offline), mostra o CPF oculto e busca por nome ou CPF, com ou sem máscara e sem acentos. Participa do `Form` como os outros campos:

```dart
ColaboradorPicker(
  rotulo: 'Colaborador envolvido',
  colaboradorId: _colaboradorId,   // escolha inicial por id, como vem nos registros (opcional)
  obrigatorio: true,               // "Escolha o colaborador." no validate()
  aoMudar: (colaborador) => setState(() => _colaboradorId = colaborador?.id),
)
```

Por padrão só oferece colaboradores ativos, como o web na entrega de EPI (`somenteAtivos: false` mostra todos); o já escolhido em `colaboradorId` aparece mesmo inativo, para a edição de um registro antigo não perder o vínculo. `validador:` troca a regra de obrigatoriedade. A tela de exemplo (`ExemploColaboradorPickerPage`, só em debug) abre pelo catálogo, em "Componentes das features", ou em `/usuarios/exemplo-seletor`; ela pede login, porque usa a API.

## Relatórios (#326)

`features/relatorios/` entrega o item "Relatórios" do menu, para Gestor de Segurança e Supervisor (matriz do `SecurityConfig`):

- Escolha do relatório (acidentes e incidentes, treinamentos e certificações, áreas de maior risco) e do período: mensal (`mm/aaaa`), anual ou personalizado (data inicial e final). A validação local fica em `domain/validacao_periodo.dart`, com as regras do `PeriodoRelatorioValidador`: datas obrigatórias, início não posterior ao fim e no máximo um ano. O backend valida de novo.
- **Pré-visualizar** chama `GET /api/relatorios/{tipo}?inicio=&fim=` e mostra os indicadores em cartões e cada seção em tabela, com barra proporcional na coluna "Total" ou "Quantidade". Período sem dados mostra o aviso "Nenhum registro neste período." e as tabelas vazias, sem erro.
- **Baixar PDF** e **Baixar CSV** chamam `GET /api/relatorios/{tipo}/arquivo?formato=` pelo `ApiClient.baixar`. O arquivo é salvo na pasta de documentos do app (`shared/arquivos/arquivos_do_aparelho.dart`, com `path_provider`) e abre em seguida no aplicativo do sistema que lê o formato (`open_filex`, pedido "abrir" do sistema): leitor de PDF, planilha. Depois do download, **Abrir** reabre e **Compartilhar** leva à folha de compartilhamento (`share_plus`) para enviar por e-mail, Drive ou Bluetooth, sem baixar de novo. Sem aplicativo para o formato (comum com CSV), a tela avisa e sugere compartilhar. A pasta é privada porque os relatórios trazem nomes de colaboradores; o manifesto Android remove as permissões de mídia que o `open_filex` declara, porque o app só abre arquivos da própria pasta.
- Offline (RNF08): a pré-visualização mostra a cópia local da conta com o `AvisoOffline`, e o download fica desabilitado com o aviso "Download indisponível sem conexão", porque o arquivo é gerado pelo servidor e a emissão vai para a trilha de auditoria. A tela reconhece a falta de conexão pela cópia local, pela pré-visualização sem resposta ou pelo próprio download sem resposta; "Tentar de novo" libera os botões. Falha ao gravar no aparelho tem mensagem própria, que não culpa o servidor.

Nos testes, sobrescreva `arquivosDoAparelhoProvider` com `ArquivosEmMemoria` (`test/features/relatorios/apoio_relatorios.dart`) para não tocar no disco nem no canal nativo.

## Testes de fumaça (#326)

Os cenários ficam em `test/fumaca/cenarios_de_fumaca.dart`. Cada perfil faz login e uma ação em cada módulo: o Gestor solicita a análise de projeção em Alertas (#322); os dois abrem o detalhe de uma ocorrência, de um EPI, de uma área de risco, de uma tarefa e das capacitações de um colaborador; registra a devolução de um empréstimo; busca colaboradores por nome; pré-visualiza e baixa um relatório (PDF para o Gestor, CSV para o Supervisor); consulta o perfil e sai. Também conferem o menu por perfil (alertas e cadastros de capacitação só do Gestor), 401 (senha errada e sessão expirada que volta ao login), 409 (CPF duplicado no campo), 422 (alocação bloqueada com os motivos) e o modo offline com escrita e download desabilitados, nos dois perfis. Ao fim de cada cenário a suíte exige que toda chamada das telas tenha tido resposta, para nenhuma tela passar mostrando erro.

O app roda inteiro (router, casca, sessão, `DioApiClient` com o interceptador de 401, cache offline e telas); só a rede é trocada por `ServidorDeFumaca` (`test/fumaca/servidor_de_fumaca.dart`), um `HttpClientAdapter` que responde como o backend com os dados de exemplo dos testes de cada módulo. Assim a suíte é determinística e não grava nada no banco de desenvolvimento.

```bash
flutter test test/fumaca                                        # junto com a suíte, sem aparelho
flutter test integration_test/fumaca_test.dart -d emulator-5554 # mesmos cenários simulados no emulador ou celular (id de flutter devices)
```

### Integração real contra o backend (#349)

`integration_test/integracao_real_test.dart` reaproveita os cenários de `test/fumaca/cenarios_de_fumaca.dart` contra o backend real (`PostgreSQL` + `Spring Boot`), usando as contas de demonstração da migração V17 (Gestor e Supervisor). No `setUpAll`, a suíte autentica na API real e cria uma massa própria com sufixo único por execução (suportando banco recém-criado e reexecuções) para validar todos os módulos nos dois perfis, além de 401, 409 (CPF duplicado) e 422 (alocação bloqueada). Sessão expirada forçada e queda simulada de rede continuam cobertas pelo `ServidorDeFumaca` em `integration_test/fumaca_test.dart`.

1. **Subir a pilha (`docker-compose.yml`)** na raiz do repositório (com o `.env` da `JWT_SECRET` criado como manda o `README.md` da raiz):

```bash
docker compose up -d --build postgres backend
```

Aguarde o backend responder em `http://localhost:8080/v3/api-docs` (as migrações do Flyway, incluindo a V17 das contas de demonstração, rodam na subida).

2. **Criar e iniciar o emulador Android** (preparação completa do SDK e licenças em `docs/flutter/configuracao-ambiente.md`):
   - No Android Studio, abra **Device Manager > Create Virtual Device**, escolha um perfil Pixel com imagem `x86_64` (API 34 ou superior) e inicie o aparelho — ou inicie um AVD já criado com `flutter emulators` e `flutter emulators --launch <id-do-emulador>`.
   - Confira o identificador do emulador conectado (por exemplo, `emulator-5554`):

```bash
flutter devices
```

3. **Executar a suíte de integração real** em `mobile/`:

```bash
flutter pub get
flutter test integration_test/integracao_real_test.dart \
  --dart-define=API_URL=http://10.0.2.2:8080/api \
  -d emulator-5554
```

Para celular físico por USB, execute `adb reverse tcp:8080 tcp:8080` e troque `API_URL` para `http://localhost:8080/api` e `-d` pelo ID listado em `flutter devices`. Para zerar os dados gerados no banco local após os testes, derrube a pilha com `docker compose down -v`.

