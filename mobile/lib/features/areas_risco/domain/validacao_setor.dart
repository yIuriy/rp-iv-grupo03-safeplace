// Validação local do cadastro e edição de setor físico (RF05, UC03), portada de
// `frontend/src/features/areas-risco/validacaoSetor.ts`.

import '../data/area_risco.dart';
import 'area_risco_repository.dart';

/// Limites das colunas `setores.nome` (VARCHAR 160) e `setores.localizacao` (VARCHAR 255).
const tamanhoMaximoNomeSetor = 160;
const tamanhoMaximoLocalizacaoSetor = 255;

String _mensagemLimite(int maximo) => 'Use no máximo $maximo caracteres.';

String? validarNomeSetor(String? valor) {
  final texto = (valor ?? '').trim();
  if (texto.isEmpty) return 'Informe o nome do setor.';
  if (texto.length > tamanhoMaximoNomeSetor) {
    return _mensagemLimite(tamanhoMaximoNomeSetor);
  }
  return null;
}

String? validarStatusSetor(NivelPerigo? valor) =>
    valor == null ? 'Selecione o grau de perigo do setor.' : null;

String? validarLocalizacaoSetor(String? valor) {
  final texto = (valor ?? '').trim();
  if (texto.length > tamanhoMaximoLocalizacaoSetor) {
    return _mensagemLimite(tamanhoMaximoLocalizacaoSetor);
  }
  return null;
}

/// Valida os campos do setor e devolve o corpo pronto para a API, ou `null` quando inválido.
/// Campos opcionais vazios são convertidos para `null`.
DadosSetor? montarDadosSetor({
  required String nome,
  required NivelPerigo? status,
  String localizacao = '',
  String descricao = '',
}) {
  if (validarNomeSetor(nome) != null ||
      validarStatusSetor(status) != null ||
      validarLocalizacaoSetor(localizacao) != null) {
    return null;
  }
  final localizacaoLimpa = localizacao.trim();
  final descricaoLimpa = descricao.trim();
  return DadosSetor(
    nome: nome.trim(),
    status: status!,
    localizacao: localizacaoLimpa.isEmpty ? null : localizacaoLimpa,
    descricao: descricaoLimpa.isEmpty ? null : descricaoLimpa,
  );
}
