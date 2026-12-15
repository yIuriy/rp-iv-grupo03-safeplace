// Testes de widget dos componentes extraídos do detalhe da tarefa (#349):
// `cabecalho_tarefa.dart`, `acoes_tarefa.dart`, `painel_exigencias.dart`, `secoes_tarefa.dart`
// e a regra de perfil em `TarefaDetalhePage` (histórico exclusivo do Gestor).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/data/areas_risco_api.dart';
import 'package:safeplace/features/tarefas/data/alocacao.dart';
import 'package:safeplace/features/tarefas/data/tarefa.dart';
import 'package:safeplace/features/tarefas/data/tarefas_api.dart';
import 'package:safeplace/features/tarefas/presentation/acoes_tarefa.dart';
import 'package:safeplace/features/tarefas/presentation/cabecalho_tarefa.dart';
import 'package:safeplace/features/tarefas/presentation/painel_exigencias.dart';
import 'package:safeplace/features/tarefas/presentation/secoes_tarefa.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';
import 'package:safeplace/shared/tema/app_theme.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_tarefas.dart';

Future<void> _montar(
  WidgetTester tester,
  Widget filho, {
  List overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: AppTheme.claro(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: filho,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final tarefaClassificada = Tarefa.ler(soldaJson);
  final tarefaSemClassificacao = Tarefa.ler(limpezaJson);

  group('CabecalhoTarefa', () {
    test('dadosDaTarefa usa fallback numérico antes do catálogo carregar', () {
      final dados = dadosDaTarefa(tarefaClassificada);
      expect(dados, [
        ('Última avaliação', '20/11/2026 10:15 por Gestor Demo'),
        ('Área de risco', 'Área nº 3'),
        ('Setores', 'Setor nº 1'),
      ]);
    });

    test('dadosDaTarefa descreve ausência de avaliação, área e setores', () {
      final dados = dadosDaTarefa(tarefaSemClassificacao);
      expect(dados, [
        ('Última avaliação', 'Pendente de avaliação'),
        ('Área de risco', 'Sem área de risco específica'),
        ('Setores', 'Nenhum setor vinculado'),
      ]);
    });

    testWidgets(
      'renderiza descrição, nível, área com código e setores pelo nome',
      (tester) async {
        final area = AreaRisco.ler(areaCaldeirariaJson);
        final setor = Setor.ler(setorProducaoJson);

        await _montar(
          tester,
          CabecalhoTarefa(tarefa: tarefaClassificada),
          overrides: [
            areasRiscoProvider.overrideWith((_) async => Consultado([area])),
            setoresProvider.overrideWith((_) async => Consultado([setor])),
          ],
        );

        expect(
          find.text('Solda em altura na estrutura metálica'),
          findsOneWidget,
        );
        expect(find.text('Alto'), findsOneWidget);
        expect(find.text('20/11/2026 10:15 por Gestor Demo'), findsOneWidget);
        expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
        expect(find.text('Produção (Galpão A)'), findsOneWidget);
      },
    );

    testWidgets('mostra só o nome da área quando ela não tem código', (
      tester,
    ) async {
      const areaSemCodigo = AreaRisco(id: 3, nome: 'Oficina Central');

      await _montar(
        tester,
        CabecalhoTarefa(tarefa: tarefaClassificada),
        overrides: [
          areasRiscoProvider.overrideWith(
            (_) async => const Consultado([areaSemCodigo]),
          ),
          setoresProvider.overrideWith((_) async => const Consultado([])),
        ],
      );

      expect(find.text('Oficina Central'), findsOneWidget);
      expect(find.text('Setor nº 1'), findsOneWidget);
    });
  });

  group('AcoesTarefa', () {
    testWidgets('Gestor online vê todos os botões habilitados', (tester) async {
      await _montar(
        tester,
        AcoesTarefa(
          tarefa: tarefaClassificada,
          gestor: true,
          somenteLeitura: false,
        ),
      );

      expect(
        botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
        isNotNull,
      );
      expect(
        botao<OutlinedButton>(tester, 'Reavaliar risco').onPressed,
        isNotNull,
      );
      expect(
        botao<OutlinedButton>(tester, 'Vincular EPIs').onPressed,
        isNotNull,
      );
      expect(
        botao<OutlinedButton>(tester, 'Editar tarefa').onPressed,
        isNotNull,
      );
      expect(
        find.text('Cadastros e alterações voltam quando a conexão voltar.'),
        findsNothing,
      );
    });

    testWidgets(
      'Gestor vê Classificar quando a tarefa ainda não foi avaliada',
      (tester) async {
        await _montar(
          tester,
          AcoesTarefa(
            tarefa: tarefaSemClassificacao,
            gestor: true,
            somenteLeitura: false,
          ),
        );

        expect(
          botao<OutlinedButton>(tester, 'Classificar').onPressed,
          isNotNull,
        );
        expect(find.text('Reavaliar risco'), findsNothing);
      },
    );

    testWidgets('Supervisor online vê apenas Alocar colaborador', (
      tester,
    ) async {
      await _montar(
        tester,
        AcoesTarefa(
          tarefa: tarefaClassificada,
          gestor: false,
          somenteLeitura: false,
        ),
      );

      expect(
        botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
        isNotNull,
      );
      expect(find.text('Reavaliar risco'), findsNothing);
      expect(find.text('Classificar'), findsNothing);
      expect(find.text('Vincular EPIs'), findsNothing);
      expect(find.text('Editar tarefa'), findsNothing);
    });

    testWidgets(
      'modo offline desabilita todos os botões do Gestor e explica o motivo',
      (tester) async {
        await _montar(
          tester,
          AcoesTarefa(
            tarefa: tarefaClassificada,
            gestor: true,
            somenteLeitura: true,
          ),
        );

        expect(
          botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Reavaliar risco').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Vincular EPIs').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Editar tarefa').onPressed,
          isNull,
        );
        expect(
          find.text('Cadastros e alterações voltam quando a conexão voltar.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'modo offline desabilita Alocar colaborador para o Supervisor',
      (tester) async {
        await _montar(
          tester,
          AcoesTarefa(
            tarefa: tarefaClassificada,
            gestor: false,
            somenteLeitura: true,
          ),
        );

        expect(
          botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
          isNull,
        );
        expect(
          find.text('Cadastros e alterações voltam quando a conexão voltar.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('tarefa sem id mantém ações desabilitadas mesmo online', (
      tester,
    ) async {
      await _montar(
        tester,
        const AcoesTarefa(
          tarefa: Tarefa(descricao: 'Sem id'),
          gestor: true,
          somenteLeitura: false,
        ),
      );

      expect(
        botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
        isNull,
      );
      expect(botao<OutlinedButton>(tester, 'Classificar').onPressed, isNull);
    });
  });

  group('PainelExigencias', () {
    testWidgets('lista EPIs com e sem CA e capacitações com tipo', (
      tester,
    ) async {
      final exigencias = ExigenciasTarefa(
        nivelPerigo: NivelPerigo.alto,
        classificada: true,
        episObrigatorios: [
          EpiResumo.ler(cintoJson),
          const EpiResumo(id: 9, nome: 'Óculos de proteção'),
        ],
        capacitacoes: const [
          ExigenciaCapacitacao(
            id: 1,
            nome: 'NR-35 Trabalho em altura',
            tipo: TipoCapacitacao.certificacao,
          ),
          ExigenciaCapacitacao(
            id: 2,
            nome: 'Solda segura',
            tipo: TipoCapacitacao.treinamento,
          ),
        ],
      );

      await _montar(
        tester,
        const PainelExigencias(id: 1),
        overrides: [
          exigenciasProvider(1)
              .overrideWith((_) async => Consultado(exigencias)),
        ],
      );

      expect(find.text('Exigências da atividade'), findsOneWidget);
      expect(find.text('• Cinto paraquedista (CA 33333)'), findsOneWidget);
      expect(find.text('• Óculos de proteção'), findsOneWidget);
      expect(
        find.text('• NR-35 Trabalho em altura (Certificação)'),
        findsOneWidget,
      );
      expect(find.text('• Solda segura (Treinamento)'), findsOneWidget);
    });

    testWidgets('exibe textos vazios quando não há EPIs nem capacitações', (
      tester,
    ) async {
      await _montar(
        tester,
        const PainelExigencias(id: 2),
        overrides: [
          exigenciasProvider(2)
              .overrideWith((_) async => const Consultado(ExigenciasTarefa())),
        ],
      );

      expect(find.text('Nenhum EPI vinculado.'), findsOneWidget);
      expect(find.text('Nenhuma capacitação exigida.'), findsOneWidget);
    });

    testWidgets('mostra erro do backend e recarrega ao tentar novamente', (
      tester,
    ) async {
      var tentativas = 0;

      await _montar(
        tester,
        const PainelExigencias(id: 1),
        overrides: [
          exigenciasProvider(1).overrideWith((_) async {
            tentativas++;
            if (tentativas == 1) throw falhaHttp(500);
            return Consultado(ExigenciasTarefa.ler(exigenciasSoldaJson));
          }),
        ],
      );

      expect(
        find.text('Não foi possível carregar as exigências.'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Tentar novamente'));

      expect(find.text('• Cinto paraquedista (CA 33333)'), findsOneWidget);
      expect(tentativas, 2);
    });
  });

  group('SecaoAlocacoes e SecaoHistorico', () {
    test('rotuloDaOperacao mapeia tipos conhecidos e fallback', () {
      expect(rotuloDaOperacao('CADASTRO'), 'Cadastro');
      expect(rotuloDaOperacao('ALTERACAO'), 'Alteração');
      expect(rotuloDaOperacao('REMOCAO'), 'Remoção');
      expect(rotuloDaOperacao('OUTRO'), 'Operação registrada');
      expect(rotuloDaOperacao(null), 'Operação registrada');
    });

    testWidgets('SecaoAlocacoes exibe estado vazio', (tester) async {
      await _montar(
        tester,
        const SecaoAlocacoes(id: 1),
        overrides: [
          alocacoesProvider(1).overrideWith(
            (_) async => const Consultado<List<AlocacaoTarefa>>([]),
          ),
        ],
      );

      expect(find.text('Alocações'), findsOneWidget);
      expect(find.text('Nenhuma alocação registrada'), findsOneWidget);
    });

    testWidgets(
      'SecaoAlocacoes renderiza itens e trata erro com nova tentativa',
      (tester) async {
        var tentativas = 0;
        final alocacoes = [
          AlocacaoTarefa(
            id: 1,
            colaboradorNome: 'João da Silva',
            dataAlocacao: DateTime(2026, 11, 21, 9, 30),
            responsavelNome: 'Supervisor Demo',
            observacao: 'Turno da manhã',
          ),
          const AlocacaoTarefa(id: 2, colaboradorNome: 'Ana Souza'),
        ];

        await _montar(
          tester,
          const SecaoAlocacoes(id: 1),
          overrides: [
            alocacoesProvider(1).overrideWith((_) async {
              tentativas++;
              if (tentativas == 1) throw falhaHttp(500);
              return Consultado(alocacoes);
            }),
          ],
        );

        expect(
          find.text('Não foi possível carregar as alocações.'),
          findsOneWidget,
        );
        await tocar(tester, find.text('Tentar novamente'));

        expect(find.text('21/11/2026 09:30'), findsOneWidget);
        expect(find.text('João da Silva'), findsOneWidget);
        expect(find.text('Alocado por Supervisor Demo'), findsOneWidget);
        expect(find.text('Turno da manhã'), findsOneWidget);
        expect(find.text('Ana Souza'), findsOneWidget);
        expect(
          find.text('Alocado por responsável não registrado'),
          findsOneWidget,
        );
      },
    );

    testWidgets('SecaoHistorico trata erro 403 e recarrega para estado vazio', (
      tester,
    ) async {
      var tentativas = 0;

      await _montar(
        tester,
        const SecaoHistorico(id: 1),
        overrides: [
          historicoTarefaProvider(1).overrideWith((_) async {
            tentativas++;
            if (tentativas == 1) throw falhaHttp(403);
            return const Consultado<List<RegistroHistorico>>([]);
          }),
        ],
      );

      expect(
        find.text('Não foi possível carregar o histórico.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('exclusiva do Gestor de Segurança'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Tentar novamente'));
      expect(find.text('Sem registros'), findsOneWidget);
      expect(tentativas, 2);
    });

    testWidgets('SecaoHistorico renderiza registros com e sem responsável', (
      tester,
    ) async {
      final registros = [
        RegistroHistorico(
          id: 10,
          tipoOperacao: 'ALTERACAO',
          dataHora: DateTime(2026, 11, 20, 10, 15),
          responsavel: 'gestor.demo@safeplace.com',
          descricao: 'Classificada como ALTO',
        ),
        const RegistroHistorico(id: 11, tipoOperacao: 'CADASTRO'),
      ];

      await _montar(
        tester,
        const SecaoHistorico(id: 1),
        overrides: [
          historicoTarefaProvider(1)
              .overrideWith((_) async => Consultado(registros)),
        ],
      );

      expect(find.text('20/11/2026 10:15'), findsOneWidget);
      expect(find.text('Alteração'), findsOneWidget);
      expect(find.text('Classificada como ALTO'), findsOneWidget);
      expect(find.text('Por gestor.demo@safeplace.com'), findsOneWidget);
      expect(find.text('Cadastro'), findsOneWidget);
      expect(find.text('Por responsável não registrado'), findsOneWidget);
    });
  });

  group('TarefaDetalhePage por perfil e offline', () {
    late ApiUsuariosFalsa api;

    setUp(() {
      api = ApiUsuariosFalsa(
        (r) => switch ((r.metodo, r.caminho)) {
          ('GET', '/tarefas/1/historico') => [
            {
              'id': 1,
              'tipoOperacao': 'ALTERACAO',
              'dataHora': '2026-11-20T10:15:00',
              'responsavel': 'gestor.demo@safeplace.com',
              'descricao': 'Grau definido como ALTO',
            },
          ],
          _ => responderTarefas(r),
        },
      );
    });

    testWidgets('Gestor vê o histórico da tarefa e consulta o endpoint', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/tarefas/1',
      );

      await tester.scrollUntilVisible(
        find.text('Histórico da tarefa'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Histórico da tarefa'), findsOneWidget);
      expect(find.text('Grau definido como ALTO'), findsOneWidget);
      expect(api.chamadas('GET', '/tarefas/1/historico'), isNotEmpty);
    });

    testWidgets('Supervisor não vê nem consulta o histórico da tarefa', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoSupervisor,
        api: api,
        rota: '/tarefas/1',
      );

      await tester.scrollUntilVisible(
        find.text('Alocações'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Alocações'), findsOneWidget);
      expect(find.text('Histórico da tarefa'), findsNothing);
      expect(api.chamadas('GET', '/tarefas/1/historico'), isEmpty);
    });

    testWidgets(
      'detalhe offline mostra cópia local e desabilita botões de ação',
      (tester) async {
        final cache = ArmazenamentoCacheEmMemoria();
        final offline = CacheOffline(cache);
        await offline.guardar(sessaoGestor.email, 'tarefas/1', soldaJson);
        await offline.guardar(
          sessaoGestor.email,
          'tarefas/1/exigencias',
          exigenciasSoldaJson,
        );
        await offline.guardar(
          sessaoGestor.email,
          'tarefas/1/alocacoes',
          <Object?>[],
        );
        await offline.guardar(
          sessaoGestor.email,
          'tarefas/1/historico',
          <Object?>[],
        );
        api.responder = servidorFora;

        await abrirApp(
          tester,
          sessao: sessaoGestor,
          api: api,
          rota: '/tarefas/1',
          cache: cache,
        );

        expect(
          find.text('Modo offline: exibindo dados locais'),
          findsOneWidget,
        );
        expect(
          botao<FilledButton>(tester, 'Alocar colaborador').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Reavaliar risco').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Vincular EPIs').onPressed,
          isNull,
        );
        expect(
          botao<OutlinedButton>(tester, 'Editar tarefa').onPressed,
          isNull,
        );
      },
    );
  });
}
