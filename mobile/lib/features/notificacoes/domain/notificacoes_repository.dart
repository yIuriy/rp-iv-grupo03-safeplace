// Portas (interfaces) de consulta de notificações e operação de projeções (#322).

import '../data/notificacao.dart';
import '../data/projecao.dart';

abstract interface class NotificacoesRepository {
  /// `GET /api/notificacoes`: notificações de novos relatos aguardando triagem (UC09).
  Future<List<NotificacaoOcorrencia>> listarNotificacoesOcorrencia();

  /// `GET /api/notificacoes/acoes`: avisos de prazo e reatribuição de ações do plano (UC07).
  Future<List<NotificacaoAcao>> listarNotificacoesAcao();
}

abstract interface class ProjecoesRepository {
  /// `POST /api/projecoes/analise`: executa a análise de projeção de desgaste (UC10).
  Future<ResultadoAnaliseProjecao> solicitarAnalise();

  /// `GET /api/projecoes`: lista todas as projeções registradas no histórico.
  Future<List<ProjecaoSubstituicao>> listarProjecoes();

  /// `GET /api/projecoes/epi/{epiId}`: lista o histórico de projeções de um EPI específico.
  Future<List<ProjecaoSubstituicao>> listarProjecoesPorEpi(int epiId);

  /// `GET /api/projecoes/alertas?dataReferencia=`: emite a lista de alertas preventivos de reposição.
  Future<List<AlertaReposicao>> listarAlertas({String? dataReferencia});
}
