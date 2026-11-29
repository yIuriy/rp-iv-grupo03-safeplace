// Detalhe das capacitações do colaborador: certificações, treinamentos, pendências, consulta de
// aptidão para a tarefa e ações por perfil.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/capacitacoes/presentation/capacitacoes_colaborador_page.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_capacitacoes.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderCapacitacoes));

  Future<void> escolherTarefa(WidgetTester tester, String descricao) async {
    await tocar(tester, find.bySemanticsLabel('Tarefa pretendida'));
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text(descricao),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mostra certificações, treinamentos e pendências', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes/10',
    );

    expect(find.text('2 certificações, 1 treinamento'), findsOneWidget);
    expect(find.text('Certificações necessitam de renovação'), findsOneWidget);
    expect(find.text('Necessita de renovação'), findsOneWidget);
    expect(find.text('Vence em 01/10/2026'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Solda segura'), 200);
    expect(find.text('Instrutor: Carlos Mendes'), findsOneWidget);
    expect(find.text('Carga horária: 16 h'), findsOneWidget);
    expect(find.text('Vence em 10/03/2027'), findsOneWidget);
  });

  testWidgets('colaborador sem certificações informa a ausência', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes/11',
    );

    expect(find.text('Pendências de capacitação'), findsOneWidget);
    expect(
      find.text(
        'Sem certificações cadastradas. Não há histórico de certificações para este colaborador.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Supervisor consulta a aptidão e vê cada impedimento', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes/10',
    );

    expect(find.text('Registrar certificação'), findsNothing);
    await tocar(tester, find.text('Verificar aptidão'));
    expect(find.text(SecaoAptidao.mensagemSemTarefa), findsOneWidget);

    await escolherTarefa(tester, 'Solda em altura na estrutura metálica');
    await tocar(tester, find.text('Verificar aptidão'));

    final get = api.recebidas.lastWhere((r) => r.caminho.endsWith('/aptidao'));
    expect(get.caminho, '/capacitacoes/colaboradores/10/aptidao');
    expect(get.consulta, {'tarefaId': 1});
    expect(
      find.text('Alocação impedida em "Solda em altura na estrutura metálica"'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Motivos informados pelo servidor:\n'
        '• ${impedimentosSolda[0]}\n'
        '• ${impedimentosSolda[1]}',
      ),
      findsOneWidget,
    );

    // Trocar a tarefa limpa o resultado anterior.
    await escolherTarefa(tester, 'Limpeza do almoxarifado');
    expect(find.textContaining('Alocação impedida'), findsNothing);
    await tocar(tester, find.text('Verificar aptidão'));
    expect(
      find.text('Sem impedimentos para "Limpeza do almoxarifado"'),
      findsOneWidget,
    );
  });

  testWidgets('aptidão com falha mostra a mensagem do backend', (tester) async {
    api.responder = (r) => r.caminho.endsWith('/aptidao')
        ? throw falhaComMensagem(404, 'Tarefa não encontrada.')
        : responderCapacitacoes(r);
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes/10',
    );

    await escolherTarefa(tester, 'Limpeza do almoxarifado');
    await tocar(tester, find.text('Verificar aptidão'));

    expect(find.text('Não foi possível verificar a aptidão.'), findsOneWidget);
    expect(find.text('Tarefa não encontrada.'), findsOneWidget);
  });

  testWidgets('colaborador inexistente mostra o 404', (tester) async {
    api.responder = (r) => r.caminho == '/capacitacoes/colaboradores/99'
        ? throw falhaComMensagem(404, 'Colaborador não encontrado.')
        : responderCapacitacoes(r);
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes/99',
    );

    expect(
      find.text('Não foi possível consultar as capacitações.'),
      findsOneWidget,
    );
    expect(find.text('Colaborador não encontrado.'), findsOneWidget);
  });

  testWidgets('offline desabilita registros e a consulta de aptidão', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    await CacheOffline(cache).guardar(
      sessaoGestor.email,
      'capacitacoes/colaboradores/10',
      detalheJoaoJson,
    );
    api.responder = servidorFora;
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes/10',
      cache: cache,
    );

    expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
    expect(
      botao<OutlinedButton>(tester, 'Registrar certificação').onPressed,
      isNull,
    );
    expect(
      botao<OutlinedButton>(tester, 'Registrar treinamento').onPressed,
      isNull,
    );
    await tester.scrollUntilVisible(find.text('Verificar aptidão'), 200);
    expect(botao<FilledButton>(tester, 'Verificar aptidão').onPressed, isNull);
  });
}
