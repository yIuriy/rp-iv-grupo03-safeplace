// Chamadas de `/api/capacitacoes`: caminhos, filtro, corpo enviado e cópia offline por conta.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/api_client_provider.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/controlador_sessao.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacoes_api.dart';
import 'package:safeplace/features/capacitacoes/domain/capacitacao_repository.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_capacitacoes.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderCapacitacoes));

  group('escritas', () {
    test('certificação vai para /capacitacoes/certificacoes', () async {
      api.responder = (r) => nr10EmDiaJson;
      final salva = await CapacitacoesApi(api).cadastrarCertificacao(
        const DadosCertificacao(
          colaboradorId: 10,
          nome: 'NR-10',
          dataEmissao: '2025-06-30',
          dataVencimento: '2027-06-30',
        ),
      );
      final post = api.recebidas.single;
      expect(post.metodo, 'POST');
      expect(post.caminho, '/capacitacoes/certificacoes');
      expect(post.corpo, {
        'nome': 'NR-10',
        'dataEmissao': '2025-06-30',
        'dataVencimento': '2027-06-30',
        'colaboradorId': 10,
      });
      expect(salva.status, SituacaoCertificacao.emDia);
    });

    test('treinamento leva todos os colaboradores', () async {
      api.responder = (r) => soldaSeguraJson;
      await CapacitacoesApi(api).cadastrarTreinamento(
        const DadosTreinamento(
          nome: 'Solda segura',
          dataRealizacao: '2026-03-10',
          colaboradoresIds: [10, 11],
        ),
      );
      final post = api.recebidas.single;
      expect(post.caminho, '/capacitacoes/treinamentos');
      expect(post.corpo, {
        'nome': 'Solda segura',
        'dataRealizacao': '2026-03-10',
        'colaboradoresIds': [10, 11],
      });
    });

    test('exigência sem corpo na resposta devolve o que foi enviado', () async {
      api.responder = (r) => null;
      final salva = await CapacitacoesApi(api).definirExigencia(
        const DadosExigencia(
          nomeCapacitacao: 'NR-35',
          tipo: TipoCapacitacao.certificacao,
          alvo: AlvoExigencia.epi,
          alvoId: 5,
        ),
      );
      expect(api.recebidas.single.corpo, {
        'nomeCapacitacao': 'NR-35',
        'tipoCapacitacao': 'CERTIFICACAO',
        'alvo': 'EPI',
        'alvoId': 5,
      });
      expect(salva.alvo, AlvoExigencia.epi);
      expect(salva.alvoId, 5);
    });

    test('aptidão consulta com a tarefa no parâmetro', () async {
      final aptidao = await CapacitacoesApi(api).consultarAptidao(10, 1);
      final get = api.recebidas.single;
      expect(get.caminho, '/capacitacoes/colaboradores/10/aptidao');
      expect(get.consulta, {'tarefaId': 1});
      expect(aptidao.apto, isFalse);
      expect(aptidao.impedimentos, impedimentosSolda);
    });
  });

  group('leituras com cache', () {
    late ArmazenamentoCacheEmMemoria cache;

    ProviderContainer conteiner(ApiClient cliente) {
      final c = ProviderContainer(
        overrides: [
          armazenamentoSessaoProvider.overrideWithValue(
            ArmazenamentoSessaoEmMemoria(sessaoGestor),
          ),
          apiClientProvider.overrideWithValue(cliente),
          armazenamentoCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => cache = ArmazenamentoCacheEmMemoria());

    test('filtro por situação vai no parâmetro e tem cópia própria', () async {
      final c = conteiner(api);
      await c.read(controladorSessaoProvider.future);
      final vencidas = await c.read(
        capacitacoesColaboradoresProvider(SituacaoCertificacao.vencida).future,
      );
      expect(vencidas.dados.single.colaboradorNome, 'João da Silva');
      expect(api.recebidas.single.consulta, {'situacao': 'VENCIDA'});

      api.responder = servidorFora;
      final c2 = conteiner(api);
      await c2.read(controladorSessaoProvider.future);
      final offline = await c2.read(
        capacitacoesColaboradoresProvider(SituacaoCertificacao.vencida).future,
      );
      expect(offline.somenteLeitura, isTrue);
      expect(offline.dados.single.colaboradorId, 10);
    });

    test('erro do servidor não usa a cópia', () async {
      final c = conteiner(api);
      await c.read(controladorSessaoProvider.future);
      await c.read(alertasCapacitacaoProvider.future);

      api.responder = (r) => throw falhaHttp(403);
      final c2 = conteiner(api);
      await c2.read(controladorSessaoProvider.future);
      await expectLater(
        c2.read(alertasCapacitacaoProvider.future),
        throwsA(isA<FalhaApi>()),
      );
    });
  });
}
