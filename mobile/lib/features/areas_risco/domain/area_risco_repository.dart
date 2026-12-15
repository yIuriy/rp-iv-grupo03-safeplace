// Contratos de escrita do módulo de áreas de risco, setores e inspeções (RF05, UC03, RF09, #323).
// As leituras com cache offline ficam nos providers de `data/areas_risco_api.dart`.

import '../data/area_risco.dart';
import '../data/inspecao.dart';

/// Corpo validado de `POST /api/areas-risco` (`CriarAreaRiscoRequest`).
class DadosCadastroAreaRisco {
  const DadosCadastroAreaRisco({
    required this.codigo,
    required this.nome,
    this.descricao,
    required this.nivelPerigo,
    this.setorId,
    required this.agentesRisco,
    required this.limites,
    required this.episObrigatoriosIds,
  });

  final String codigo;
  final String nome;
  final String? descricao;
  final NivelPerigo nivelPerigo;
  final int? setorId;
  final List<String> agentesRisco;
  final String limites;
  final List<int> episObrigatoriosIds;
}

/// Corpo validado de `PUT /api/areas-risco/{id}` (`AtualizarAreaRiscoRequest`).
/// O código da área não muda após o cadastro e a justificativa é obrigatória na edição.
class DadosAtualizacaoAreaRisco {
  const DadosAtualizacaoAreaRisco({
    required this.nome,
    this.descricao,
    required this.nivelPerigo,
    this.setorId,
    required this.agentesRisco,
    required this.limites,
    required this.episObrigatoriosIds,
    required this.justificativa,
  });

  final String nome;
  final String? descricao;
  final NivelPerigo nivelPerigo;
  final int? setorId;
  final List<String> agentesRisco;
  final String limites;
  final List<int> episObrigatoriosIds;
  final String justificativa;
}

/// Corpo validado de `POST /api/setores` e `PUT /api/setores/{id}`.
class DadosSetor {
  const DadosSetor({
    required this.nome,
    this.descricao,
    this.localizacao,
    required this.status,
  });

  final String nome;
  final String? descricao;
  final String? localizacao;
  final NivelPerigo status;
}

/// Item validado dentro de `POST /api/areas-risco/{id}/inspecoes`.
class DadosItemInspecao {
  const DadosItemInspecao({
    required this.descricao,
    required this.conformidade,
    this.observacoes,
  });

  final String descricao;
  final bool conformidade;
  final String? observacoes;
}

/// Corpo validado de `POST /api/areas-risco/{id}/inspecoes` (`RegistrarInspecaoRequest`).
class DadosRegistroInspecao {
  const DadosRegistroInspecao({
    required this.dataInspecao,
    required this.itens,
  });

  /// Data no formato ISO `aaaa-mm-dd`.
  final String dataInspecao;
  final List<DadosItemInspecao> itens;
}

/// Porta de escrita do módulo. Todas as operações são exclusivas do Gestor de Segurança no backend.
abstract interface class AreaRiscoRepository {
  Future<AreaRisco> cadastrarArea(DadosCadastroAreaRisco dados);

  Future<AreaRisco> atualizarArea(int id, DadosAtualizacaoAreaRisco dados);

  Future<Setor> cadastrarSetor(DadosSetor dados);

  Future<Setor> atualizarSetor(int id, DadosSetor dados);

  Future<Inspecao> registrarInspecao(int areaId, DadosRegistroInspecao dados);
}
