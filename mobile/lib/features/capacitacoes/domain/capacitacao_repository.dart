// Contrato de escrita do módulo de capacitações (RF10, UC02, #192) e a consulta de aptidão. As
// leituras com cache offline ficam nos providers de `data/capacitacoes_api.dart`.

import '../data/capacitacao.dart';

/// Certificação já validada (`CadastrarCertificacaoInputDTO`). Datas em `aaaa-mm-dd`.
class DadosCertificacao {
  const DadosCertificacao({
    required this.colaboradorId,
    required this.nome,
    required this.dataEmissao,
    required this.dataVencimento,
  });

  final int colaboradorId;
  final String nome;
  final String dataEmissao;
  final String dataVencimento;

  Map<String, Object?> get corpo => {
    'nome': nome,
    'dataEmissao': dataEmissao,
    'dataVencimento': dataVencimento,
    'colaboradorId': colaboradorId,
  };
}

/// Treinamento já validado (`CadastrarTreinamentoInputDTO`). Opcionais vazios ficam fora do corpo.
class DadosTreinamento {
  const DadosTreinamento({
    required this.nome,
    this.conteudo,
    this.instrutor,
    required this.dataRealizacao,
    this.cargaHoraria,
    this.validadeMeses,
    required this.colaboradoresIds,
  });

  final String nome;
  final String? conteudo;
  final String? instrutor;
  final String dataRealizacao;
  final int? cargaHoraria;

  /// Sem validade, o treinamento não vence.
  final int? validadeMeses;
  final List<int> colaboradoresIds;

  Map<String, Object?> get corpo => {
    'nome': nome,
    'conteudo': ?conteudo,
    'instrutor': ?instrutor,
    'dataRealizacao': dataRealizacao,
    'cargaHoraria': ?cargaHoraria,
    'validadeMeses': ?validadeMeses,
    'colaboradoresIds': colaboradoresIds,
  };
}

/// Exigência já validada (`DefinirExigenciaInputDTO`): o alvo é uma tarefa ou um EPI.
class DadosExigencia {
  const DadosExigencia({
    required this.nomeCapacitacao,
    required this.tipo,
    required this.alvo,
    required this.alvoId,
  });

  final String nomeCapacitacao;
  final TipoCapacitacao tipo;
  final AlvoExigencia alvo;
  final int alvoId;

  Map<String, Object?> get corpo => {
    'nomeCapacitacao': nomeCapacitacao,
    'tipoCapacitacao': tipo.codigo,
    'alvo': alvo.codigo,
    'alvoId': alvoId,
  };
}

/// Escritas de `/api/capacitacoes`, todas exclusivas do Gestor de Segurança. Lançam a falha da API
/// para a tela mostrar a mensagem do backend.
abstract interface class CapacitacaoRepository {
  Future<Certificacao> cadastrarCertificacao(DadosCertificacao dados);

  /// Um registro para todos os colaboradores que realizaram o treinamento.
  Future<Treinamento> cadastrarTreinamento(DadosTreinamento dados);

  Future<ExigenciaDefinida> definirExigencia(DadosExigencia dados);

  /// Gestor e Supervisor. Consulta sem cache, porque o diagnóstico só vale com dados atuais.
  Future<Aptidao> consultarAptidao(int colaboradorId, int tarefaId);
}
