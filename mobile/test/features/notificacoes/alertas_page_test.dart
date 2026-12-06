// Testes de widget de notificações, projeções e alertas de reposição (#322):
// - Supervisor não vê o sino na AppBar nem a tela de Alertas;
// - Gestor vê o contador no sino, abre o menu, toca numa notificação e vai para a ocorrência/plano;
// - notificações atualizam ao abrir o app e ao voltar ao primeiro plano (`AppLifecycleState.resumed`);
// - alertas de reposição aparecem ordenados por urgência e aceitam filtro de `dataReferencia`;
// - solicitação de análise (`POST /projecoes/analise`), histórico por EPI (`GET /projecoes/epi/{id}`) e modo offline (RNF08).

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/app/router.dart';
import 'package:safeplace/core/api/erros.dart';
import 'package:safeplace/features/notificacoes/presentation/componentes_notificacoes.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import '../ocorrencias/apoio_ocorrencias.dart' show acidenteJson;
import '../usuarios/apoio_usuarios.dart'
    show
        ApiUsuariosFalsa,
        Requisicao,
        abrirApp,
        campo,
        falhaComMensagem,
        gestorJson,
        servidorFora,
        sessaoSupervisor,
        tocar;

final notificacaoOcorrenciaJson = <String, Object?>{
  'id': 1,
  'ocorrenciaId': 7,
  'tipoOcorrencia': 'ACIDENTE',
  'numeroProtocoloCAT': 'CAT-2026-007',
  'areaNome': 'Caldeira Principal',
  'mensagem': 'Novo acidente registrado na Caldeira Principal.',
  'criadaEm': '2026-11-29T10:15:00',
};

final notificacaoAcaoJson = <String, Object?>{
  'id': 2,
  'idAcao': 12,
  'idOcorrencia': 7,
  'motivo': 'PRAZO',
  'responsavelTipo': 'COLABORADOR',
  'responsavelId': 10,
  'responsavelNome': 'João da Silva',
  'prazo': '2026-12-01',
  'dataAviso': '2026-11-29',
  'mensagem': 'Ação #12 da ocorrência #7 com prazo em 01/12/2026.',
  'criadaEm': '2026-11-29T11:00:00',
};

final alertaBaixaJson = <String, Object?>{
  'epiId': 1,
  'nomeEpi': 'Protetor Auricular',
  'tipoAlerta': 'DESCARTE_PROXIMO',
  'mensagem': 'Descarte estimado em 25 dias.',
  'dataLimiteEstimada': '2026-12-24',
  'diasRestantes': 25,
  'prioridade': 'BAIXA',
};

final alertaCriticoJson = <String, Object?>{
  'epiId': 2,
  'nomeEpi': 'Respirador PFF2',
  'tipoAlerta': 'ESTOQUE_CRITICO',
  'mensagem': 'Estoque zerado (mínimo 10).',
  'dataLimiteEstimada': null,
  'diasRestantes': null,
  'prioridade': 'CRITICA',
};

final alertaAltaJson = <String, Object?>{
  'epiId': 3,
  'nomeEpi': 'Luva Isolante Classe 0',
  'tipoAlerta': 'CA_PROXIMO_VENCIMENTO',
  'mensagem': 'CA vence em 4 dias.',
  'dataLimiteEstimada': '2026-12-03',
  'diasRestantes': 4,
  'prioridade': 'ALTA',
};

final projecaoRecenteJson = <String, Object?>{
  'id': 20,
  'epiId': 3,
  'nomeEpi': 'Luva Isolante Classe 0',
  'dataProjecao': '2026-11-29',
  'dataEstimadaDescarte': '2026-12-18',
  'justificativa': 'Uso intensivo em setor de risco alto.',
  'validadeCa': '2026-12-03',
  'quantidadeDisponivel': 6,
  'estoqueMinimo': 2,
};

final projecaoAntigaJson = <String, Object?>{
  'id': 15,
  'epiId': 3,
  'nomeEpi': 'Luva Isolante Classe 0',
  'dataProjecao': '2026-10-15',
  'dataEstimadaDescarte': '2026-12-28',
  'justificativa': 'Cálculo inicial.',
  'validadeCa': '2026-12-03',
  'quantidadeDisponivel': 8,
  'estoqueMinimo': 2,
};

Object? _responderPadrao(Requisicao r) => switch ((r.metodo, r.caminho)) {
  ('GET', '/usuarios/me') => gestorJson,
  ('GET', '/notificacoes') => [notificacaoOcorrenciaJson],
  ('GET', '/notificacoes/acoes') => [notificacaoAcaoJson],
  ('GET', '/projecoes/alertas') => [
    alertaBaixaJson,
    alertaCriticoJson,
    alertaAltaJson,
  ],
  ('GET', '/projecoes') => [projecaoAntigaJson, projecaoRecenteJson],
  ('GET', '/projecoes/epi/3') => [projecaoRecenteJson, projecaoAntigaJson],
  ('GET', '/ocorrencias/7') => acidenteJson,
  ('GET', '/ocorrencias/7/planos-acao') => <Object?>[],
  ('POST', '/projecoes/analise') => {
    'projecoes': [projecaoRecenteJson],
    'pendenciasFalhas': <Object?>[],
    'alertas': [alertaCriticoJson],
    'totalProcessados': 1,
    'totalSucesso': 1,
    'totalPendencias': 0,
  },
  _ => throw UnimplementedError('Chamada inesperada: $r'),
};

void main() {
  late ApiUsuariosFalsa api;

  setUp(() {
    api = ApiUsuariosFalsa(_responderPadrao);
  });

  testWidgets(
    'Supervisor não vê o menu de notificações na AppBar nem acessa /alertas',
    (tester) async {
      final router = await abrirApp(
        tester,
        sessao: sessaoSupervisor,
        api: api,
        rota: '/',
      );

      expect(find.byIcon(Icons.notifications_outlined), findsNothing);
      expect(api.chamadas('GET', '/notificacoes'), isEmpty);
      expect(api.chamadas('GET', '/notificacoes/acoes'), isEmpty);

      router.go('/alertas');
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, Rotas.inicio);
    },
  );

  testWidgets(
    'Gestor vê o sino com contador na AppBar, abre o menu e navega ao tocar na notificação',
    (tester) async {
      final router = await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/',
      );

      // 1 notificação de ocorrência + 1 aviso de ação = 2
      final botaoSino = find.byTooltip('Notificações: 2 avisos pendentes');
      expect(botaoSino, findsOneWidget);

      await tester.tap(botaoSino);
      await tester.pumpAndSettle();

      expect(find.text('2 notificações registradas'), findsOneWidget);
      expect(
        find.text('Novo acidente registrado na Caldeira Principal.'),
        findsOneWidget,
      );
      expect(
        find.text('Ação #12 da ocorrência #7 com prazo em 01/12/2026.'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Abrir ocorrência #7'));

      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/ocorrencias/7',
      );
    },
  );

  testWidgets(
    'atualiza as notificações ao voltar o app para o primeiro plano (resumed)',
    (tester) async {
      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/');

      final chamadasIniciais = api.chamadas('GET', '/notificacoes').length;
      final acoesIniciais = api.chamadas('GET', '/notificacoes/acoes').length;
      expect(chamadasIniciais, greaterThanOrEqualTo(1));
      expect(acoesIniciais, greaterThanOrEqualTo(1));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(
        api.chamadas('GET', '/notificacoes').length,
        greaterThan(chamadasIniciais),
      );
      expect(
        api.chamadas('GET', '/notificacoes/acoes').length,
        greaterThan(acoesIniciais),
      );
    },
  );

  testWidgets(
    'tela /alertas: toca num aviso de prazo do plano e abre a ocorrência correspondente',
    (tester) async {
      final router = await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/alertas',
      );

      expect(find.text('Novos relatos aguardando triagem'), findsOneWidget);
      expect(find.text('Avisos das ações do plano'), findsOneWidget);

      await tocar(tester, find.text('Abrir plano da ocorrência #7'));

      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/ocorrencias/7',
      );
    },
  );

  testWidgets(
    'aba Projeções e EPIs: ordena alertas por urgência, filtra por dataReferencia, solicita análise e abre histórico do EPI',
    (tester) async {
      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/alertas');

      await tocar(tester, find.text('Projeções e EPIs'));

      // Verifica que os 3 alertas estão ordenados por urgência:
      // 1º Respirador PFF2 (CRITICA), 2º Luva Isolante (ALTA), 3º Protetor Auricular (BAIXA)
      final cartoesAlerta = tester
          .widgetList<CartaoAlertaReposicao>(find.byType(CartaoAlertaReposicao))
          .toList();
      expect(cartoesAlerta.map((c) => c.alerta.nomeEpi).toList(), [
        'Respirador PFF2',
        'Luva Isolante Classe 0',
        'Protetor Auricular',
      ]);

      // Filtra alertas por dataReferencia
      await tester.enterText(
        campo('Data de referência dos alertas'),
        '15/12/2026',
      );
      await tocar(tester, find.text('Consultar data'));

      expect(api.chamadas('GET', '/projecoes/alertas').last.consulta, {
        'dataReferencia': '2026-12-15',
      });

      // Solicita análise com pendências e faz nova tentativa com sucesso
      api.responder = (r) {
        if (r.metodo == 'POST' && r.caminho == '/projecoes/analise') {
          return {
            'projecoes': [projecaoRecenteJson],
            'pendenciasFalhas': [
              {
                'epiId': 99,
                'nomeEpi': 'Bota Sem Setor',
                'motivoFalha': 'EPI não possui setor associado.',
              },
            ],
            'alertas': <Object?>[],
            'totalProcessados': 2,
            'totalSucesso': 1,
            'totalPendencias': 1,
          };
        }
        return _responderPadrao(r);
      };

      await tocar(tester, find.text('Solicitar análise de projeção'));
      expect(find.text('Análise concluída com pendências'), findsOneWidget);
      expect(
        find.textContaining('Bota Sem Setor: EPI não possui setor associado.'),
        findsOneWidget,
      );

      // Nova tentativa concluída sem pendências
      api.responder = _responderPadrao;
      await tocar(tester, find.text('Solicitar nova tentativa'));
      expect(find.text('Análise concluída'), findsOneWidget);
      expect(find.text('1 EPI com projeção calculada.'), findsOneWidget);

      // Abre histórico de projeções do EPI #3 (GET /projecoes/epi/3)
      await tocar(
        tester,
        find.descendant(
          of: find.widgetWithText(Card, 'Luva Isolante Classe 0').first,
          matching: find.text('Histórico do EPI'),
        ),
      );
      expect(
        find.text('Histórico de projeções: Luva Isolante Classe 0'),
        findsOneWidget,
      );
      expect(find.text('Cálculo inicial.'), findsOneWidget);
      expect(api.chamadas('GET', '/projecoes/epi/3'), isNotEmpty);
    },
  );

  testWidgets(
    'modo offline (RNF08): exibe cache local e desabilita solicitação de análise',
    (tester) async {
      final cache = ArmazenamentoCacheEmMemoria();
      final offline = CacheOffline(cache);
      await offline.guardar(sessaoGestor.email, 'notificacoes.ocorrencias', [
        notificacaoOcorrenciaJson,
      ]);
      await offline.guardar(sessaoGestor.email, 'notificacoes.acoes', [
        notificacaoAcaoJson,
      ]);
      await offline.guardar(sessaoGestor.email, 'projecoes.alertas.padrao', [
        alertaCriticoJson,
      ]);
      await offline.guardar(sessaoGestor.email, 'projecoes.lista', [
        projecaoRecenteJson,
      ]);

      api.responder = servidorFora;

      await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/alertas',
        cache: cache,
      );

      expect(find.text('Modo offline: exibindo dados locais'), findsWidgets);
      expect(
        find.text('Novo acidente registrado na Caldeira Principal.'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Projeções e EPIs'));

      expect(find.text('Respirador PFF2'), findsOneWidget);
      expect(
        find.text('Ações de escrita voltam quando a conexão voltar.'),
        findsOneWidget,
      );

      final botaoAnalise = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Solicitar análise de projeção'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(botaoAnalise.onPressed, isNull);
    },
  );

  testWidgets(
    'acessibilidade (RNF11): /alertas atende diretrizes de toque, rótulos e contraste em 100% e 200%',
    (tester) async {
      final semantica = tester.ensureSemantics();
      for (final escala in [1.0, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = escala;
        await abrirApp(
          tester,
          sessao: sessaoGestor,
          api: api,
          rota: '/alertas',
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await tocar(tester, find.text('Projeções e EPIs'));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue;
      semantica.dispose();
    },
  );

  testWidgets(
    'menu do sino vazio exibe estado vazio, atualiza e navega para /alertas',
    (tester) async {
      api.responder = (r) => switch ((r.metodo, r.caminho)) {
        ('GET', '/usuarios/me') => gestorJson,
        ('GET', '/notificacoes') => <Object?>[],
        ('GET', '/notificacoes/acoes') => <Object?>[],
        ('GET', '/projecoes/alertas') => <Object?>[],
        ('GET', '/projecoes') => <Object?>[],
        _ => _responderPadrao(r),
      };

      final router = await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/',
      );

      final chamadasAntes = api.chamadas('GET', '/notificacoes').length;
      await tester.tap(find.byTooltip('Notificações'));
      await tester.pumpAndSettle();

      expect(find.text('Nenhuma notificação pendente'), findsOneWidget);
      expect(find.text('Nenhuma notificação no momento'), findsOneWidget);

      await tester.tap(find.byTooltip('Atualizar notificações'));
      await tester.pumpAndSettle();
      expect(
        api.chamadas('GET', '/notificacoes').length,
        greaterThan(chamadasAntes),
      );

      await tocar(tester, find.text('Ver todos em Alertas e Projeções'));
      expect(router.routerDelegate.currentConfiguration.uri.path, '/alertas');
      expect(find.text('Nenhum novo relato pendente'), findsOneWidget);
      expect(
        find.text('Nenhum aviso de prazo ou reatribuição'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Projeções e EPIs'));
      expect(find.text('Nenhum alerta de reposição'), findsOneWidget);
      expect(find.text('Nenhuma projeção registrada'), findsOneWidget);
    },
  );

  testWidgets(
    'filtro de data de referência valida formato inválido e limpa para data atual',
    (tester) async {
      api.responder = (r) {
        if (r.metodo == 'GET' &&
            r.caminho == '/projecoes/alertas' &&
            r.consulta?['dataReferencia'] == '2026-12-15') {
          return [alertaCriticoJson];
        }
        return _responderPadrao(r);
      };

      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/alertas');
      await tocar(tester, find.text('Projeções e EPIs'));
      expect(find.text('Protetor Auricular'), findsOneWidget);

      final chamadasIniciais = api.chamadas('GET', '/projecoes/alertas').length;
      await tester.enterText(
        campo('Data de referência dos alertas'),
        '31/02/2026',
      );
      await tocar(tester, find.text('Consultar data'));

      expect(
        api.chamadas('GET', '/projecoes/alertas').length,
        chamadasIniciais,
      );

      await tester.enterText(
        campo('Data de referência dos alertas'),
        '15/12/2026',
      );
      await tocar(tester, find.text('Consultar data'));
      expect(api.chamadas('GET', '/projecoes/alertas').last.consulta, {
        'dataReferencia': '2026-12-15',
      });
      expect(find.text('Protetor Auricular'), findsNothing);

      await tocar(tester, find.text('Usar data atual'));
      expect(find.text('Protetor Auricular'), findsOneWidget);
      expect(find.text('Usar data atual'), findsNothing);
    },
  );

  testWidgets(
    'erro do backend em /alertas (notificações) mostra avisos e recarrega ao tentar novamente',
    (tester) async {
      var falharOcorrencias = true;
      var falharAcoes = true;
      api.responder = (r) {
        if (falharOcorrencias && r.caminho == '/notificacoes') {
          throw falhaComMensagem(500, 'Falha ao consultar ocorrências.');
        }
        if (falharAcoes && r.caminho == '/notificacoes/acoes') {
          throw falhaComMensagem(500, 'Falha ao consultar ações.');
        }
        return _responderPadrao(r);
      };

      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/alertas');

      expect(
        find.text('Não foi possível carregar as notificações de ocorrências.'),
        findsOneWidget,
      );
      expect(
        find.text('Não foi possível carregar os avisos das ações do plano.'),
        findsOneWidget,
      );

      falharOcorrencias = false;
      await tocar(tester, find.text('Tentar novamente').first);
      expect(
        find.text('Novo acidente registrado na Caldeira Principal.'),
        findsOneWidget,
      );

      falharAcoes = false;
      await tocar(tester, find.text('Tentar novamente').first);
      expect(
        find.text('Ação #12 da ocorrência #7 com prazo em 01/12/2026.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'erro do backend na análise de projeção e no histórico do EPI permite tentar novamente',
    (tester) async {
      var falharAnalise = true;
      var falharHistorico = true;
      api.responder = (r) {
        if (falharAnalise &&
            r.metodo == 'POST' &&
            r.caminho == '/projecoes/analise') {
          throw falhaComMensagem(400, 'Nenhum EPI ativo encontrado.');
        }
        if (falharHistorico &&
            r.metodo == 'GET' &&
            r.caminho == '/projecoes/epi/3') {
          throw falhaComMensagem(500, 'Erro ao consultar histórico.');
        }
        return _responderPadrao(r);
      };

      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/alertas');
      await tocar(tester, find.text('Projeções e EPIs'));

      await tocar(tester, find.text('Solicitar análise de projeção'));
      expect(find.text('Análise não concluída'), findsOneWidget);
      expect(find.text('Nenhum EPI ativo encontrado.'), findsOneWidget);

      falharAnalise = false;
      await tocar(tester, find.text('Tentar novamente'));
      expect(find.text('Análise concluída'), findsOneWidget);

      await tocar(
        tester,
        find.descendant(
          of: find.widgetWithText(Card, 'Luva Isolante Classe 0').first,
          matching: find.text('Histórico do EPI'),
        ),
      );
      expect(
        find.text('Não foi possível carregar o histórico de projeções.'),
        findsOneWidget,
      );

      falharHistorico = false;
      await tocar(tester, find.text('Tentar novamente'));
      expect(find.text('Cálculo inicial.'), findsOneWidget);
    },
  );

  testWidgets(
    'modo offline sem cache exibe falha de conexão e recarrega quando a rede volta',
    (tester) async {
      api.responder = servidorFora;

      await abrirApp(tester, sessao: sessaoGestor, api: api, rota: '/alertas');

      expect(
        find.text('Não foi possível carregar as notificações de ocorrências.'),
        findsOneWidget,
      );
      expect(find.text(mensagemSemConexao), findsWidgets);

      await tocar(tester, find.text('Projeções e EPIs'));
      expect(
        find.text('Não foi possível carregar a lista de reposição.'),
        findsOneWidget,
      );
      expect(
        find.text('Não foi possível carregar as projeções.'),
        findsOneWidget,
      );

      api.responder = _responderPadrao;
      await tocar(tester, find.text('Tentar novamente').first);
      expect(find.text('Respirador PFF2'), findsOneWidget);
    },
  );

  testWidgets('menu do sino offline exibe notificações salvas no cache local', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    final offline = CacheOffline(cache);
    await offline.guardar(sessaoGestor.email, 'usuarios/me', gestorJson);
    await offline.guardar(sessaoGestor.email, 'notificacoes.ocorrencias', [
      notificacaoOcorrenciaJson,
    ]);
    await offline.guardar(
      sessaoGestor.email,
      'notificacoes.acoes',
      <Object?>[],
    );
    api.responder = servidorFora;

    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/',
      cache: cache,
    );

    final botaoSino = find.byTooltip('Notificações: 1 aviso pendente');
    expect(botaoSino, findsOneWidget);

    await tester.tap(botaoSino);
    await tester.pumpAndSettle();

    expect(find.text('1 notificação registrada'), findsOneWidget);
    expect(
      find.text('Novo acidente registrado na Caldeira Principal.'),
      findsOneWidget,
    );
  });
}
