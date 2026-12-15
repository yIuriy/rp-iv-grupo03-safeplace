// Testes de widget da aba e do formulário de inspeções (#323): exclusividade do Gestor, exibição
// da contagem de não conformidades, recusa local de inspeção sem itens, registro válido e offline.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/areas_risco/domain/validacao_inspecao.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_areas_risco.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderAreasRisco));

  Future<void> selecionarCaldeiraria(WidgetTester tester) async {
    await tocar(tester, find.bySemanticsLabel('Área de risco inspecionada'));
    await tocar(
      tester,
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Caldeiraria'),
      ),
    );
  }

  testWidgets('Supervisor não vê aba de inspeções e não consulta o endpoint', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/areas-risco',
    );

    expect(find.text('Áreas de risco'), findsWidgets);
    expect(find.text('Setores físicos'), findsOneWidget);
    expect(find.text('Inspeções'), findsNothing);
    expect(
      api.recebidas.where((r) => r.caminho.endsWith('/inspecoes')),
      isEmpty,
    );
  });

  testWidgets('Gestor consulta inspeções da área com contagem de não conformidades', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Inspeções'));
    await selecionarCaldeiraria(tester);

    expect(find.text('1 inspeção registrada'), findsOneWidget);
    expect(find.text('Inspeção de 27/11/2026'), findsOneWidget);
    expect(find.text('1 não conformidade'), findsOneWidget);
    expect(
      find.text(
        'Registrada por Gestor Demo; 2 itens verificados, 1 não conformidade.',
      ),
      findsOneWidget,
    );
    expect(find.text('NR-26: sinalização de segurança'), findsOneWidget);
    expect(find.text('Faixa desgastada no corredor'), findsOneWidget);
    expect(find.text('Conformidade'), findsOneWidget);
    expect(find.text('Não conformidade'), findsOneWidget);
  });

  testWidgets('inspeção sem itens é recusada localmente e inspeção válida envia POST', (
    tester,
  ) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('POST', '/areas-risco/3/inspecoes') => inspecaoCaldeirariaJson,
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Inspeções'));
    await selecionarCaldeiraria(tester);
    await tocar(tester, find.text('Registrar inspeção'));

    // Remove o item inicial e tenta registrar sem itens: recusa local sem chamar a API.
    await tocar(tester, find.text('Remover item 1'));
    await tocar(
      tester,
      find.widgetWithText(FilledButton, 'Registrar inspeção'),
    );

    expect(find.text(mensagemInspecaoSemItens), findsOneWidget);
    expect(api.chamadas('POST', '/areas-risco/3/inspecoes'), isEmpty);

    // Adiciona item, preenche checklist e envia.
    await tocar(tester, find.text('Adicionar item verificado'));
    await tester.enterText(
      campo('Norma ou referência avaliada'),
      'NR-26: sinalização de segurança',
    );
    await tocar(tester, find.widgetWithText(ChoiceChip, 'Não conformidade'));
    await tester.enterText(
      campo('Observações (opcional)'),
      'Faixa desgastada no corredor',
    );

    await tocar(
      tester,
      find.widgetWithText(FilledButton, 'Registrar inspeção'),
    );

    final req = api.chamadas('POST', '/areas-risco/3/inspecoes').single;
    final corpo = req.corpo! as Map<String, Object?>;
    expect(corpo['itens'], [
      {
        'descricao': 'NR-26: sinalização de segurança',
        'conformidade': false,
        'observacoes': 'Faixa desgastada no corredor',
      },
    ]);
    expect(
      find.text('Inspeção de 27/11/2026 registrada no histórico da área.'),
      findsOneWidget,
    );
  });

  testWidgets('modo offline mostra inspeções em cache e desabilita registro', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    final offline = CacheOffline(cache);
    await offline.guardar(
      sessaoGestor.email,
      'areas-risco',
      [areaCaldeirariaJson],
    );
    await offline.guardar(
      sessaoGestor.email,
      'areas-risco/3/inspecoes',
      [inspecaoCaldeirariaJson],
    );
    api.responder = servidorFora;

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      cache: cache,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Inspeções'));
    await selecionarCaldeiraria(tester);

    expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
    expect(find.text('Inspeção de 27/11/2026'), findsOneWidget);
    expect(
      botao<FilledButton>(tester, 'Registrar inspeção').onPressed,
      isNull,
    );
  });
}
