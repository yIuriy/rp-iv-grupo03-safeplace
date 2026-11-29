// Cenários da suíte de fumaça (#326), com Gestor de Segurança e Supervisor: login, uma ação por
// módulo, 401 (senha errada e sessão expirada), 409, 422 e modo offline. Rodam pelos dois pontos de
// entrada: `test/fumaca/fumaca_test.dart` (no `flutter test`) e `integration_test/fumaca_test.dart`
// (no emulador ou celular).
//
// O app é montado inteiro (`SafePlaceApp`, router, casca, `DioApiClient`), com o servidor simulado
// no lugar da rede e armazenamento em memória no lugar do Keystore.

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

/// App montado para um cenário, com o que o teste precisa conferir.
class AppDeFumaca {
  AppDeFumaca(this.tester, this.servidor, this.arquivos, this._conteiner);

  final WidgetTester tester;
  final ServidorDeFumaca servidor;
  final ArquivosEmMemoria arquivos;
  final ProviderContainer _conteiner;

  GoRouter get router => _conteiner.read(routerProvider);

  Future<void> entrar(String email, [String senha = senhaDemonstracao]) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), email);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), senha);
    await tocarEm(find.text('Entrar'));
  }

  Future<void> irPara(String rota) async {
    router.go(rota);
    await tester.pumpAndSettle();
  }

  Future<void> tocarEm(Finder alvo) async {
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  /// Rola a tela até o [alvo] aparecer.
  Future<void> rolarAte(Finder alvo) async {
    await tester.scrollUntilVisible(
      alvo,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirMenu() async {
    await tester.tap(find.byTooltip('Abrir menu de navegação'));
    await tester.pumpAndSettle();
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
}

/// Monta o app sem sessão, na tela de login, numa tela de celular.
Future<AppDeFumaca> abrirAppDeFumaca(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final servidor = ServidorDeFumaca();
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
          baseUrl: 'http://servidor.fumaca/api',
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
  await tester.pumpAndSettle();
  return AppDeFumaca(tester, servidor, arquivos, conteiner);
}

const _telaDeLogin = 'Entrar no SafePlace';

/// Registra os cenários no `main` de cada ponto de entrada.
void registrarCenariosDeFumaca() {
  group('fumaça', () {
    testWidgets('Gestor: login, uma ação por módulo e saída', (tester) async {
      final app = await abrirAppDeFumaca(tester);
      expect(find.text(_telaDeLogin), findsOneWidget);

      await app.entrar(emailGestor);
      expect(find.textContaining('Gestor Demonstração'), findsWidgets);

      await app.abrirMenu();
      expect(app.noMenu('Alertas'), findsOneWidget);
      expect(app.noMenu('Usuários'), findsOneWidget);
      await app.tocarEm(app.noMenu('Ocorrências'));
      expect(app.naBarra('Ocorrências'), findsOneWidget);
      expect(find.text('Corte na mão ao operar a prensa'), findsOneWidget);

      await app.irPara('/epis');
      expect(find.text('Cinto paraquedista'), findsOneWidget);

      await app.irPara('/emprestimos');
      expect(find.textContaining('Luva de Vaqueta'), findsWidgets);

      await app.irPara('/usuarios');
      expect(find.widgetWithText(Tab, 'Supervisores'), findsOneWidget);
      expect(find.text('Joana Ribeiro'), findsOneWidget);

      await app.irPara('/areas-risco');
      expect(find.textContaining('Caldeiraria'), findsWidgets);

      await app.irPara('/tarefas');
      expect(
        find.text('Solda em altura na estrutura metálica'),
        findsOneWidget,
      );

      await app.irPara('/capacitacoes');
      expect(find.text('João da Silva'), findsOneWidget);
      expect(app.botao('Novo registro').onPressed, isNotNull);

      await app.irPara('/relatorios');
      await app.tocarEm(find.text('Pré-visualizar'));
      expect(find.text('Relatório de acidentes e incidentes'), findsOneWidget);
      await app.tocarEm(find.text('Baixar PDF'));
      expect(app.arquivos.compartilhados.single.caminho, endsWith('.pdf'));
      expect(
        find.text('Relatório baixado: $nomeDoArquivoDeFumaca.'),
        findsOneWidget,
      );

      await app.irPara('/perfil');
      expect(find.textContaining('Gestor Demo'), findsWidgets);

      await app.tocarEm(find.text('Sair'));
      await app.tocarEm(find.widgetWithText(FilledButton, 'Sair'));
      expect(find.text(_telaDeLogin), findsOneWidget);
    });

    testWidgets('Supervisor: login, consultas e ações do Gestor escondidas', (
      tester,
    ) async {
      final app = await abrirAppDeFumaca(tester);
      await app.entrar(emailSupervisor);
      expect(find.textContaining('Supervisor Demonstração'), findsWidgets);

      await app.abrirMenu();
      expect(app.noMenu('Alertas'), findsNothing);
      expect(app.noMenu('Colaboradores'), findsOneWidget);
      await app.tocarEm(app.noMenu('Colaboradores'));
      expect(find.widgetWithText(Tab, 'Supervisores'), findsNothing);
      expect(find.text('João da Silva'), findsOneWidget);

      await app.irPara('/ocorrencias');
      expect(find.text('Corte na mão ao operar a prensa'), findsOneWidget);

      await app.irPara('/epis');
      expect(find.text('Cinto paraquedista'), findsOneWidget);

      await app.irPara('/tarefas');
      expect(
        find.text('Solda em altura na estrutura metálica'),
        findsOneWidget,
      );

      await app.irPara('/capacitacoes');
      expect(find.text('João da Silva'), findsOneWidget);
      expect(find.text('Novo registro'), findsNothing);

      await app.irPara('/relatorios');
      await app.tocarEm(find.text('Baixar CSV'));
      expect(app.arquivos.compartilhados, hasLength(1));

      // Rota só do Gestor aberta pelo endereço volta ao início.
      await app.irPara('/alertas');
      expect(app.router.state.matchedLocation, '/');
    });

    testWidgets('401: senha errada no login e sessão expirada', (tester) async {
      final app = await abrirAppDeFumaca(tester);

      await app.entrar(emailGestor, 'senha-errada');
      expect(
        find.text(
          'E-mail ou senha incorretos. Confira os dados e tente novamente.',
        ),
        findsOneWidget,
      );
      expect(find.text(_telaDeLogin), findsOneWidget);

      await app.entrar(emailGestor);
      expect(find.text(_telaDeLogin), findsNothing);

      // O JWT expira no servidor: a próxima chamada recebe 401 e o app volta ao login.
      app.servidor.expirarSessoes();
      await app.irPara('/epis');
      expect(find.text(_telaDeLogin), findsOneWidget);
    });

    testWidgets('409: CPF duplicado aparece no campo (Supervisor)', (
      tester,
    ) async {
      final app = await abrirAppDeFumaca(tester);
      await app.entrar(emailSupervisor);
      await app.irPara('/usuarios');

      await app.tocarEm(find.text('Novo colaborador'));
      Finder campo(String rotulo) => find.widgetWithText(TextFormField, rotulo);
      await tester.enterText(campo('Nome completo'), 'Outro João');
      await tester.enterText(campo('CPF'), '11144477735');
      await tester.enterText(campo('Data de nascimento'), '01/01/1990');
      await tester.pump();
      await app.tocarEm(find.text('Cadastrar colaborador'));

      expect(
        find.descendant(
          of: campo('CPF'),
          matching: find.text('Já existe um cadastro com este CPF.'),
        ),
        findsOneWidget,
      );
      expect(app.servidor.recebidas, contains('POST /usuarios/colaboradores'));
    });

    testWidgets('422: alocação bloqueada lista os motivos (Gestor)', (
      tester,
    ) async {
      final app = await abrirAppDeFumaca(tester);
      await app.entrar(emailGestor);
      await app.irPara('/tarefas/1');

      await app.tocarEm(find.text('Alocar colaborador'));
      await tester.tap(find.bySemanticsLabel('Colaborador'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text('João da Silva'),
        ),
      );
      await tester.pumpAndSettle();
      await app.tocarEm(find.text('Confirmar alocação'));

      expect(find.text('Alocação bloqueada'), findsOneWidget);
      for (final motivo in motivosDoBloqueio) {
        expect(find.text(motivo), findsOneWidget);
      }
    });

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
          expect(find.text('Cinto paraquedista'), findsOneWidget);
          await app.irPara('/relatorios');
          await app.tocarEm(find.text('Pré-visualizar'));

          app.servidor.foraDoAr = true;

          await app.irPara('/epis');
          expect(
            find.text('Modo offline: exibindo dados locais'),
            findsOneWidget,
          );
          expect(find.text('Cinto paraquedista'), findsOneWidget);

          await app.irPara('/relatorios');
          await app.tocarEm(find.text('Pré-visualizar'));
          expect(
            find.text('Modo offline: exibindo dados locais'),
            findsOneWidget,
          );
          expect(
            find.text('Relatório de acidentes e incidentes'),
            findsOneWidget,
          );
          expect(app.botao('Baixar PDF').onPressed, isNull);
          expect(app.botao('Baixar CSV').onPressed, isNull);
          expect(app.arquivos.salvos, isEmpty);
        },
      );
    }
  });
}
