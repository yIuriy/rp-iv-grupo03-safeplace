// Cenários da suíte de fumaça (#326, #349), com Gestor de Segurança e Supervisor: login, uma ação
// por módulo, 401 (senha errada e sessão expirada), 409, 422 e modo offline.
//
// Rodam por três pontos de entrada:
// - `test/fumaca/fumaca_test.dart` (no `flutter test`, com `ServidorDeFumaca`);
// - `integration_test/fumaca_test.dart` (no emulador/celular, com `ServidorDeFumaca`);
// - `integration_test/integracao_real_test.dart` (no emulador contra o backend real).
//
// O app é montado inteiro (`SafePlaceApp`, router, casca, `DioApiClient`). No modo simulado,
// apenas a rede é trocada pelo `ServidorDeFumaca`; no modo real, `DioApiClient` fala com `baseUrl`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/app/dependencias.dart';
import 'package:safeplace/app/router.dart';
import 'package:safeplace/core/api/api_client_provider.dart';
import 'package:safeplace/core/api/dio_api_client.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/controlador_sessao.dart';
import 'package:safeplace/main.dart';
import 'package:safeplace/shared/arquivos/arquivos_do_aparelho.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../apoio.dart';
import '../features/relatorios/apoio_relatorios.dart' show ArquivosEmMemoria;
import '../shared/apoio_offline.dart';
import 'servidor_de_fumaca.dart';

/// Massa de dados esperada pelos cenários da suíte de fumaça, no servidor simulado ou real.
class DadosDeFumaca {
  const DadosDeFumaca({
    this.nomeGestor = 'Gestor Demonstração',
    this.nomeSupervisor = 'Supervisor Demonstração',
    required this.textoNotificacao,
    required this.ocorrenciaDescricao,
    required this.ocorrenciaRota,
    required this.ocorrenciaDetalheEsperado,
    required this.epiNome,
    required this.epiRota,
    required this.colaboradorBuscaTermo,
    required this.colaboradorBuscadoNome,
    required this.colaboradorAusenteNaBusca,
    required this.areaNome,
    required this.areaRota,
    required this.tarefaDescricao,
    required this.tarefaRota,
    required this.colaboradorCapacitacaoNome,
    required this.colaboradorCapacitacaoRota,
    required this.capacitacaoEsperada,
    this.nomeArquivoRelatorio,
    required this.cpfDuplicado,
    required this.colaboradorBloqueadoNome,
    required this.motivosBloqueio,
  });

  final String nomeGestor;
  final String nomeSupervisor;
  final String textoNotificacao;
  final String ocorrenciaDescricao;
  final String ocorrenciaRota;
  final String ocorrenciaDetalheEsperado;
  final String epiNome;
  final String epiRota;
  final String colaboradorBuscaTermo;
  final String colaboradorBuscadoNome;
  final String colaboradorAusenteNaBusca;
  final String areaNome;
  final String areaRota;
  final String tarefaDescricao;
  final String tarefaRota;
  final String colaboradorCapacitacaoNome;
  final String colaboradorCapacitacaoRota;
  final String capacitacaoEsperada;

  /// Quando nulo (backend real), confere o prefixo "Relatório baixado:" e o conteúdo salvo.
  final String? nomeArquivoRelatorio;
  final String cpfDuplicado;
  final String colaboradorBloqueadoNome;
  final List<String> motivosBloqueio;

  static const simulado = DadosDeFumaca(
    textoNotificacao: mensagemDaNotificacao,
    ocorrenciaDescricao: 'Corte na mão ao operar a prensa',
    ocorrenciaRota: '/ocorrencias/7',
    ocorrenciaDetalheEsperado: 'CAT-2026-0007',
    epiNome: 'Cinto paraquedista',
    epiRota: '/epis/5',
    colaboradorBuscaTermo: 'ana',
    colaboradorBuscadoNome: 'Ana Souza',
    colaboradorAusenteNaBusca: 'João da Silva',
    areaNome: 'Caldeiraria',
    areaRota: '/areas-risco/3',
    tarefaDescricao: 'Solda em altura na estrutura metálica',
    tarefaRota: '/tarefas/1',
    colaboradorCapacitacaoNome: 'João da Silva',
    colaboradorCapacitacaoRota: '/capacitacoes/10',
    capacitacaoEsperada: 'NR-35 Trabalho em Altura',
    nomeArquivoRelatorio: nomeDoArquivoDeFumaca,
    cpfDuplicado: '11144477735',
    colaboradorBloqueadoNome: 'João da Silva',
    motivosBloqueio: motivosDoBloqueio,
  );
}

/// App montado para um cenário, com o que o teste precisa conferir.
class AppDeFumaca {
  AppDeFumaca(this.tester, this.servidor, this.arquivos, this._conteiner);

  final WidgetTester tester;
  final ServidorDeFumaca? servidor;
  final ArquivosEmMemoria arquivos;
  final ProviderContainer _conteiner;

  bool get ehReal => servidor == null;

  GoRouter get router => _conteiner.read(routerProvider);

  /// Aguarda uma condição em rede real bombeando frames sem depender de animação contínua.
  Future<void> aguardarCondicao(
    bool Function() condicao, {
    Duration limite = const Duration(seconds: 20),
  }) async {
    if (!ehReal) return;
    final fim = DateTime.now().add(limite);
    while (!condicao() && DateTime.now().isBefore(fim)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Aguarda o [alvo] aparecer na árvore (no-op imediato no servidor simulado).
  Future<void> esperar(
    Finder alvo, {
    Duration limite = const Duration(seconds: 20),
  }) => aguardarCondicao(() => alvo.evaluate().isNotEmpty, limite: limite);

  /// Aguarda carregamentos em andamento (`CircularProgressIndicator`) terminarem.
  Future<void> esperarCarregamento({
    Duration limite = const Duration(seconds: 20),
  }) async {
    if (!ehReal) return;
    await tester.pump(const Duration(milliseconds: 150));
    await aguardarCondicao(
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      limite: limite,
    );
  }

  Future<void> entrar(String email, [String senha = senhaDemonstracao]) async {
    await esperar(find.widgetWithText(TextFormField, 'E-mail'));
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), email);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), senha);
    await tocarEm(find.text('Entrar'));
    await esperarCarregamento();
  }

  Future<void> irPara(String rota) async {
    router.go(rota);
    await _assentar();
    await esperarCarregamento();
  }

  Future<void> tocarEm(Finder alvo) async {
    await esperar(alvo);
    await tester.ensureVisible(alvo);
    await _assentar();
    await tester.tap(alvo);
    await _assentar();
  }

  /// Rola a tela até o [alvo] aparecer.
  Future<void> rolarAte(Finder alvo) async {
    await esperarCarregamento();
    if (alvo.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        alvo,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await _assentar();
  }

  /// Toca no item da lista e confere que o detalhe abriu sem aviso de falha.
  Future<void> abrirDetalhe(Finder item, String rota) async {
    await esperarCarregamento();
    if (item.evaluate().isEmpty &&
        find.byType(Scrollable).evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        item,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _assentar();
    }
    await tocarEm(item);
    await aguardarCondicao(() => router.state.uri.path == rota);
    await esperarCarregamento();
    expect(router.state.uri.path, rota);
    expect(find.textContaining('Não foi possível'), findsNothing);
  }

  /// Toda chamada das telas teve resposta do servidor simulado.
  void conferirRotas() {
    final s = servidor;
    if (s != null) expect(s.semRota, isEmpty);
  }

  Future<void> abrirMenu() async {
    await esperar(find.byTooltip('Abrir menu de navegação'));
    await tester.tap(find.byTooltip('Abrir menu de navegação'));
    await _assentar();
  }

  Finder noMenu(String texto) =>
      find.descendant(of: find.byType(Drawer), matching: find.text(texto));

  Finder naBarra(String texto) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(texto));

  ButtonStyleButton botao(String texto) => tester.widget<ButtonStyleButton>(
    find
        .ancestor(
          of: find.text(texto),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        )
        .first,
  );

  Future<void> _assentar() async {
    if (!ehReal) {
      await tester.pumpAndSettle();
      return;
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// Monta o app sem sessão, na tela de login.
///
/// Sem [baseUrl], usa o `ServidorDeFumaca` em memória. Com [baseUrl], usa HTTP real via
/// `DioApiClient` contra o backend informado (ex.: `http://10.0.2.2:8080/api`).
Future<AppDeFumaca> abrirAppDeFumaca(
  WidgetTester tester, {
  String? baseUrl,
  bool? ajustarTela,
}) async {
  final deveAjustarTela = ajustarTela ?? baseUrl == null;
  if (deveAjustarTela) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
  }
  final servidor = baseUrl == null ? ServidorDeFumaca() : null;
  final arquivos = ArquivosEmMemoria();
  final conteiner = ProviderContainer(
    overrides: [
      ...sobreposicoesDoApp,
      armazenamentoSessaoProvider.overrideWithValue(
        ArmazenamentoSessaoEmMemoria(),
      ),
      armazenamentoCacheProvider.overrideWithValue(
        ArmazenamentoCacheEmMemoria(),
      ),
      arquivosDoAparelhoProvider.overrideWithValue(arquivos),
      apiClientProvider.overrideWith(
        (ref) => DioApiClient(
          tokenAtual: () =>
              ref.read(controladorSessaoProvider).value?.sessao?.token,
          aoExpirar: () =>
              ref.read(controladorSessaoProvider.notifier).expirar(),
          baseUrl: baseUrl ?? 'http://servidor.fumaca/api',
          adaptador: servidor,
        ),
      ),
    ],
  );
  addTearDown(conteiner.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: conteiner,
      child: const SafePlaceApp(),
    ),
  );
  if (servidor == null) {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  } else {
    await tester.pumpAndSettle();
  }
  return AppDeFumaca(tester, servidor, arquivos, conteiner);
}

const _telaDeLogin = 'Entrar no SafePlace';

/// Registra os cenários no `main` de cada ponto de entrada.
///
/// Sem [baseUrl], roda com [ServidorDeFumaca] e [DadosDeFumaca.simulado].
/// Com [baseUrl], executa contra o backend real usando os dados preparados por [prepararDados].
void registrarCenariosDeFumaca({
  String? baseUrl,
  Future<DadosDeFumaca> Function()? prepararDados,
  String nomeGrupo = 'fumaça',
}) {
  final ehReal = baseUrl != null;

  group(nomeGrupo, () {
    late DadosDeFumaca dados;

    setUpAll(() async {
      dados = prepararDados != null
          ? await prepararDados()
          : DadosDeFumaca.simulado;
    });

    for (final (perfil, email, formato) in [
      ('Gestor', emailGestor, 'PDF'),
      ('Supervisor', emailSupervisor, 'CSV'),
    ]) {
      testWidgets('$perfil: login, uma ação por módulo e saída', (
        tester,
      ) async {
        final app = await abrirAppDeFumaca(tester, baseUrl: baseUrl);
        await app.esperar(find.text(_telaDeLogin));
        expect(find.text(_telaDeLogin), findsOneWidget);

        final nome = perfil == 'Gestor'
            ? dados.nomeGestor
            : dados.nomeSupervisor;
        await app.entrar(email);
        await app.esperar(find.textContaining(nome));
        expect(find.textContaining(nome), findsWidgets);
        final gestor = perfil == 'Gestor';

        // Menu por perfil: alertas só do Gestor; "Usuários" vira "Colaboradores" para o Supervisor.
        await app.abrirMenu();
        expect(app.noMenu('Alertas'), gestor ? findsOneWidget : findsNothing);
        expect(
          app.noMenu(gestor ? 'Usuários' : 'Colaboradores'),
          findsOneWidget,
        );

        // Alertas (só do Gestor): notificações e análise de projeção dos EPIs.
        if (gestor) {
          await app.tocarEm(app.noMenu('Alertas'));
          await app.esperar(find.textContaining(dados.textoNotificacao));
          expect(find.textContaining(dados.textoNotificacao), findsWidgets);
          await app.tocarEm(find.text('Projeções e EPIs'));
          await app.esperarCarregamento();
          await app.tocarEm(find.text('Solicitar análise de projeção'));
          await app.esperar(find.textContaining('Análise concluída'));
          if (!ehReal) {
            expect(
              app.servidor!.recebidas,
              contains('POST /projecoes/analise'),
            );
          }
          expect(find.textContaining('Análise concluída'), findsOneWidget);
          await app.abrirMenu();
        }

        // Ocorrências: abre o detalhe pela lista.
        await app.tocarEm(app.noMenu('Ocorrências'));
        await app.abrirDetalhe(
          find.text(dados.ocorrenciaDescricao),
          dados.ocorrenciaRota,
        );
        await app.esperar(find.textContaining(dados.ocorrenciaDetalheEsperado));
        expect(
          find.textContaining(dados.ocorrenciaDetalheEsperado),
          findsWidgets,
        );

        // EPIs: abre o detalhe do EPI.
        await app.irPara('/epis');
        await app.abrirDetalhe(find.text(dados.epiNome), dados.epiRota);

        // Empréstimos: registra a devolução de um EPI.
        await app.irPara('/emprestimos');
        await app.tocarEm(find.text('Devolver').first);
        await app.tocarEm(find.text('Apto para uso'));
        await app.tocarEm(
          find.widgetWithText(FilledButton, 'Confirmar devolução'),
        );
        await app.esperar(find.textContaining('voltou ao saldo disponível'));
        if (!ehReal) {
          expect(
            app.servidor!.recebidas,
            contains('POST /emprestimos/1/devolucao'),
          );
        }
        expect(find.textContaining('voltou ao saldo disponível'), findsWidgets);

        // Usuários: busca colaboradores por nome no servidor.
        await app.irPara('/usuarios');
        if (gestor) {
          await app.esperar(find.widgetWithText(Tab, 'Supervisores'));
          expect(find.widgetWithText(Tab, 'Supervisores'), findsOneWidget);
          await app.tocarEm(find.widgetWithText(Tab, 'Colaboradores'));
          await app.esperarCarregamento();
        } else {
          expect(find.widgetWithText(Tab, 'Supervisores'), findsNothing);
        }
        await app.esperar(find.widgetWithText(TextFormField, 'Nome'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nome'),
          dados.colaboradorBuscaTermo,
        );
        await app.tocarEm(find.text('Buscar'));
        await app.esperar(find.text(dados.colaboradorBuscadoNome));
        expect(find.text(dados.colaboradorBuscadoNome), findsOneWidget);
        expect(find.text(dados.colaboradorAusenteNaBusca), findsNothing);

        // Áreas de risco: abre o detalhe da área.
        await app.irPara('/areas-risco');
        await app.abrirDetalhe(
          find.textContaining(dados.areaNome).first,
          dados.areaRota,
        );

        // Tarefas: abre o detalhe da tarefa.
        await app.irPara('/tarefas');
        await app.abrirDetalhe(
          find.text(dados.tarefaDescricao),
          dados.tarefaRota,
        );

        // Capacitações: cadastros só do Gestor; abre as capacitações de um colaborador.
        await app.irPara('/capacitacoes');
        if (gestor) {
          await app.esperar(find.text('Novo registro'));
          expect(app.botao('Novo registro').onPressed, isNotNull);
        } else {
          expect(find.text('Novo registro'), findsNothing);
        }
        await app.abrirDetalhe(
          find.text(dados.colaboradorCapacitacaoNome),
          dados.colaboradorCapacitacaoRota,
        );
        await app.esperar(find.textContaining(dados.capacitacaoEsperada));
        expect(find.textContaining(dados.capacitacaoEsperada), findsWidgets);

        // Relatórios: pré-visualiza, baixa e abre o arquivo.
        await app.irPara('/relatorios');
        await app.tocarEm(find.text('Pré-visualizar'));
        await app.esperar(find.text('Relatório de acidentes e incidentes'));
        await app.rolarAte(find.text('Relatório de acidentes e incidentes'));
        await app.irPara('/relatorios');
        await app.tocarEm(find.text('Baixar $formato'));
        await app.esperar(find.textContaining('Relatório baixado:'));
        if (!ehReal) {
          expect(
            app.servidor!.recebidas,
            contains('GET /relatorios/acidentes/arquivo'),
          );
        }
        expect(app.arquivos.abertos, hasLength(1));
        expect(app.arquivos.salvos.values.single, isNotEmpty);
        final nomeArquivo = dados.nomeArquivoRelatorio;
        if (nomeArquivo != null) {
          expect(find.text('Relatório baixado: $nomeArquivo.'), findsOneWidget);
        } else {
          expect(find.textContaining('Relatório baixado:'), findsOneWidget);
        }

        // Perfil: dados da conta e ações recentes.
        await app.irPara('/perfil');
        await app.esperar(find.text('Meu perfil'));
        expect(find.text('Meu perfil'), findsWidgets);
        expect(find.textContaining('Não foi possível'), findsNothing);

        // Rota só do Gestor aberta pelo endereço volta ao início.
        if (!gestor) {
          await app.irPara('/alertas');
          expect(app.router.state.matchedLocation, '/');
        }

        await app.tocarEm(find.text('Sair'));
        await app.tocarEm(find.widgetWithText(FilledButton, 'Sair'));
        await app.esperar(find.text(_telaDeLogin));
        expect(find.text(_telaDeLogin), findsOneWidget);
        app.conferirRotas();
      });
    }

    testWidgets(
      ehReal
          ? '401: senha errada no login'
          : '401: senha errada no login e sessão expirada',
      (tester) async {
        final app = await abrirAppDeFumaca(tester, baseUrl: baseUrl);

        await app.entrar(emailGestor, 'senha-errada');
        await app.esperar(
          find.text(
            'E-mail ou senha incorretos. Confira os dados e tente novamente.',
          ),
        );
        expect(
          find.text(
            'E-mail ou senha incorretos. Confira os dados e tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.text(_telaDeLogin), findsOneWidget);

        await app.entrar(emailGestor);
        await app.esperar(find.textContaining(dados.nomeGestor));
        expect(find.text(_telaDeLogin), findsNothing);

        if (!ehReal) {
          // O JWT expira no servidor: a próxima chamada recebe 401 e o app volta ao login.
          app.servidor!.expirarSessoes();
          await app.irPara('/epis');
          expect(find.text(_telaDeLogin), findsOneWidget);
        }
      },
    );

    testWidgets('409: CPF duplicado aparece no campo (Supervisor)', (
      tester,
    ) async {
      final app = await abrirAppDeFumaca(tester, baseUrl: baseUrl);
      await app.entrar(emailSupervisor);
      await app.esperar(find.textContaining(dados.nomeSupervisor));
      await app.irPara('/usuarios');

      await app.tocarEm(find.text('Novo colaborador'));
      Finder campo(String rotulo) => find.widgetWithText(TextFormField, rotulo);
      await app.esperar(campo('Nome completo'));
      await tester.enterText(campo('Nome completo'), 'Outro Colaborador');
      await tester.enterText(campo('CPF'), dados.cpfDuplicado);
      await tester.enterText(campo('Data de nascimento'), '01/01/1990');
      await tester.pump();
      await app.tocarEm(find.text('Cadastrar colaborador'));

      final erroCpf = find.descendant(
        of: campo('CPF'),
        matching: find.text('Já existe um cadastro com este CPF.'),
      );
      await app.esperar(erroCpf);
      expect(erroCpf, findsOneWidget);
      if (!ehReal) {
        expect(
          app.servidor!.recebidas,
          contains('POST /usuarios/colaboradores'),
        );
      }
      app.conferirRotas();
    });

    testWidgets('422: alocação bloqueada lista os motivos (Gestor)', (
      tester,
    ) async {
      final app = await abrirAppDeFumaca(tester, baseUrl: baseUrl);
      await app.entrar(emailGestor);
      await app.esperar(find.textContaining(dados.nomeGestor));
      await app.irPara(dados.tarefaRota);

      await app.tocarEm(find.text('Alocar colaborador'));
      await app.esperar(find.bySemanticsLabel('Colaborador'));
      await tester.tap(find.bySemanticsLabel('Colaborador'));
      await app.esperar(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text(dados.colaboradorBloqueadoNome),
        ),
      );
      if (!ehReal) await tester.pumpAndSettle();
      await app.tocarEm(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text(dados.colaboradorBloqueadoNome),
        ),
      );
      await app.tocarEm(find.text('Confirmar alocação'));

      await app.esperar(find.text('Alocação bloqueada'));
      expect(find.text('Alocação bloqueada'), findsOneWidget);
      for (final motivo in dados.motivosBloqueio) {
        expect(find.textContaining(motivo), findsWidgets);
      }
      app.conferirRotas();
    });

    if (!ehReal) {
      for (final (perfil, email) in [
        ('Gestor', emailGestor),
        ('Supervisor', emailSupervisor),
      ]) {
        testWidgets(
          'offline ($perfil): cópia local somente leitura e escrita desabilitada',
          (tester) async {
            final app = await abrirAppDeFumaca(tester);
            await app.entrar(email);
            await app.irPara('/epis');
            expect(find.text(dados.epiNome), findsOneWidget);
            await app.irPara('/relatorios');
            await app.tocarEm(find.text('Pré-visualizar'));

            app.servidor!.foraDoAr = true;

            await app.irPara('/epis');
            expect(
              find.text('Modo offline: exibindo dados locais'),
              findsOneWidget,
            );
            expect(find.text(dados.epiNome), findsOneWidget);

            await app.irPara('/relatorios');
            await app.tocarEm(find.text('Pré-visualizar'));
            expect(app.botao('Baixar PDF').onPressed, isNull);
            expect(app.botao('Baixar CSV').onPressed, isNull);
            expect(
              find.text('Download indisponível sem conexão'),
              findsOneWidget,
            );
            await app.rolarAte(
              find.text('Modo offline: exibindo dados locais'),
            );
            await app.rolarAte(
              find.text('Relatório de acidentes e incidentes'),
            );
            expect(app.arquivos.salvos, isEmpty);
            app.conferirRotas();
          },
        );
      }
    }
  });
}
