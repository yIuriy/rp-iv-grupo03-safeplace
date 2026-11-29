// Chamadas de `/api/capacitacoes` (RF10, UC02, US10). Leituras com cache offline somente leitura
// por conta (RNF08); escritas e aptidão vão sempre ao servidor.
//
// ```dart
// ref.watch(capacitacoesColaboradoresProvider(null))                         // todos
// ref.watch(capacitacoesColaboradoresProvider(SituacaoCertificacao.vencida)) // ?situacao=VENCIDA
// ref.watch(capacitacoesColaboradorProvider(3))                              // /colaboradores/3
// ref.watch(alertasCapacitacaoProvider)                                      // /alertas
// ```
//
// Gestor e Supervisor consultam; só o Gestor cadastra (matriz do `SecurityConfig`).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_client_provider.dart';
import '../../../shared/offline/cache_offline.dart';
import '../domain/capacitacao_repository.dart';
import 'capacitacao.dart';

class CapacitacoesApi implements CapacitacaoRepository {
  const CapacitacoesApi(this._client);

  final ApiClient _client;

  @override
  Future<Certificacao> cadastrarCertificacao(DadosCertificacao dados) async =>
      Certificacao.ler(
        await _client.post('/capacitacoes/certificacoes', corpo: dados.corpo),
      );

  @override
  Future<Treinamento> cadastrarTreinamento(DadosTreinamento dados) async =>
      Treinamento.ler(
        await _client.post('/capacitacoes/treinamentos', corpo: dados.corpo),
      );

  @override
  Future<ExigenciaDefinida> definirExigencia(DadosExigencia dados) async {
    final resposta = await _client.post(
      '/capacitacoes/exigencias',
      corpo: dados.corpo,
    );
    // O web descarta a resposta; sem corpo legível, vale o que foi enviado e aceito (201).
    if (resposta is Map<String, Object?>) {
      return ExigenciaDefinida.ler(resposta);
    }
    return ExigenciaDefinida(
      nomeCapacitacao: dados.nomeCapacitacao,
      tipo: dados.tipo,
      alvo: dados.alvo,
      alvoId: dados.alvoId,
    );
  }

  @override
  Future<Aptidao> consultarAptidao(int colaboradorId, int tarefaId) async =>
      Aptidao.ler(
        await _client.get(
          '/capacitacoes/colaboradores/$colaboradorId/aptidao',
          consulta: {'tarefaId': tarefaId},
        ),
      );
}

final capacitacaoRepositoryProvider = Provider<CapacitacaoRepository>(
  (ref) => CapacitacoesApi(ref.read(apiClientProvider)),
);

/// Colaboradores com a situação das certificações, filtrados no servidor (`null` traz todos,
/// inclusive quem não tem certificação).
final capacitacoesColaboradoresProvider = FutureProvider.autoDispose
    .family<Consultado<List<ResumoColaborador>>, SituacaoCertificacao?>(
      (ref, situacao) => consultarComCache(
        ref,
        chave: situacao == null
            ? 'capacitacoes/colaboradores'
            : 'capacitacoes/colaboradores?situacao=${situacao.codigo}',
        buscar: (api) => api.get(
          '/capacitacoes/colaboradores',
          consulta: situacao == null ? null : {'situacao': situacao.codigo},
        ),
        ler: lerResumosColaboradores,
      ),
      retry: (_, _) => null,
    );

/// Certificações, treinamentos e pendências de um colaborador.
final capacitacoesColaboradorProvider = FutureProvider.autoDispose
    .family<Consultado<CapacitacoesColaborador>, int>(
      (ref, id) => consultarComCache(
        ref,
        chave: 'capacitacoes/colaboradores/$id',
        buscar: (api) => api.get('/capacitacoes/colaboradores/$id'),
        ler: CapacitacoesColaborador.ler,
      ),
      retry: (_, _) => null,
    );

/// Vencidas, próximas do vencimento e colaboradores sem certificação, calculados na data da consulta.
final alertasCapacitacaoProvider =
    FutureProvider.autoDispose<Consultado<AlertasCapacitacao>>(
      (ref) => consultarComCache(
        ref,
        chave: 'capacitacoes/alertas',
        buscar: (api) => api.get('/capacitacoes/alertas'),
        ler: AlertasCapacitacao.ler,
      ),
      retry: (_, _) => null,
    );

/// Depois de um cadastro, as três leituras do módulo podem ter mudado.
void invalidarCapacitacoes(WidgetRef ref) {
  ref.invalidate(capacitacoesColaboradoresProvider);
  ref.invalidate(capacitacoesColaboradorProvider);
  ref.invalidate(alertasCapacitacaoProvider);
}
