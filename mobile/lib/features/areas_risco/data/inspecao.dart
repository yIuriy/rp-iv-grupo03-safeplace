// Modelos defensivos de inspeções de áreas de risco (`InspecaoResponse` e `Item`), portados de
// `frontend/src/features/areas-risco/apiInspecoes.ts` (RF09, US09, #323).

import '../../../core/api/leitura.dart';

/// Item verificado em uma inspeção periódica de área de risco.
class ItemVerificado {
  const ItemVerificado({
    this.id,
    required this.descricao,
    this.conformidade,
    this.observacoes,
  });

  final int? id;
  final String descricao;

  /// `true` para conformidade, `false` para não conformidade, `null` se ausente ou inválido.
  final bool? conformidade;
  final String? observacoes;

  /// Lê um item verificado sem derrubar a tela diante de campos ausentes ou nulos.
  factory ItemVerificado.ler(Object? dado) {
    final b = objeto(dado, 'Item verificado inválido');
    final conformidade = b['conformidade'];
    return ItemVerificado(
      id: numeroOuNulo(b['id'])?.toInt(),
      descricao: texto(b['descricao'], 'Item sem descrição'),
      conformidade: conformidade is bool ? conformidade : null,
      observacoes: textoOuNulo(b['observacoes']),
    );
  }
}

/// Inspeção periódica registrada no histórico de uma área de risco.
class Inspecao {
  const Inspecao({
    this.id,
    this.areaRiscoId,
    this.dataInspecao,
    this.responsavelId,
    this.responsavelNome,
    required this.naoConformidades,
    this.itens = const [],
  });

  final int? id;
  final int? areaRiscoId;
  final DateTime? dataInspecao;
  final int? responsavelId;
  final String? responsavelNome;
  final int naoConformidades;
  final List<ItemVerificado> itens;

  /// Lê uma inspeção de forma defensiva. Quando `naoConformidades` não vem na resposta, calcula a
  /// contagem a partir dos itens marcados como não conformes.
  factory Inspecao.ler(Object? dado) {
    final b = objeto(dado, 'Inspeção inválida');
    final itens = listaOuVazia(b['itens'], ItemVerificado.ler);
    final contagem = numeroOuNulo(b['naoConformidades'])?.toInt();
    return Inspecao(
      id: numeroOuNulo(b['id'])?.toInt(),
      areaRiscoId: numeroOuNulo(b['areaRiscoId'])?.toInt(),
      dataInspecao: dataOuNula(b['dataInspecao']),
      responsavelId: numeroOuNulo(b['responsavelId'])?.toInt(),
      responsavelNome: textoOuNulo(b['responsavelNome']),
      naoConformidades:
          contagem ?? itens.where((item) => item.conformidade == false).length,
      itens: itens,
    );
  }
}

/// Lê a lista de inspeções devolvida por `GET /api/areas-risco/{id}/inspecoes`.
List<Inspecao> lerInspecoes(Object? dado) =>
    lista(dado, Inspecao.ler, 'Esperava uma lista de inspeções');
