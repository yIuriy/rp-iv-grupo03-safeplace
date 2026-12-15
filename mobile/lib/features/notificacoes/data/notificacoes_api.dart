// Implementação HTTP e provedores com cache offline (RNF08) para notificações e projeções (#322).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_client_provider.dart';
import '../../../core/api/erros.dart';
import '../../../core/api/leitura.dart';
import '../../../shared/offline/cache_offline.dart';
import '../domain/notificacoes_repository.dart';
import 'notificacao.dart';
import 'projecao.dart';

class NotificacoesApi implements NotificacoesRepository {
  const NotificacoesApi(this._client);

  final ApiClient _client;

  @override
  Future<List<NotificacaoOcorrencia>> listarNotificacoesOcorrencia() async =>
      lista(
        await _client.get('/notificacoes'),
        NotificacaoOcorrencia.ler,
        'Lista de notificações de ocorrências inválida',
      );

  @override
  Future<List<NotificacaoAcao>> listarNotificacoesAcao() async => lista(
    await _client.get('/notificacoes/acoes'),
    NotificacaoAcao.ler,
    'Lista de notificações de ações inválida',
  );
}

class ProjecoesApi implements ProjecoesRepository {
  const ProjecoesApi(this._client);

  final ApiClient _client;

  @override
  Future<ResultadoAnaliseProjecao> solicitarAnalise() async =>
      ResultadoAnaliseProjecao.ler(await _client.post('/projecoes/analise'));

  @override
  Future<List<ProjecaoSubstituicao>> listarProjecoes() async => lista(
    await _client.get('/projecoes'),
    ProjecaoSubstituicao.ler,
    'Lista de projeções inválida',
  );

  @override
  Future<List<ProjecaoSubstituicao>> listarProjecoesPorEpi(int epiId) async =>
      lista(
        await _client.get('/projecoes/epi/$epiId'),
        ProjecaoSubstituicao.ler,
        'Histórico de projeções do EPI inválido',
      );

  @override
  Future<List<AlertaReposicao>> listarAlertas({String? dataReferencia}) async {
    final dataLimpa = dataReferencia?.trim();
    final consulta = dataLimpa != null && dataLimpa.isNotEmpty
        ? <String, Object?>{'dataReferencia': dataLimpa}
        : null;
    return lista(
      await _client.get('/projecoes/alertas', consulta: consulta),
      AlertaReposicao.ler,
      'Lista de alertas de reposição inválida',
    );
  }
}

final notificacoesRepositoryProvider = Provider<NotificacoesRepository>(
  (ref) => NotificacoesApi(ref.watch(apiClientProvider)),
);

final projecoesRepositoryProvider = Provider<ProjecoesRepository>(
  (ref) => ProjecoesApi(ref.watch(apiClientProvider)),
);

/// Descritor de falhas de consulta de notificações.
final descreverFalhaDeNotificacoes = criarDescritorDeFalha(
  porStatus: {
    403: fixa('Somente o Gestor de Segurança pode consultar as notificações.'),
  },
  padrao: 'Não foi possível carregar as notificações.',
);

/// Descritor de falhas de consulta de projeções e alertas de reposição.
final descreverFalhaDeProjecoes = criarDescritorDeFalha(
  porStatus: {
    403: fixa(
      'Somente o Gestor de Segurança pode consultar as projeções de EPIs.',
    ),
  },
  padrao: 'Não foi possível carregar as projeções.',
);

/// Descritor de falhas da solicitação de análise (`POST /api/projecoes/analise`), portado de `apiProjecoes.ts`.
final descreverFalhaDeAnalise = criarDescritorDeFalha(
  porStatus: {
    403: fixa(
      'Somente o Gestor de Segurança pode solicitar a análise de projeção.',
    ),
  },
  padrao: 'Não foi possível concluir a análise de projeção agora. Tente novamente em alguns instantes.',
);

/// Consulta de `GET /api/notificacoes` com cópia offline somente leitura por conta (RNF08).
final notificacoesOcorrenciaProvider =
    FutureProvider<Consultado<List<NotificacaoOcorrencia>>>(
      (ref) => consultarComCache(
        ref,
        chave: 'notificacoes.ocorrencias',
        buscar: (api) => api.get('/notificacoes'),
        ler: (json) => lista(
          json,
          NotificacaoOcorrencia.ler,
          'Lista de notificações de ocorrências inválida',
        ),
      ),
    );

/// Consulta de `GET /api/notificacoes/acoes` com cópia offline somente leitura por conta (RNF08).
final notificacoesAcaoProvider =
    FutureProvider<Consultado<List<NotificacaoAcao>>>(
      (ref) => consultarComCache(
        ref,
        chave: 'notificacoes.acoes',
        buscar: (api) => api.get('/notificacoes/acoes'),
        ler: (json) => lista(
          json,
          NotificacaoAcao.ler,
          'Lista de notificações de ações inválida',
        ),
      ),
    );

/// Consulta de `GET /api/projecoes` com cópia offline somente leitura por conta (RNF08).
final projecoesProvider =
    FutureProvider<Consultado<List<ProjecaoSubstituicao>>>(
      (ref) => consultarComCache(
        ref,
        chave: 'projecoes.lista',
        buscar: (api) => api.get('/projecoes'),
        ler: (json) => lista(
          json,
          ProjecaoSubstituicao.ler,
          'Lista de projeções inválida',
        ),
      ),
    );

/// Consulta de `GET /api/projecoes/epi/{epiId}` com cópia offline somente leitura por conta (RNF08).
final projecoesPorEpiProvider =
    FutureProvider.family<Consultado<List<ProjecaoSubstituicao>>, int>(
      (ref, epiId) => consultarComCache(
        ref,
        chave: 'projecoes.epi.$epiId',
        buscar: (api) => api.get('/projecoes/epi/$epiId'),
        ler: (json) => lista(
          json,
          ProjecaoSubstituicao.ler,
          'Histórico de projeções do EPI inválido',
        ),
      ),
    );

/// Consulta de `GET /api/projecoes/alertas?dataReferencia=` com cópia offline por conta (RNF08).
final alertasReposicaoProvider =
    FutureProvider.family<Consultado<List<AlertaReposicao>>, String?>((
      ref,
      dataReferencia,
    ) {
      final dataLimpa = dataReferencia?.trim();
      final temData = dataLimpa != null && dataLimpa.isNotEmpty;
      final sufixo = temData ? dataLimpa : 'padrao';
      return consultarComCache(
        ref,
        chave: 'projecoes.alertas.$sufixo',
        buscar: (api) => api.get(
          '/projecoes/alertas',
          consulta: temData ? {'dataReferencia': dataLimpa} : null,
        ),
        ler: (json) => lista(
          json,
          AlertaReposicao.ler,
          'Lista de alertas de reposição inválida',
        ),
      );
    });
