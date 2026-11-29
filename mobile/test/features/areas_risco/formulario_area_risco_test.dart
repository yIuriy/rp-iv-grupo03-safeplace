// Testes de widget do formulário de criação e edição de área de risco (#323):
// uso do `EpiPicker`, código só na criação, justificativa obrigatória na edição, erros do backend,
// acesso por perfil e bloqueio offline.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_areas_risco.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderAreasRisco));

  testWidgets('Gestor cadastra área selecionando EPI obrigatório pelo EpiPicker', (
    tester,
  ) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('POST', '/areas-risco') => {
        ...areaCaldeirariaJson,
        'id': 9,
        'codigo': 'DOCA-02',
        'nome': 'Doca de carga',
      },
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Cadastrar área'));
    await tester.enterText(campo('Código da área'), 'DOCA-02');
    await tester.enterText(campo('Nome da área'), 'Doca de carga');
    await tester.enterText(
      campo('Limites físicos ou operacionais'),
      'Portão sul, baia 2',
    );
    await tester.enterText(
      campo('Agentes de risco identificados'),
      'Ruído, Movimentação de carga',
    );

    await tocar(tester, find.bySemanticsLabel('Adicionar EPI obrigatório'));
    await tocar(
      tester,
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Protetor auricular'),
      ),
    );
    expect(find.text('Protetor auricular (CA 12345)'), findsOneWidget);

    await tocar(tester, find.widgetWithText(FilledButton, 'Cadastrar área'));

    final req = api.chamadas('POST', '/areas-risco').single;
    expect(req.corpo, {
      'codigo': 'DOCA-02',
      'nome': 'Doca de carga',
      'nivelPerigo': 'MEDIO',
      'agentesRisco': ['Ruído', 'Movimentação de carga'],
      'limites': 'Portão sul, baia 2',
      'episObrigatoriosIds': [5],
    });
    expect(
      find.text('Área de risco DOCA-02 cadastrada com sucesso.'),
      findsOneWidget,
    );
  });

  testWidgets('edição sem justificativa é recusada localmente e com justificativa envia PUT', (
    tester,
  ) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('PUT', '/areas-risco/3') => areaCaldeirariaJson,
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco/3',
    );

    await tocar(tester, find.text('Editar área'));
    expect(
      tester.widget<TextFormField>(campo('Código da área')).enabled,
      isFalse,
    );

    // O formulário de edição é mais longo: o botão só é montado depois de rolar até ele. A lista é
    // achada pelo ancestral de um campo, porque os campos de texto têm Scrollable próprio.
    final salvar = find.text('Salvar alterações');
    await tester.scrollUntilVisible(
      salvar,
      200,
      scrollable: find
          .ancestor(
            of: find.text('Código da área'),
            matching: find.byType(Scrollable),
          )
          .first,
    );

    // Tenta salvar sem preencher justificativa: deve recusar localmente.
    await tocar(tester, salvar);
    expect(
      noCampo('Justificativa da alteração', 'Informe a justificativa da alteração.'),
      findsOneWidget,
    );
    expect(api.chamadas('PUT', '/areas-risco/3'), isEmpty);

    await tester.enterText(
      campo('Justificativa da alteração'),
      'Revisão semestral',
    );
    await tocar(tester, salvar);

    final req = api.chamadas('PUT', '/areas-risco/3').single;
    final corpo = req.corpo! as Map<String, Object?>;
    expect(corpo.containsKey('codigo'), isFalse);
    expect(corpo['justificativa'], 'Revisão semestral');
    expect(
      find.text('Área de risco AR-03 atualizada com sucesso.'),
      findsOneWidget,
    );
  });

  testWidgets('erro 409 do backend aparece mapeado no formulário', (tester) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('POST', '/areas-risco') => throw falhaComMensagem(
        409,
        'Código de área já cadastrado: AR-03',
      ),
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Cadastrar área'));
    await tester.enterText(campo('Código da área'), 'AR-03');
    await tester.enterText(campo('Nome da área'), 'Caldeiraria');
    await tester.enterText(
      campo('Limites físicos ou operacionais'),
      'Piso térreo',
    );
    await tester.enterText(campo('Agentes de risco identificados'), 'Ruído');
    await tocar(tester, find.bySemanticsLabel('Adicionar EPI obrigatório'));
    await tocar(
      tester,
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Protetor auricular'),
      ),
    );

    await tocar(tester, find.widgetWithText(FilledButton, 'Cadastrar área'));

    expect(
      find.text('Código de área já cadastrado: AR-03'),
      findsOneWidget,
    );
  });

  testWidgets('Supervisor não vê ações de escrita e Gestor offline tem escrita desabilitada', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/areas-risco',
    );
    expect(find.text('Cadastrar área'), findsNothing);

    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/areas-risco/3',
    );
    expect(find.text('Editar área'), findsNothing);

    final cache = ArmazenamentoCacheEmMemoria();
    await CacheOffline(
      cache,
    ).guardar(sessaoGestor.email, 'areas-risco', [areaCaldeirariaJson]);
    api.responder = servidorFora;

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      cache: cache,
      rota: '/areas-risco',
    );
    expect(botao<FilledButton>(tester, 'Cadastrar área').onPressed, isNull);
    expect(
      find.text('Cadastros e alterações voltam quando a conexão voltar.'),
      findsOneWidget,
    );
  });
}
