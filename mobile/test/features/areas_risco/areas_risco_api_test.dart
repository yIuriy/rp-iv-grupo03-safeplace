// Testes unitários da API de escrita e dos providers com cache offline do módulo de áreas de
// risco (#323): contratos de POST/PUT, filtro `nivelPerigo`, histórico e inspeções.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/api_client_provider.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/controlador_sessao.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/data/areas_risco_api.dart';
import 'package:safeplace/features/areas_risco/domain/area_risco_repository.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import '../usuarios/apoio_usuarios.dart';

const _areaJson = <String, Object?>{
  'id': 3,
  'codigo': 'AR-03',
  'nome': 'Caldeiraria',
  'descricao': 'Setor de solda pesada',
  'nivelPerigo': 'ALTO',
  'setorId': 1,
  'agentesRisco': ['Ruído', 'Calor'],
  'limites': 'Entre pilares A e B',
  'episObrigatorios': [
    {'id': 5, 'nome': 'Protetor auricular', 'numeroCa': '12345', 'status': 'DISPONIVEL'},
  ],
};

const _setorJson = <String, Object?>{
  'id': 1,
  'nome': 'Produção',
  'descricao': 'Linha principal',
  'localizacao': 'Galpão A',
  'status': 'ALTO',
};

const _historicoJson = <String, Object?>{
  'id': 10,
  'tipoOperacao': 'ALTERACAO',
  'dataHora': '2026-11-26T09:15:00',
  'responsavel': 'gestor.demo@safeplace.com',
  'descricao': 'Grau de perigo alterado. Justificativa: revisão.',
};

const _inspecaoJson = <String, Object?>{
  'id': 4,
  'areaRiscoId': 3,
  'dataInspecao': '2026-11-27',
  'responsavelId': 1,
  'responsavelNome': 'Gestor Demo',
  'naoConformidades': 1,
  'itens': [
    {
      'id': 1,
      'descricao': 'NR-26 sinalização',
      'conformidade': false,
      'observacoes': 'Placa danificada',
    },
  ],
};

void main() {
  group('AreasRiscoApi (escritas)', () {
    test('cadastrarArea envia POST /areas-risco com código e campos limpos', () async {
      final api = ApiUsuariosFalsa((_) => _areaJson);

      final criada = await AreasRiscoApi(api).cadastrarArea(
        const DadosCadastroAreaRisco(
          codigo: 'AR-03',
          nome: 'Caldeiraria',
          nivelPerigo: NivelPerigo.alto,
          setorId: 1,
          agentesRisco: ['Ruído', 'Calor'],
          limites: 'Entre pilares A e B',
          episObrigatoriosIds: [5],
        ),
      );

      final req = api.recebidas.single;
      expect(req.metodo, 'POST');
      expect(req.caminho, '/areas-risco');
      expect(req.corpo, {
        'codigo': 'AR-03',
        'nome': 'Caldeiraria',
        'nivelPerigo': 'ALTO',
        'setorId': 1,
        'agentesRisco': ['Ruído', 'Calor'],
        'limites': 'Entre pilares A e B',
        'episObrigatoriosIds': [5],
      });
      expect(criada.id, 3);
      expect(criada.codigo, 'AR-03');
    });

    test('atualizarArea envia PUT /areas-risco/{id} sem código e com justificativa', () async {
      final api = ApiUsuariosFalsa((_) => _areaJson);

      await AreasRiscoApi(api).atualizarArea(
        3,
        const DadosAtualizacaoAreaRisco(
          nome: 'Caldeiraria',
          descricao: 'Setor de solda pesada',
          nivelPerigo: NivelPerigo.alto,
          agentesRisco: ['Ruído', 'Calor'],
          limites: 'Entre pilares A e B',
          episObrigatoriosIds: [5],
          justificativa: 'Revisão periódica',
        ),
      );

      final req = api.recebidas.single;
      expect(req.metodo, 'PUT');
      expect(req.caminho, '/areas-risco/3');
      expect(req.corpo, {
        'nome': 'Caldeiraria',
        'descricao': 'Setor de solda pesada',
        'nivelPerigo': 'ALTO',
        'agentesRisco': ['Ruído', 'Calor'],
        'limites': 'Entre pilares A e B',
        'episObrigatoriosIds': [5],
        'justificativa': 'Revisão periódica',
      });
    });

    test('cadastrarSetor e atualizarSetor enviam POST e PUT em /setores', () async {
      final api = ApiUsuariosFalsa((_) => _setorJson);
      const dados = DadosSetor(
        nome: 'Produção',
        localizacao: 'Galpão A',
        status: NivelPerigo.alto,
      );

      await AreasRiscoApi(api).cadastrarSetor(dados);
      await AreasRiscoApi(api).atualizarSetor(1, dados);

      expect(api.recebidas.map((r) => '${r.metodo} ${r.caminho}'), [
        'POST /setores',
        'PUT /setores/1',
      ]);
      for (final req in api.recebidas) {
        expect(req.corpo, {
          'nome': 'Produção',
          'localizacao': 'Galpão A',
          'status': 'ALTO',
        });
      }
    });

    test('registrarInspecao envia POST /areas-risco/{id}/inspecoes sem observacoes nulas', () async {
      final api = ApiUsuariosFalsa((_) => _inspecaoJson);

      final salva = await AreasRiscoApi(api).registrarInspecao(
        3,
        const DadosRegistroInspecao(
          dataInspecao: '2026-11-27',
          itens: [
            DadosItemInspecao(
              descricao: 'NR-26 sinalização',
              conformidade: false,
              observacoes: 'Placa danificada',
            ),
            DadosItemInspecao(
              descricao: 'NR-12 proteção',
              conformidade: true,
            ),
          ],
        ),
      );

      final req = api.recebidas.single;
      expect(req.metodo, 'POST');
      expect(req.caminho, '/areas-risco/3/inspecoes');
      expect(req.corpo, {
        'dataInspecao': '2026-11-27',
        'itens': [
          {
            'descricao': 'NR-26 sinalização',
            'conformidade': false,
            'observacoes': 'Placa danificada',
          },
          {
            'descricao': 'NR-12 proteção',
            'conformidade': true,
          },
        ],
      });
      expect(salva.naoConformidades, 1);
    });
  });

  group('Providers de leitura e cache offline', () {
    Future<ProviderContainer> criarContainer(
      ApiUsuariosFalsa api,
      ArmazenamentoCacheEmMemoria cache,
    ) async {
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          armazenamentoCacheProvider.overrideWithValue(cache),
          armazenamentoSessaoProvider.overrideWithValue(
            ArmazenamentoSessaoEmMemoria(sessaoGestor),
          ),
        ],
      );
      await container.read(controladorSessaoProvider.future);
      return container;
    }

    test('areasRiscoPorNivelProvider envia filtro nivelPerigo e usa cache offline', () async {
      final cache = ArmazenamentoCacheEmMemoria();
      final api = ApiUsuariosFalsa((r) => [_areaJson]);
      final container = await criarContainer(api, cache);
      addTearDown(container.dispose);

      final online = await container.read(
        areasRiscoPorNivelProvider(NivelPerigo.alto).future,
      );
      expect(online.somenteLeitura, isFalse);
      expect(online.dados, hasLength(1));
      expect(api.recebidas.last.consulta, {'nivelPerigo': 'ALTO'});

      api.responder = (_) => throw const FalhaApi();
      container.invalidate(areasRiscoPorNivelProvider(NivelPerigo.alto));
      final offline = await container.read(
        areasRiscoPorNivelProvider(NivelPerigo.alto).future,
      );
      expect(offline.somenteLeitura, isTrue);
      expect(offline.dados.single.codigo, 'AR-03');
    });

    test('historicoAreaRiscoProvider e inspecoesAreaProvider leem com cache por conta', () async {
      final cache = ArmazenamentoCacheEmMemoria();
      final api = ApiUsuariosFalsa((r) => switch (r.caminho) {
        '/areas-risco/3/historico' => [_historicoJson],
        '/areas-risco/3/inspecoes' => [_inspecaoJson],
        _ => throw UnimplementedError('Chamada inesperada: $r'),
      });
      final container = await criarContainer(api, cache);
      addTearDown(container.dispose);

      final historico = await container.read(historicoAreaRiscoProvider(3).future);
      final inspecoes = await container.read(inspecoesAreaProvider(3).future);

      expect(historico.dados.single.tipoOperacao, 'ALTERACAO');
      expect(inspecoes.dados.single.naoConformidades, 1);

      api.responder = (_) => throw const FalhaApi();
      container.invalidate(historicoAreaRiscoProvider(3));
      container.invalidate(inspecoesAreaProvider(3));

      final historicoOffline = await container.read(
        historicoAreaRiscoProvider(3).future,
      );
      final inspecoesOffline = await container.read(
        inspecoesAreaProvider(3).future,
      );

      expect(historicoOffline.somenteLeitura, isTrue);
      expect(inspecoesOffline.somenteLeitura, isTrue);
      expect(inspecoesOffline.dados.single.itens.single.conformidade, isFalse);
    });
  });
}
