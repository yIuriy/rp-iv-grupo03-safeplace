// Validação local do cadastro e edição de área de risco (UC03, #323), portada de
// `frontend/src/features/areas-risco/AreaRiscoFormDialog.tsx` com a exigência de justificativa
// obrigatória na edição definida nos critérios da issue.

import '../data/area_risco.dart';
import 'area_risco_repository.dart';

/// Separa os agentes digitados por vírgula, removendo espaços extras e entradas vazias.
List<String> separarAgentesRisco(String texto) => [
  for (final parte in texto.split(','))
    if (parte.trim().isNotEmpty) parte.trim(),
];

String? validarCodigoArea(String? valor) =>
    (valor ?? '').trim().isEmpty ? 'O código da área é obrigatório.' : null;

String? validarNomeArea(String? valor) =>
    (valor ?? '').trim().isEmpty ? 'O nome da área é obrigatório.' : null;

String? validarNivelPerigoArea(NivelPerigo? valor) =>
    valor == null ? 'Selecione o grau de perigo da área.' : null;

String? validarLimitesArea(String? valor) => (valor ?? '').trim().isEmpty
    ? 'Os limites físicos ou operacionais são obrigatórios.'
    : null;

String? validarAgentesRisco(String? valor) =>
    separarAgentesRisco(valor ?? '').isEmpty
    ? 'Ao menos um agente de risco deve ser informado.'
    : null;

String? validarEpisObrigatorios(Iterable<int> episIds) => episIds.isEmpty
    ? 'A área de risco exige ao menos um EPI obrigatório para acesso.'
    : null;

/// Justificativa obrigatória na edição da área de risco para auditoria no histórico.
String? validarJustificativaEdicao(String? valor) => (valor ?? '').trim().isEmpty
    ? 'Informe a justificativa da alteração.'
    : null;

String? _opcional(String valor) {
  final limpo = valor.trim();
  return limpo.isEmpty ? null : limpo;
}

/// Valida os campos de cadastro e devolve o corpo pronto para a API ou `null` quando inválido.
DadosCadastroAreaRisco? montarCadastroArea({
  required String codigo,
  required String nome,
  String descricao = '',
  required NivelPerigo? nivelPerigo,
  int? setorId,
  required String agentesTexto,
  required String limites,
  required Iterable<int> episObrigatoriosIds,
}) {
  final epis = episObrigatoriosIds.toSet().toList()..sort();
  if (validarCodigoArea(codigo) != null ||
      validarNomeArea(nome) != null ||
      validarNivelPerigoArea(nivelPerigo) != null ||
      validarLimitesArea(limites) != null ||
      validarAgentesRisco(agentesTexto) != null ||
      validarEpisObrigatorios(epis) != null) {
    return null;
  }
  return DadosCadastroAreaRisco(
    codigo: codigo.trim(),
    nome: nome.trim(),
    descricao: _opcional(descricao),
    nivelPerigo: nivelPerigo!,
    setorId: setorId,
    agentesRisco: separarAgentesRisco(agentesTexto),
    limites: limites.trim(),
    episObrigatoriosIds: epis,
  );
}

/// Valida os campos de edição (incluindo justificativa obrigatória) e devolve o corpo ou `null`.
DadosAtualizacaoAreaRisco? montarAtualizacaoArea({
  required String nome,
  String descricao = '',
  required NivelPerigo? nivelPerigo,
  int? setorId,
  required String agentesTexto,
  required String limites,
  required Iterable<int> episObrigatoriosIds,
  required String justificativa,
}) {
  final epis = episObrigatoriosIds.toSet().toList()..sort();
  if (validarNomeArea(nome) != null ||
      validarNivelPerigoArea(nivelPerigo) != null ||
      validarLimitesArea(limites) != null ||
      validarAgentesRisco(agentesTexto) != null ||
      validarEpisObrigatorios(epis) != null ||
      validarJustificativaEdicao(justificativa) != null) {
    return null;
  }
  return DadosAtualizacaoAreaRisco(
    nome: nome.trim(),
    descricao: _opcional(descricao),
    nivelPerigo: nivelPerigo!,
    setorId: setorId,
    agentesRisco: separarAgentesRisco(agentesTexto),
    limites: limites.trim(),
    episObrigatoriosIds: epis,
    justificativa: justificativa.trim(),
  );
}
