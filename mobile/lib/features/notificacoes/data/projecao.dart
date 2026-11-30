// Modelos de projeções de substituição e alertas preventivos de reposição de EPIs (#322, RF21, UC10, US21):
// espelham `frontend/src/features/emprestimos/apiProjecoes.ts` e `formatos.ts` com leitura defensiva.

import '../../../core/api/leitura.dart';

/// Projeção de substituição registrada para um EPI (`ProjecaoSubstituicaoOutputDTO`).
class ProjecaoSubstituicao {
  const ProjecaoSubstituicao({
    required this.id,
    required this.epiId,
    required this.nomeEpi,
    required this.dataProjecao,
    required this.dataEstimadaDescarte,
    required this.justificativa,
    required this.validadeCa,
    required this.quantidadeDisponivel,
    required this.estoqueMinimo,
  });

  factory ProjecaoSubstituicao.ler(Object? dado) {
    final bruto = objeto(dado, 'Registro de projeção inválido');
    final epiId = numeroOuNulo(bruto['epiId'])?.toInt();
    return ProjecaoSubstituicao(
      id: numeroOuNulo(bruto['id'])?.toInt(),
      epiId: epiId,
      nomeEpi: texto(
        bruto['nomeEpi'],
        epiId == null ? 'EPI não identificado' : 'EPI $epiId',
      ),
      dataProjecao: dataOuNula(bruto['dataProjecao']),
      dataEstimadaDescarte: dataOuNula(bruto['dataEstimadaDescarte']),
      justificativa: texto(
        bruto['justificativa'],
        'Justificativa não informada pelo servidor.',
      ),
      validadeCa: dataOuNula(bruto['validadeCa']),
      quantidadeDisponivel: numeroOuNulo(bruto['quantidadeDisponivel'])
          ?.toInt(),
      estoqueMinimo: numeroOuNulo(bruto['estoqueMinimo'])?.toInt(),
    );
  }

  final int? id;
  final int? epiId;
  final String nomeEpi;
  final DateTime? dataProjecao;
  final DateTime? dataEstimadaDescarte;
  final String justificativa;
  final DateTime? validadeCa;
  final int? quantidadeDisponivel;
  final int? estoqueMinimo;

  String get saldoExibicao {
    final qtd = quantidadeDisponivel;
    if (qtd == null) return 'Não informado';
    final min = estoqueMinimo;
    if (min == null) return '$qtd';
    return '$qtd (mínimo $min)';
  }
}

/// Prioridade devolvida pelo backend para alertas de reposição (`AlertaSubstituicaoOutputDTO`).
enum PrioridadeAlerta {
  critica('CRITICA', 'Crítica', 0),
  alta('ALTA', 'Alta', 1),
  media('MEDIA', 'Média', 2),
  baixa('BAIXA', 'Baixa', 3);

  const PrioridadeAlerta(this.codigo, this.rotulo, this.pesoUrgencia);

  final String codigo;
  final String rotulo;

  /// Menor peso = maior urgência na ordenação.
  final int pesoUrgencia;

  static PrioridadeAlerta? de(String? valor) {
    if (valor == null) return null;
    final normalizado = valor.trim().toUpperCase();
    for (final item in values) {
      if (item.codigo == normalizado) return item;
    }
    return null;
  }
}

/// Alerta preventivo da lista de reposição (`GET /api/projecoes/alertas`, `AlertaSubstituicaoOutputDTO`).
class AlertaReposicao {
  const AlertaReposicao({
    required this.epiId,
    required this.nomeEpi,
    required this.tipoAlerta,
    required this.mensagem,
    required this.dataLimiteEstimada,
    required this.diasRestantes,
    required this.prioridade,
    required this.prioridadeGravada,
  });

  factory AlertaReposicao.ler(Object? dado) {
    final bruto = objeto(dado, 'Alerta de reposição inválido');
    final epiId = numeroOuNulo(bruto['epiId'])?.toInt();
    final prioridadeTexto = textoOuNulo(bruto['prioridade']);
    return AlertaReposicao(
      epiId: epiId,
      nomeEpi: texto(
        bruto['nomeEpi'],
        epiId == null ? 'EPI não identificado' : 'EPI $epiId',
      ),
      tipoAlerta: texto(bruto['tipoAlerta'], ''),
      mensagem: texto(bruto['mensagem'], 'Sem mensagem.'),
      dataLimiteEstimada: dataOuNula(bruto['dataLimiteEstimada']),
      diasRestantes: numeroOuNulo(bruto['diasRestantes'])?.toInt(),
      prioridade: PrioridadeAlerta.de(prioridadeTexto),
      prioridadeGravada: prioridadeTexto ?? '',
    );
  }

  final int? epiId;
  final String nomeEpi;
  final String tipoAlerta;
  final String mensagem;
  final DateTime? dataLimiteEstimada;
  final int? diasRestantes;
  final PrioridadeAlerta? prioridade;
  final String prioridadeGravada;

  String get rotuloTipo => rotuloDoAlerta(tipoAlerta);

  String get rotuloPrioridade =>
      prioridade?.rotulo ??
      (prioridadeGravada.trim().isEmpty
          ? 'Média'
          : _legivel(prioridadeGravada));

  String get textoPrazo => textoDosDiasRestantes(diasRestantes);
}

/// Rótulo legível do tipo de alerta, portado de `frontend/src/features/emprestimos/formatos.ts`.
String rotuloDoAlerta(String tipo) => switch (tipo.trim().toUpperCase()) {
  'DESCARTE_PROXIMO' => 'Descarte próximo',
  'CA_PROXIMO_VENCIMENTO' => 'CA perto do vencimento',
  'ESTOQUE_CRITICO' => 'Estoque crítico',
  '' => 'Alerta preventivo',
  _ => _legivel(tipo),
};

/// Texto amigável dos dias restantes, portado de `frontend/src/features/emprestimos/formatos.ts`.
String textoDosDiasRestantes(int? dias) {
  if (dias == null) return 'Não se aplica';
  if (dias == 0) return 'Hoje';
  if (dias < 0) {
    final atraso = -dias;
    return atraso == 1 ? 'Vencido há 1 dia' : 'Vencido há $atraso dias';
  }
  return dias == 1 ? '1 dia' : '$dias dias';
}

/// Pendência reportada por `POST /api/projecoes/analise` (`FalhaProjecaoOutputDTO`, UC10 Exceção I).
class PendenciaProjecao {
  const PendenciaProjecao({
    required this.epiId,
    required this.nomeEpi,
    required this.motivo,
  });

  factory PendenciaProjecao.ler(Object? dado) {
    final bruto = objeto(dado, 'Pendência da análise inválida');
    final epiId = numeroOuNulo(bruto['epiId'])?.toInt();
    return PendenciaProjecao(
      epiId: epiId,
      nomeEpi: texto(
        bruto['nomeEpi'],
        epiId == null ? 'EPI não identificado' : 'EPI $epiId',
      ),
      motivo: texto(
        bruto['motivoFalha'],
        'Motivo não informado pelo servidor.',
      ),
    );
  }

  final int? epiId;
  final String nomeEpi;
  final String motivo;
}

/// Resumo de `POST /api/projecoes/analise` (`ResultadoAnaliseSubstituicaoDTO`).
class ResultadoAnaliseProjecao {
  const ResultadoAnaliseProjecao({
    required this.pendencias,
    required this.totalProcessados,
    required this.totalSucesso,
    required this.totalPendencias,
  });

  factory ResultadoAnaliseProjecao.ler(Object? dado) {
    final bruto = objeto(dado, 'Resultado da análise inválido');
    final projecoes = bruto['projecoes'];
    final calculadas = projecoes is List ? projecoes.length : 0;
    final pendencias = listaOuVazia(
      bruto['pendenciasFalhas'],
      PendenciaProjecao.ler,
    );
    return ResultadoAnaliseProjecao(
      pendencias: pendencias,
      totalProcessados:
          numeroOuNulo(bruto['totalProcessados'])?.toInt() ??
          (calculadas + pendencias.length),
      totalSucesso: numeroOuNulo(bruto['totalSucesso'])?.toInt() ?? calculadas,
      totalPendencias:
          numeroOuNulo(bruto['totalPendencias'])?.toInt() ?? pendencias.length,
    );
  }

  final List<PendenciaProjecao> pendencias;
  final int totalProcessados;
  final int totalSucesso;
  final int totalPendencias;
}

String _legivel(String bruto) {
  final limpo = bruto.trim().replaceAll('_', ' ').toLowerCase();
  if (limpo.isEmpty) return 'Alerta';
  return '${limpo[0].toUpperCase()}${limpo.substring(1)}';
}
