import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/core/api/api_client_provider.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/sessao.dart';
import 'package:safeplace/features/inicio/presentation/inicio_page.dart';
import 'package:safeplace/main.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';
import 'package:safeplace/shared/tema/app_theme.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';

/// Início é a tela de exemplo do modo offline (#316, critério de aceite "modo avião").
void main() {
  late ApiFalsa api;
  late ArmazenamentoCacheEmMemoria cache;

  setUp(() {
    api = ApiFalsa(
      (_) => {
        'nome': 'Gestor Demo',
        'email': 'gestor.demo@safeplace.com',
        'cpf': '52998224725',
      },
    );
    cache = ArmazenamentoCacheEmMemoria();
  });

  const sessaoSupervisor = Sessao(
    token: 'token-supervisor',
    email: 'supervisor.demo@safeplace.com',
    nome: 'Supervisor Demo',
    perfil: Perfil.supervisor,
  );

  Future<void> abrir(
    WidgetTester tester, {
    Sessao sessao = sessaoGestor,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          armazenamentoSessaoProvider.overrideWithValue(
            ArmazenamentoSessaoEmMemoria(sessao),
          ),
          apiClientProvider.overrideWithValue(api),
          armazenamentoCacheProvider.overrideWithValue(cache),
        ],
        child: const SafePlaceApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  FilledButton atalho(WidgetTester tester, String rotulo) =>
      tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(rotulo),
          matching: find.byType(FilledButton),
        ),
      );

  testWidgets('com conexão: dados da conta, CPF oculto e atalhos habilitados', (
    tester,
  ) async {
    await abrir(tester);

    expect(find.text('Seus dados'), findsOneWidget);
    expect(find.text('gestor.demo@safeplace.com'), findsOneWidget);
    expect(find.text('•••.982.247-••'), findsOneWidget);
    expect(find.text('Modo offline: exibindo dados locais'), findsNothing);
    expect(atalho(tester, 'Registrar ocorrência').onPressed, isNotNull);
  });

  testWidgets(
    'modo avião: mostra a cópia, a faixa de offline e desabilita os cadastros',
    (tester) async {
      await CacheOffline(
        cache,
        agora: () => DateTime(2026, 11, 17, 8, 5),
      ).guardar(sessaoGestor.email, 'usuarios/me', {
        'nome': 'Gestor Demo',
        'email': 'copia@safeplace.com',
      });
      api.responder = semConexao;

      await abrir(tester);

      expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
      expect(
        find.textContaining('Última sincronização em 17/11/2026 08:05.'),
        findsOneWidget,
      );
      expect(find.text('copia@safeplace.com'), findsOneWidget);
      expect(atalho(tester, 'Registrar ocorrência').onPressed, isNull);
      expect(atalho(tester, 'Novo empréstimo de EPI').onPressed, isNull);
      expect(
        find.text('Os cadastros voltam quando a conexão voltar.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'sem conexão e sem cópia: falha com tentar novamente, que recarrega',
    (tester) async {
      api.responder = semConexao;
      await abrir(tester);

      expect(
        find.text('Não foi possível carregar seus dados.'),
        findsOneWidget,
      );

      api.responder = (_) => {
        'nome': 'Gestor Demo',
        'email': 'gestor.demo@safeplace.com',
      };
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(find.text('gestor.demo@safeplace.com'), findsOneWidget);
    },
  );

  testWidgets('atalho leva ao módulo de ocorrências', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Registrar ocorrência'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Ocorrências'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('atalho leva ao módulo de empréstimos', (tester) async {
    api.responder = (caminho) => switch (caminho) {
      '/usuarios/me' => {
        'nome': 'Gestor Demo',
        'email': 'gestor.demo@safeplace.com',
        'cpf': '52998224725',
      },
      '/emprestimos' => <Object?>[],
      _ => <Object?>[],
    };
    await abrir(tester);

    await tester.tap(find.text('Novo empréstimo de EPI'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Empréstimos de EPIs'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Supervisor vê saudação, perfil e omite CPF quando ausente', (
    tester,
  ) async {
    api.responder = (_) => {
      'nome': 'Supervisor Demo',
      'email': 'supervisor.demo@safeplace.com',
    };
    await abrir(tester, sessao: sessaoSupervisor);

    expect(find.text('Olá, Supervisor Demo'), findsOneWidget);
    expect(find.text('Supervisor'), findsOneWidget);
    expect(find.text('supervisor.demo@safeplace.com'), findsOneWidget);
    expect(find.text('CPF'), findsNothing);
    expect(atalho(tester, 'Registrar ocorrência').onPressed, isNotNull);
    expect(atalho(tester, 'Novo empréstimo de EPI').onPressed, isNotNull);
  });

  testWidgets('erro 500 do backend mostra falha mesmo havendo cópia em cache', (
    tester,
  ) async {
    await CacheOffline(cache).guardar(sessaoGestor.email, 'usuarios/me', {
      'nome': 'Gestor Cache',
      'email': 'cache@safeplace.com',
    });
    api.responder = (_) =>
        throw falhaHttp(500, {'message': 'Erro interno no servidor.'});

    await abrir(tester);

    expect(find.text('Não foi possível carregar seus dados.'), findsOneWidget);
    expect(find.text('Modo offline: exibindo dados locais'), findsNothing);
    expect(find.text('cache@safeplace.com'), findsNothing);

    api.responder = (_) => {
      'nome': 'Gestor Demo',
      'email': 'gestor.demo@safeplace.com',
    };
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('gestor.demo@safeplace.com'), findsOneWidget);
  });

  testWidgets('erro 403 do backend mostra aviso padrão com tentar novamente', (
    tester,
  ) async {
    api.responder = (_) => throw falhaHttp(403, {'message': 'Acesso negado.'});

    await abrir(tester);

    expect(find.text('Não foi possível carregar seus dados.'), findsOneWidget);
    expect(
      find.text(
        'Verifique sua conexão ou tente novamente em alguns instantes.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tentar novamente'), findsOneWidget);
  });

  testWidgets(
    'modo offline do Supervisor usa apenas cache da própria conta e bloqueia cadastros',
    (tester) async {
      final offline = CacheOffline(cache);
      await offline.guardar(sessaoGestor.email, 'usuarios/me', {
        'nome': 'Gestor Cache',
        'email': 'gestor.cache@safeplace.com',
      });
      await offline.guardar(sessaoSupervisor.email, 'usuarios/me', {
        'nome': 'Supervisor Cache',
        'email': 'supervisor.cache@safeplace.com',
      });
      api.responder = semConexao;

      await abrir(tester, sessao: sessaoSupervisor);

      expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
      expect(find.text('supervisor.cache@safeplace.com'), findsOneWidget);
      expect(find.text('gestor.cache@safeplace.com'), findsNothing);
      expect(atalho(tester, 'Registrar ocorrência').onPressed, isNull);
      expect(atalho(tester, 'Novo empréstimo de EPI').onPressed, isNull);
    },
  );

  testWidgets('InicioPage sem atalhos omite a seção Registrar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          armazenamentoSessaoProvider.overrideWithValue(
            ArmazenamentoSessaoEmMemoria(sessaoGestor),
          ),
          apiClientProvider.overrideWithValue(api),
          armazenamentoCacheProvider.overrideWithValue(cache),
        ],
        child: MaterialApp(
          theme: AppTheme.claro(),
          home: const Scaffold(body: InicioPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seus dados'), findsOneWidget);
    expect(find.text('Registrar'), findsNothing);
  });
}
