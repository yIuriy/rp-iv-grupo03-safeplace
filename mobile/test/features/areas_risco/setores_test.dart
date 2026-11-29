// Testes de widget da aba e do formulário de setores físicos (#323): consulta pelo Supervisor sem
// ações de escrita, cadastro e edição pelo Gestor, validação local e modo offline.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_areas_risco.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderAreasRisco));

  testWidgets('Supervisor apenas consulta setores físicos e não vê cadastro nem edição', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Setores físicos'));

    expect(find.text('2 setores cadastrados'), findsOneWidget);
    expect(find.text('Produção'), findsOneWidget);
    expect(find.text('Localização: Galpão A'), findsOneWidget);
    expect(find.text('Áreas vinculadas: 1 área'), findsNWidgets(2));
    expect(find.text('Cadastrar setor'), findsNothing);
    expect(find.text('Editar'), findsNothing);
  });

  testWidgets('Gestor cadastra setor com validação local e envia POST /setores', (
    tester,
  ) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('POST', '/setores') => {
        'id': 3,
        'nome': 'Manutenção',
        'localizacao': 'Bloco C',
        'descricao': 'Oficina elétrica',
        'status': 'MEDIO',
      },
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Setores físicos'));
    await tocar(tester, find.text('Cadastrar setor'));

    await tocar(tester, find.widgetWithText(FilledButton, 'Cadastrar setor'));
    expect(noCampo('Nome do setor', 'Informe o nome do setor.'), findsOneWidget);
    expect(find.text('Selecione o grau de perigo do setor.'), findsOneWidget);
    expect(api.chamadas('POST', '/setores'), isEmpty);

    await tester.enterText(campo('Nome do setor'), 'Manutenção');
    await tocar(tester, find.text('Grau de perigo'));
    await tocar(tester, find.text('Médio').last);
    await tester.enterText(
      campo('Localização na planta (opcional)'),
      'Bloco C',
    );
    await tester.enterText(
      campo('Descrição (opcional)'),
      'Oficina elétrica',
    );

    await tocar(tester, find.widgetWithText(FilledButton, 'Cadastrar setor'));

    final req = api.chamadas('POST', '/setores').single;
    expect(req.corpo, {
      'nome': 'Manutenção',
      'descricao': 'Oficina elétrica',
      'localizacao': 'Bloco C',
      'status': 'MEDIO',
    });
    expect(
      find.textContaining('Setor Manutenção cadastrado.'),
      findsOneWidget,
    );
  });

  testWidgets('Gestor edita setor existente enviando PUT /setores/{id}', (
    tester,
  ) async {
    api.responder = (r) => switch ((r.metodo, r.caminho)) {
      ('PUT', '/setores/1') => {
        ...setorProducaoJson,
        'nome': 'Produção Pesada',
      },
      _ => responderAreasRisco(r),
    };

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Setores físicos'));
    await tocar(tester, find.text('Editar').first);

    await tester.enterText(campo('Nome do setor'), 'Produção Pesada');
    await tocar(tester, find.text('Salvar alterações'));

    final req = api.chamadas('PUT', '/setores/1').single;
    expect(req.corpo, {
      'nome': 'Produção Pesada',
      'descricao': 'Linha principal de soldagem',
      'localizacao': 'Galpão A',
      'status': 'ALTO',
    });
    expect(
      find.text('Setor Produção Pesada atualizado com sucesso.'),
      findsOneWidget,
    );
  });

  testWidgets('modo offline mostra setores em cache e desabilita cadastro e edição', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    await CacheOffline(
      cache,
    ).guardar(sessaoGestor.email, 'setores', [setorProducaoJson]);
    api.responder = servidorFora;

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      cache: cache,
      rota: '/areas-risco',
    );

    await tocar(tester, find.text('Setores físicos'));

    expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
    expect(find.text('Produção'), findsOneWidget);
    expect(botao<FilledButton>(tester, 'Cadastrar setor').onPressed, isNull);
    expect(botao<OutlinedButton>(tester, 'Editar').onPressed, isNull);
  });
}
