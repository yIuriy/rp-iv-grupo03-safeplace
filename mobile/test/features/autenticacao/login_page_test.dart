import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/erros.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/controlador_sessao.dart';
import 'package:safeplace/core/sessao/sessao.dart';
import 'package:safeplace/features/autenticacao/data/autenticacao_api.dart';
import 'package:safeplace/features/autenticacao/domain/autenticador.dart';
import 'package:safeplace/main.dart';

import '../../apoio.dart';

class _ApiFalsa extends Mock implements Autenticador {}

void main() {
  late _ApiFalsa api;
  late ArmazenamentoSessaoEmMemoria armazenamento;

  Future<void> abrirApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          armazenamentoSessaoProvider.overrideWithValue(armazenamento),
          autenticadorProvider.overrideWithValue(api),
        ],
        child: const SafePlaceApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder campo(String rotulo) => find.widgetWithText(TextFormField, rotulo);

  setUp(() {
    api = _ApiFalsa();
    armazenamento = ArmazenamentoSessaoEmMemoria();
  });

  testWidgets('sem sessão, abre o login', (tester) async {
    await abrirApp(tester);
    expect(find.text('Entrar no SafePlace'), findsOneWidget);
  });

  testWidgets('campos vazios mostram as pendências sem chamar a API', (
    tester,
  ) async {
    await abrirApp(tester);
    await tester.tap(find.text('Entrar'));
    await tester.pump();

    expect(find.text('Informe o e-mail de acesso.'), findsOneWidget);
    expect(find.text('Informe a senha.'), findsOneWidget);
    verifyNever(() => api.autenticar(any(), any()));
  });

  testWidgets('login válido abre o início com nome e perfil', (tester) async {
    when(() => api.autenticar(sessaoGestor.email, 'segredo'))
        .thenAnswer((_) async => sessaoGestor);
    await abrirApp(tester);

    await tester.enterText(campo('E-mail'), '  ${sessaoGestor.email} ');
    await tester.enterText(campo('Senha'), 'segredo');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Gestor Demo'), findsOneWidget);
    expect(find.textContaining('Gestor de Segurança'), findsOneWidget);
    expect(armazenamento.sessao, sessaoGestor);
  });

  testWidgets('401 no login mostra e-mail ou senha incorretos', (tester) async {
    when(() => api.autenticar(any(), any()))
        .thenThrow(falhaHttp(401, {'status': 401}));
    await abrirApp(tester);

    await tester.enterText(campo('E-mail'), 'x@y.com');
    await tester.enterText(campo('Senha'), 'errada');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('E-mail ou senha incorretos'), findsOneWidget);
  });

  testWidgets('sair volta ao login com aviso', (tester) async {
    armazenamento.sessao = sessaoGestor;
    await abrirApp(tester);

    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    await tester.pumpAndSettle();

    expect(find.text('Você saiu do SafePlace'), findsOneWidget);
    expect(armazenamento.sessao, isNull);
  });

  testWidgets('login válido de Supervisor abre início com perfil Supervisor', (
    tester,
  ) async {
    const sessaoSupervisor = Sessao(
      token: 'token-sup',
      email: 'supervisor.demo@safeplace.com',
      nome: 'Supervisor Demo',
      perfil: Perfil.supervisor,
    );
    when(() => api.autenticar(sessaoSupervisor.email, 'Senha@123'))
        .thenAnswer((_) async => sessaoSupervisor);
    await abrirApp(tester);

    await tester.enterText(campo('E-mail'), sessaoSupervisor.email);
    await tester.enterText(campo('Senha'), 'Senha@123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.textContaining('Supervisor Demo'), findsOneWidget);
    expect(find.text('Supervisor'), findsOneWidget);
    expect(armazenamento.sessao, sessaoSupervisor);
  });

  testWidgets('botão de visibilidade alterna mostrar e ocultar senha', (
    tester,
  ) async {
    await abrirApp(tester);

    EditableText textoSenha() => tester.widget<EditableText>(
      find.descendant(of: campo('Senha'), matching: find.byType(EditableText)),
    );

    expect(textoSenha().obscureText, isTrue);
    await tester.tap(find.byTooltip('Mostrar senha'));
    await tester.pump();
    expect(textoSenha().obscureText, isFalse);

    await tester.tap(find.byTooltip('Ocultar senha'));
    await tester.pump();
    expect(textoSenha().obscureText, isTrue);
  });

  testWidgets(
    'desabilita campos e botão enquanto autentica e impede duplo envio',
    (tester) async {
      final pendente = Completer<Sessao>();
      when(() => api.autenticar(sessaoGestor.email, 'segredo'))
          .thenAnswer((_) => pendente.future);
      await abrirApp(tester);

      await tester.enterText(campo('E-mail'), sessaoGestor.email);
      await tester.enterText(campo('Senha'), 'segredo');
      await tester.tap(find.text('Entrar'));
      await tester.pump();

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      verify(() => api.autenticar(sessaoGestor.email, 'segredo')).called(1);

      pendente.complete(sessaoGestor);
      await tester.pumpAndSettle();

      expect(find.textContaining('Gestor Demo'), findsOneWidget);
    },
  );

  testWidgets(
    'erro 500 do backend mostra mensagem padrão e permite tentar de novo',
    (tester) async {
      when(() => api.autenticar(sessaoGestor.email, 'segredo'))
          .thenThrow(falhaHttp(500, {'message': 'Falha interna'}));
      await abrirApp(tester);

      await tester.enterText(campo('E-mail'), sessaoGestor.email);
      await tester.enterText(campo('Senha'), 'segredo');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível entrar agora. Tente novamente.'),
        findsOneWidget,
      );
      expect(armazenamento.sessao, isNull);

      when(() => api.autenticar(sessaoGestor.email, 'segredo'))
          .thenAnswer((_) async => sessaoGestor);
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Gestor Demo'), findsOneWidget);
    },
  );

  testWidgets('erro 400 do backend exibe a mensagem devolvida pela API', (
    tester,
  ) async {
    when(() => api.autenticar(any(), any()))
        .thenThrow(falhaHttp(400, {'message': 'Usuário inativo no sistema.'}));
    await abrirApp(tester);

    await tester.enterText(campo('E-mail'), 'inativo@safeplace.com');
    await tester.enterText(campo('Senha'), 'Senha@123');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Usuário inativo no sistema.'), findsOneWidget);
    expect(armazenamento.sessao, isNull);
  });

  testWidgets(
    'modo offline no login mostra aviso de conexão e permite entrar quando volta',
    (tester) async {
      when(() => api.autenticar(sessaoGestor.email, 'segredo'))
          .thenThrow(const FalhaApi());
      await abrirApp(tester);

      await tester.enterText(campo('E-mail'), sessaoGestor.email);
      await tester.enterText(campo('Senha'), 'segredo');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.text(mensagemSemConexao), findsOneWidget);
      expect(armazenamento.sessao, isNull);

      when(() => api.autenticar(sessaoGestor.email, 'segredo'))
          .thenAnswer((_) async => sessaoGestor);
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Gestor Demo'), findsOneWidget);
      expect(armazenamento.sessao, sessaoGestor);
    },
  );

  testWidgets('sessão expirada volta ao login com aviso próprio', (
    tester,
  ) async {
    armazenamento.sessao = sessaoGestor;
    final conteiner = ProviderContainer(
      overrides: [
        armazenamentoSessaoProvider.overrideWithValue(armazenamento),
        autenticadorProvider.overrideWithValue(api),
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

    await conteiner.read(controladorSessaoProvider.notifier).expirar();
    await tester.pumpAndSettle();

    expect(find.text('Sua sessão expirou'), findsOneWidget);
    expect(
      find.text('Entre novamente para continuar de onde parou.'),
      findsOneWidget,
    );
    expect(armazenamento.sessao, isNull);
  });
}
