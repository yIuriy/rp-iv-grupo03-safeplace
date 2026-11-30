// Tela de capacitações: lista com filtro no servidor e busca local, aviso de alertas ao abrir, aba
// de alertas, acesso por perfil (Supervisor só consulta) e modo offline somente leitura.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';
import 'package:safeplace/features/capacitacoes/presentation/alertas_painel.dart';
import 'package:safeplace/features/capacitacoes/presentation/capacitacoes_page.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_capacitacoes.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderCapacitacoes));

  test('busca local ignora maiúsculas e acentos', () {
    final colaboradores = lerResumosColaboradores([
      resumoJoaoJson,
      resumoAnaJson,
    ]);
    expect(
      filtrarColaboradores(colaboradores, 'JOAO').single.colaboradorId,
      10,
    );
    expect(filtrarColaboradores(colaboradores, '  '), hasLength(2));
  });

  test('resumo de alertas conta cada tipo', () {
    expect(itensDoResumoDeAlertas(AlertasCapacitacao.ler(alertasJson)), [
      '1 certificação vencida',
      '1 certificação vence em até 30 dias',
      '1 colaborador sem certificações',
      '1 treinamento vencido',
    ]);
  });

  testWidgets('Supervisor consulta a lista, sem cadastro', (tester) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    expect(find.text('2 colaboradores'), findsOneWidget);
    expect(find.text('João da Silva'), findsOneWidget);
    expect(find.text('Vencida'), findsWidgets);
    expect(find.text('Sem certificações cadastradas'), findsOneWidget);
    expect(
      find.text('Pendência de integração e treinamentos admissionais'),
      findsOneWidget,
    );
    expect(find.text('Novo registro'), findsNothing);
  });

  testWidgets('Gestor vê o botão de novo registro com as três opções', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes',
    );

    await tocar(tester, find.text('Novo registro'));
    expect(find.text('Certificação'), findsOneWidget);
    expect(find.text('Treinamento'), findsOneWidget);
    expect(find.text('Exigência'), findsOneWidget);
  });

  testWidgets('aviso de alertas aparece ao abrir e leva à aba de alertas', (
    tester,
  ) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    expect(find.text('Alertas de capacitação'), findsOneWidget);
    expect(find.textContaining('1 certificação vencida'), findsOneWidget);

    await tocar(tester, find.text('Ver alertas'));
    expect(find.text('Certificações vencidas (1)'), findsOneWidget);
    expect(find.text('NR-35 Trabalho em Altura'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Brigada de incêndio'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(AlertasPainel),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Treinamentos vencidos (1)'), findsOneWidget);
  });

  testWidgets('sem alertas, o aviso não aparece', (tester) async {
    api.responder = (r) => r.caminho == '/capacitacoes/alertas'
        ? alertasVaziosJson
        : responderCapacitacoes(r);
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    expect(find.text('Alertas de capacitação'), findsNothing);
    await tocar(tester, find.text('Alertas de vencimento'));
    expect(find.textContaining('Nenhum alerta no momento.'), findsOneWidget);
  });

  testWidgets('filtro por situação consulta o servidor', (tester) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    await tocar(tester, find.widgetWithText(ChoiceChip, 'Vencidas'));

    expect(api.recebidas.last.consulta, {'situacao': 'VENCIDA'});
    expect(find.text('1 colaborador'), findsOneWidget);
    expect(find.text('Ana Souza'), findsNothing);

    await tocar(tester, find.widgetWithText(ChoiceChip, 'Em dia'));
    expect(
      find.text('Nenhum colaborador na situação "Em dia"'),
      findsOneWidget,
    );
    await tocar(tester, find.text('Limpar filtros'));
    expect(find.text('2 colaboradores'), findsOneWidget);
  });

  testWidgets('busca local filtra pelo nome', (tester) async {
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    await tester.enterText(campo('Buscar colaborador'), 'ana');
    await tester.pumpAndSettle();
    expect(find.text('1 colaborador'), findsOneWidget);
    expect(find.text('João da Silva'), findsNothing);
  });

  testWidgets('tocar no colaborador abre o detalhe', (tester) async {
    final router = await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    await tocar(tester, find.text('João da Silva'));
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/capacitacoes/10',
    );
    expect(find.text('NR-10 Segurança em Eletricidade'), findsOneWidget);
  });

  testWidgets('falha do servidor mostra a mensagem e tenta de novo', (
    tester,
  ) async {
    api.responder = (r) => r.caminho == '/capacitacoes/colaboradores'
        ? throw falhaHttp(403)
        : responderCapacitacoes(r);
    await abrirApp(
      tester,
      sessao: sessaoSupervisor,
      api: api,
      rota: '/capacitacoes',
    );

    expect(
      find.text('Seu perfil não tem permissão para consultar capacitações.'),
      findsOneWidget,
    );
    api.responder = responderCapacitacoes;
    await tocar(tester, find.text('Tentar novamente'));
    expect(find.text('2 colaboradores'), findsOneWidget);
  });

  testWidgets('offline mostra a cópia local e desabilita o cadastro', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    await CacheOffline(cache).guardar(
      sessaoGestor.email,
      'capacitacoes/colaboradores',
      [resumoJoaoJson],
    );
    api.responder = servidorFora;

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes',
      cache: cache,
    );

    expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
    expect(find.text('1 colaborador'), findsOneWidget);
    expect(botao<FilledButton>(tester, 'Novo registro').onPressed, isNull);
    expect(
      find.text('Cadastros e alterações voltam quando a conexão voltar.'),
      findsWidgets,
    );
  });
}
