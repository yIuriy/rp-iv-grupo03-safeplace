// Modelo defensivo do histórico de alterações de uma área de risco (`RegistroHistoricoResponse`,
// `GET /api/areas-risco/{id}/historico`), exclusivo do Gestor de Segurança (UC03, #323).

import '../../../core/api/leitura.dart';

/// Entrada do histórico de alterações de uma área de risco, da mais recente para a mais antiga.
class RegistroHistoricoArea {
  const RegistroHistoricoArea({
    this.id,
    this.tipoOperacao,
    this.dataHora,
    this.responsavel,
    this.descricao,
  });

  final int? id;
  final String? tipoOperacao;
  final DateTime? dataHora;

  /// Identificação (e-mail ou nome) de quem realizou a operação.
  final String? responsavel;
  final String? descricao;

  /// Lê um objeto JSON de forma defensiva: campos ausentes ou de tipo inválido viram `null`.
  factory RegistroHistoricoArea.ler(Object? dado) {
    final b = objeto(dado, 'Registro de histórico inválido');
    return RegistroHistoricoArea(
      id: numeroOuNulo(b['id'])?.toInt(),
      tipoOperacao: textoOuNulo(b['tipoOperacao']),
      dataHora: dataOuNula(b['dataHora']),
      responsavel: textoOuNulo(b['responsavel']),
      descricao: textoOuNulo(b['descricao']),
    );
  }
}

/// Lê a lista de registros de histórico devolvida por `GET /api/areas-risco/{id}/historico`.
List<RegistroHistoricoArea> lerHistoricoArea(Object? dado) =>
    lista(dado, RegistroHistoricoArea.ler, 'Esperava uma lista de registros de histórico');
