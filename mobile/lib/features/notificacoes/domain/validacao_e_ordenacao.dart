// Regras puras de domínio do módulo de notificações e projeções (#322):
// - ordenação de alertas preventivos de reposição por urgência;
// - seleção da projeção mais recente por EPI (portada de `apiProjecoes.ts`);
// - validação local da data de referência opcional para `GET /api/projecoes/alertas`.

import '../../../shared/formularios/data.dart';
import '../data/projecao.dart';

/// Valida a data de referência opcional (`dd/mm/aaaa`). Em branco é aceito (usa o padrão do servidor).
String? validarDataReferencia(String? valor) {
  final limpo = valor?.trim() ?? '';
  if (limpo.isEmpty) return null;
  if (lerData(limpo) == null) {
    return 'Informe uma data válida no formato dd/mm/aaaa.';
  }
  return null;
}

/// Converte a data digitada (`dd/mm/aaaa`) para o formato ISO (`aaaa-mm-dd`) esperado pela API,
/// ou `null` se estiver em branco ou inválida.
String? converterDataReferenciaIso(String? valor) {
  final limpo = valor?.trim() ?? '';
  if (limpo.isEmpty) return null;
  final data = lerData(limpo);
  return data == null ? null : dataIso(data);
}

/// Ordena os alertas de reposição por urgência (#322):
/// 1. Nível de prioridade (`CRITICA` > `ALTA` > `MEDIA` > `BAIXA`);
/// 2. Menor `diasRestantes` (vencidos `< 0` primeiro; `null` de estoque crítico equivale a `0`);
/// 3. Ordem alfabética pelo nome do EPI e identificador.
List<AlertaReposicao> ordenarAlertasPorUrgencia(List<AlertaReposicao> alertas) {
  final copia = List<AlertaReposicao>.of(alertas);
  copia.sort((a, b) {
    final pesoA = a.prioridade?.pesoUrgencia ?? 4;
    final pesoB = b.prioridade?.pesoUrgencia ?? 4;
    if (pesoA != pesoB) return pesoA.compareTo(pesoB);

    final diasA = a.diasRestantes ?? 0;
    final diasB = b.diasRestantes ?? 0;
    if (diasA != diasB) return diasA.compareTo(diasB);

    final porNome = a.nomeEpi.toLowerCase().compareTo(b.nomeEpi.toLowerCase());
    if (porNome != 0) return porNome;

    return (a.epiId ?? 0).compareTo(b.epiId ?? 0);
  });
  return copia;
}

/// Cada análise grava novas projeções; a listagem principal mostra só a mais recente de cada EPI,
/// ordenada da data estimada de descarte mais próxima para a mais distante (`apiProjecoes.ts`).
List<ProjecaoSubstituicao> maisRecentesPorEpi(
  List<ProjecaoSubstituicao> projecoes,
) {
  final porEpi = <int, ProjecaoSubstituicao>{};
  final semEpiId = <ProjecaoSubstituicao>[];

  for (final projecao in projecoes) {
    final epiId = projecao.epiId;
    if (epiId == null) {
      semEpiId.add(projecao);
      continue;
    }
    final atual = porEpi[epiId];
    if (atual == null || _ehMaisRecente(projecao, atual)) {
      porEpi[epiId] = projecao;
    }
  }

  final resultado = [...porEpi.values, ...semEpiId];
  resultado.sort((a, b) {
    final descarteA = a.dataEstimadaDescarte;
    final descarteB = b.dataEstimadaDescarte;
    if (descarteA == null && descarteB == null) {
      return (a.epiId ?? 0).compareTo(b.epiId ?? 0);
    }
    if (descarteA == null) return 1;
    if (descarteB == null) return -1;
    final comp = descarteA.compareTo(descarteB);
    if (comp != 0) return comp;
    return (a.epiId ?? 0).compareTo(b.epiId ?? 0);
  });
  return resultado;
}

bool _ehMaisRecente(
  ProjecaoSubstituicao candidata,
  ProjecaoSubstituicao atual,
) {
  final dataCandidata = candidata.dataProjecao;
  final dataAtual = atual.dataProjecao;
  if (dataCandidata != null && dataAtual != null) {
    final comp = dataCandidata.compareTo(dataAtual);
    if (comp != 0) return comp > 0;
  } else if (dataCandidata != null && dataAtual == null) {
    return true;
  } else if (dataCandidata == null && dataAtual != null) {
    return false;
  }
  return (candidata.id ?? 0) > (atual.id ?? 0);
}
