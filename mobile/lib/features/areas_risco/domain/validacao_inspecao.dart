// Validação local do registro de inspeção de área de risco (RF09, US09), portada de
// `frontend/src/features/areas-risco/validacaoInspecao.ts`: data obrigatória e não posterior a
// hoje, ao menos um item verificado, cada item com referência avaliada e resultado.

import '../../../shared/formularios/data.dart';
import 'area_risco_repository.dart';

const mensagemInspecaoSemItens =
    'Informe ao menos um item verificado com seu resultado.';

/// Rascunho editável de um item no checklist de inspeção.
class RascunhoItemInspecao {
  const RascunhoItemInspecao({
    required this.chave,
    this.descricao = '',
    this.conformidade,
    this.observacoes = '',
  });

  final int chave;
  final String descricao;

  /// `true` para conformidade, `false` para não conformidade, `null` enquanto não escolhido.
  final bool? conformidade;
  final String observacoes;

  RascunhoItemInspecao copiarCom({
    String? descricao,
    bool? conformidade,
    String? observacoes,
  }) => RascunhoItemInspecao(
    chave: chave,
    descricao: descricao ?? this.descricao,
    conformidade: conformidade ?? this.conformidade,
    observacoes: observacoes ?? this.observacoes,
  );
}

class ErrosItemInspecao {
  const ErrosItemInspecao({this.descricao, this.conformidade});

  final String? descricao;
  final String? conformidade;

  bool get temErro => descricao != null || conformidade != null;
}

class ErrosInspecao {
  const ErrosInspecao({
    this.dataInspecao,
    this.itensGeral,
    this.itens = const {},
  });

  final String? dataInspecao;
  final String? itensGeral;
  final Map<int, ErrosItemInspecao> itens;

  bool get temErro =>
      dataInspecao != null || itensGeral != null || itens.isNotEmpty;
}

/// Valida a data `dd/mm/aaaa`: obrigatória, existente no calendário e não posterior a hoje.
String? validarDataInspecao(String? valor, {DateTime? referencia}) {
  final digitado = (valor ?? '').trim();
  if (digitado.isEmpty) {
    return 'Informe a data em que a inspeção foi realizada.';
  }
  final data = lerData(digitado);
  if (data == null) {
    return 'Informe uma data válida, no formato dd/mm/aaaa.';
  }
  if (data.isAfter(hoje(referencia))) {
    return 'A data da inspeção não pode ser posterior a hoje.';
  }
  return null;
}

String? validarDescricaoItemInspecao(String? valor) =>
    (valor ?? '').trim().isEmpty
    ? 'Informe a norma ou referência avaliada.'
    : null;

String? validarConformidadeItemInspecao(bool? valor) =>
    valor == null ? 'Indique conformidade ou não conformidade.' : null;

/// Valida toda a inspeção antes do envio. Inspeção sem itens é recusada localmente.
({DadosRegistroInspecao? dados, ErrosInspecao erros}) validarInspecao({
  required String dataInspecao,
  required List<RascunhoItemInspecao> itens,
  DateTime? referencia,
}) {
  final erroData = validarDataInspecao(dataInspecao, referencia: referencia);
  final erroItensGeral = itens.isEmpty ? mensagemInspecaoSemItens : null;
  final errosPorItem = <int, ErrosItemInspecao>{};

  for (final item in itens) {
    final erro = ErrosItemInspecao(
      descricao: validarDescricaoItemInspecao(item.descricao),
      conformidade: validarConformidadeItemInspecao(item.conformidade),
    );
    if (erro.temErro) errosPorItem[item.chave] = erro;
  }

  final erros = ErrosInspecao(
    dataInspecao: erroData,
    itensGeral: erroItensGeral,
    itens: errosPorItem,
  );
  if (erros.temErro) return (dados: null, erros: erros);

  final data = lerData(dataInspecao)!;
  return (
    erros: erros,
    dados: DadosRegistroInspecao(
      dataInspecao: dataIso(data),
      itens: [
        for (final item in itens)
          DadosItemInspecao(
            descricao: item.descricao.trim(),
            conformidade: item.conformidade!,
            observacoes: item.observacoes.trim().isEmpty
                ? null
                : item.observacoes.trim(),
          ),
      ],
    ),
  );
}
