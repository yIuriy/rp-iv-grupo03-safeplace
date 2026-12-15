// Leituras com cache offline por conta (RNF08) e escritas de `/api/areas-risco`, `/api/setores` e
// `/api/areas-risco/{id}/inspecoes` (#318 e #323).
//
// ```dart
// ref.watch(areasRiscoProvider)                       // GET /api/areas-risco
// ref.watch(areasRiscoPorNivelProvider(NivelPerigo.alto)) // GET /api/areas-risco?nivelPerigo=ALTO
// ref.watch(areaRiscoProvider(3))                     // GET /api/areas-risco/3
// ref.watch(historicoAreaRiscoProvider(3))            // GET /api/areas-risco/3/historico (Gestor)
// ref.watch(setoresProvider)                          // GET /api/setores
// ref.watch(setorProvider(1))                         // GET /api/setores/1
// ref.watch(inspecoesAreaProvider(3))                 // GET /api/areas-risco/3/inspecoes (Gestor)
// ```
//
// Cada provider devolve `Consultado<T>`, que a tela mostra com `ConteudoComCache`.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_client_provider.dart';
import '../../../shared/offline/cache_offline.dart';
import '../domain/area_risco_repository.dart';
import 'area_risco.dart';
import 'historico_area.dart';
import 'inspecao.dart';

/// Escritas do módulo de áreas de risco, setores e inspeções. Os corpos seguem os `Request` do backend.
class AreasRiscoApi implements AreaRiscoRepository {
  const AreasRiscoApi(this._client);

  final ApiClient _client;

  @override
  Future<AreaRisco> cadastrarArea(DadosCadastroAreaRisco dados) async =>
      AreaRisco.ler(
        await _client.post(
          '/areas-risco',
          corpo: {
            'codigo': dados.codigo,
            'nome': dados.nome,
            'descricao': ?dados.descricao,
            'nivelPerigo': dados.nivelPerigo.codigo,
            'setorId': ?dados.setorId,
            'agentesRisco': dados.agentesRisco,
            'limites': dados.limites,
            'episObrigatoriosIds': dados.episObrigatoriosIds,
          },
        ),
      );

  @override
  Future<AreaRisco> atualizarArea(
    int id,
    DadosAtualizacaoAreaRisco dados,
  ) async => AreaRisco.ler(
    await _client.put(
      '/areas-risco/$id',
      corpo: {
        'nome': dados.nome,
        'descricao': ?dados.descricao,
        'nivelPerigo': dados.nivelPerigo.codigo,
        'setorId': ?dados.setorId,
        'agentesRisco': dados.agentesRisco,
        'limites': dados.limites,
        'episObrigatoriosIds': dados.episObrigatoriosIds,
        'justificativa': dados.justificativa,
      },
    ),
  );

  @override
  Future<Setor> cadastrarSetor(DadosSetor dados) async =>
      Setor.ler(await _client.post('/setores', corpo: _corpoSetor(dados)));

  @override
  Future<Setor> atualizarSetor(int id, DadosSetor dados) async =>
      Setor.ler(await _client.put('/setores/$id', corpo: _corpoSetor(dados)));

  @override
  Future<Inspecao> registrarInspecao(
    int areaId,
    DadosRegistroInspecao dados,
  ) async => Inspecao.ler(
    await _client.post(
      '/areas-risco/$areaId/inspecoes',
      corpo: {
        'dataInspecao': dados.dataInspecao,
        'itens': [
          for (final item in dados.itens)
            {
              'descricao': item.descricao,
              'conformidade': item.conformidade,
              'observacoes': ?item.observacoes,
            },
        ],
      },
    ),
  );

  static Map<String, Object?> _corpoSetor(DadosSetor dados) => {
    'nome': dados.nome,
    'descricao': ?dados.descricao,
    'localizacao': ?dados.localizacao,
    'status': dados.status.codigo,
  };
}

final areaRiscoRepositoryProvider = Provider<AreaRiscoRepository>(
  (ref) => AreasRiscoApi(ref.read(apiClientProvider)),
);

/// Mapa de riscos completo. Também alimenta o `AreaRiscoPicker` e o detalhe de tarefas.
final areasRiscoProvider =
    FutureProvider.autoDispose<Consultado<List<AreaRisco>>>(
      (ref) => consultarComCache(
        ref,
        chave: 'areas-risco',
        buscar: (api) => api.get('/areas-risco'),
        ler: lerAreasRisco,
      ),
      retry: (_, _) => null,
    );

/// Mapa de riscos filtrado no servidor pelo grau (`null` traz todas e compartilha o cache base).
final areasRiscoPorNivelProvider = FutureProvider.autoDispose
    .family<Consultado<List<AreaRisco>>, NivelPerigo?>(
      (ref, nivel) => consultarComCache(
        ref,
        chave: nivel == null
            ? 'areas-risco'
            : 'areas-risco?nivelPerigo=${nivel.codigo}',
        buscar: (api) => api.get(
          '/areas-risco',
          consulta: nivel == null ? null : {'nivelPerigo': nivel.codigo},
        ),
        ler: lerAreasRisco,
      ),
      retry: (_, _) => null,
    );

final areaRiscoProvider = FutureProvider.autoDispose
    .family<Consultado<AreaRisco>, int>(
      (ref, id) => consultarComCache(
        ref,
        chave: 'areas-risco/$id',
        buscar: (api) => api.get('/areas-risco/$id'),
        ler: AreaRisco.ler,
      ),
      retry: (_, _) => null,
    );

/// Histórico de alterações da área (`GET /api/areas-risco/{id}/historico`). Só o Gestor consulta.
final historicoAreaRiscoProvider = FutureProvider.autoDispose
    .family<Consultado<List<RegistroHistoricoArea>>, int>(
      (ref, id) => consultarComCache(
        ref,
        chave: 'areas-risco/$id/historico',
        buscar: (api) => api.get('/areas-risco/$id/historico'),
        ler: lerHistoricoArea,
      ),
      retry: (_, _) => null,
    );

/// Setores físicos. Também alimentam o filtro por setor das ocorrências e as tarefas.
final setoresProvider = FutureProvider.autoDispose<Consultado<List<Setor>>>(
  (ref) => consultarComCache(
    ref,
    chave: 'setores',
    buscar: (api) => api.get('/setores'),
    ler: lerSetores,
  ),
  retry: (_, _) => null,
);

final setorProvider = FutureProvider.autoDispose.family<Consultado<Setor>, int>(
  (ref, id) => consultarComCache(
    ref,
    chave: 'setores/$id',
    buscar: (api) => api.get('/setores/$id'),
    ler: Setor.ler,
  ),
  retry: (_, _) => null,
);

/// Inspeções registradas na área (`GET /api/areas-risco/{id}/inspecoes`). Só o Gestor consulta.
final inspecoesAreaProvider = FutureProvider.autoDispose
    .family<Consultado<List<Inspecao>>, int>(
      (ref, id) => consultarComCache(
        ref,
        chave: 'areas-risco/$id/inspecoes',
        buscar: (api) => api.get('/areas-risco/$id/inspecoes'),
        ler: lerInspecoes,
      ),
      retry: (_, _) => null,
    );
