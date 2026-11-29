// Validação local dos cadastros de capacitação (RF10, UC02, #192), portada de
// `frontend/src/features/capacitacoes/validacaoCapacitacao.ts` e alinhada aos validadores do
// backend (`CertificacaoValidador`, `TreinamentoValidador`, `ExigenciaCapacitacaoValidador`), que
// validam tudo de novo. Datas chegam como `dd/mm/aaaa` e saem como `aaaa-mm-dd`.
//
// Cada campo tem a sua função, usada direto como `validador` no `Form`; as funções `validarX`
// juntam todas e montam os dados do envio.

import '../../../shared/formularios/data.dart';
import '../data/capacitacao.dart';
import 'capacitacao_repository.dart';

/// Resultado da validação de um formulário: os dados prontos para enviar ou os erros por campo.
typedef Validacao<D, C> = ({D? dados, Map<C, String> erros});

const mensagemDataInvalida = 'Informe uma data válida, no formato dd/mm/aaaa.';

/// Data obrigatória e existente no calendário. Devolve a data lida ou a mensagem de erro.
({DateTime? data, String? erro}) _lerDataObrigatoria(
  String? valor,
  String mensagemVazio,
) {
  final digitado = (valor ?? '').trim();
  if (digitado.isEmpty) return (data: null, erro: mensagemVazio);
  final data = lerData(digitado);
  return data == null
      ? (data: null, erro: mensagemDataInvalida)
      : (data: data, erro: null);
}

String? _obrigatorio(String? valor, String mensagem) =>
    (valor ?? '').trim().isEmpty ? mensagem : null;

String? _semEspacos(String valor) => valor.trim().isEmpty ? null : valor.trim();

// ------------------------------------------------------------------ Certificação

enum CampoCertificacao { colaborador, nome, dataEmissao, dataVencimento }

class RascunhoCertificacao {
  const RascunhoCertificacao({
    this.colaboradorId,
    this.nome = '',
    this.dataEmissao = '',
    this.dataVencimento = '',
  });

  final int? colaboradorId;
  final String nome;
  final String dataEmissao;
  final String dataVencimento;
}

String? validarColaboradorTitular(int? colaboradorId) =>
    colaboradorId == null ? 'Selecione o colaborador titular.' : null;

String? validarNomeCertificacao(String? valor) =>
    _obrigatorio(valor, 'Informe o nome da certificação.');

/// Obrigatória e não posterior a hoje (`Data de emissão não pode ser no futuro.` no backend).
String? validarDataEmissao(String? valor, {DateTime? referencia}) {
  final lida = _lerDataObrigatoria(valor, 'Informe a data de emissão.');
  if (lida.erro != null) return lida.erro;
  return lida.data!.isAfter(hoje(referencia))
      ? 'A data de emissão não pode ser posterior a hoje.'
      : null;
}

/// Obrigatória, posterior à emissão e posterior a hoje. A ordem põe primeiro a incoerência com a
/// emissão, que é o erro de digitação mais provável.
String? validarDataVencimento(
  String? valor, {
  String? dataEmissao,
  DateTime? referencia,
}) {
  final lida = _lerDataObrigatoria(valor, 'Informe a data de vencimento.');
  if (lida.erro != null) return lida.erro;
  final vencimento = lida.data!;
  final emissao = lerData((dataEmissao ?? '').trim());
  if (emissao != null && !vencimento.isAfter(emissao)) {
    return 'A data de vencimento deve ser posterior à de emissão.';
  }
  return vencimento.isAfter(hoje(referencia))
      ? null
      : 'A data de vencimento deve ser posterior a hoje.';
}

Validacao<DadosCertificacao, CampoCertificacao> validarCertificacao(
  RascunhoCertificacao r, {
  DateTime? referencia,
}) {
  final erros = {
    CampoCertificacao.colaborador: ?validarColaboradorTitular(r.colaboradorId),
    CampoCertificacao.nome: ?validarNomeCertificacao(r.nome),
    CampoCertificacao.dataEmissao: ?validarDataEmissao(
      r.dataEmissao,
      referencia: referencia,
    ),
    CampoCertificacao.dataVencimento: ?validarDataVencimento(
      r.dataVencimento,
      dataEmissao: r.dataEmissao,
      referencia: referencia,
    ),
  };
  if (erros.isNotEmpty) return (dados: null, erros: erros);
  return (
    erros: erros,
    dados: DadosCertificacao(
      colaboradorId: r.colaboradorId!,
      nome: r.nome.trim(),
      dataEmissao: dataIso(lerData(r.dataEmissao.trim())!),
      dataVencimento: dataIso(lerData(r.dataVencimento.trim())!),
    ),
  );
}

// ------------------------------------------------------------------ Treinamento

enum CampoTreinamento {
  nome,
  dataRealizacao,
  cargaHoraria,
  validadeMeses,
  colaboradores,
}

class RascunhoTreinamento {
  const RascunhoTreinamento({
    this.nome = '',
    this.conteudo = '',
    this.instrutor = '',
    this.dataRealizacao = '',
    this.cargaHoraria = '',
    this.validadeMeses = '',
    this.colaboradoresIds = const [],
  });

  final String nome;
  final String conteudo;
  final String instrutor;
  final String dataRealizacao;
  final String cargaHoraria;
  final String validadeMeses;
  final List<int> colaboradoresIds;
}

String? validarNomeTreinamento(String? valor) =>
    _obrigatorio(valor, 'Informe o nome do treinamento.');

/// Obrigatória e não posterior a hoje.
String? validarDataRealizacao(String? valor, {DateTime? referencia}) {
  final lida = _lerDataObrigatoria(valor, 'Informe a data de realização.');
  if (lida.erro != null) return lida.erro;
  return lida.data!.isAfter(hoje(referencia))
      ? 'A data de realização não pode ser posterior a hoje.'
      : null;
}

/// Inteiro maior que zero; vazio vale como não informado.
int? _inteiroPositivoOpcional(String? valor) =>
    int.tryParse((valor ?? '').trim());

bool _vazio(String? valor) => (valor ?? '').trim().isEmpty;

String? validarCargaHoraria(String? valor) {
  if (_vazio(valor)) return null;
  final numero = _inteiroPositivoOpcional(valor);
  return numero == null || numero <= 0
      ? 'A carga horária deve ser um número inteiro positivo.'
      : null;
}

String? validarValidadeMeses(String? valor) {
  if (_vazio(valor)) return null;
  final numero = _inteiroPositivoOpcional(valor);
  return numero == null || numero < 1
      ? 'A validade deve ser de ao menos 1 mês.'
      : null;
}

String? validarColaboradoresTreinamento(Iterable<int>? ids) =>
    ids == null || ids.isEmpty ? 'Selecione ao menos um colaborador.' : null;

Validacao<DadosTreinamento, CampoTreinamento> validarTreinamento(
  RascunhoTreinamento r, {
  DateTime? referencia,
}) {
  final erros = {
    CampoTreinamento.nome: ?validarNomeTreinamento(r.nome),
    CampoTreinamento.dataRealizacao: ?validarDataRealizacao(
      r.dataRealizacao,
      referencia: referencia,
    ),
    CampoTreinamento.cargaHoraria: ?validarCargaHoraria(r.cargaHoraria),
    CampoTreinamento.validadeMeses: ?validarValidadeMeses(r.validadeMeses),
    CampoTreinamento.colaboradores: ?validarColaboradoresTreinamento(
      r.colaboradoresIds,
    ),
  };
  if (erros.isNotEmpty) return (dados: null, erros: erros);
  return (
    erros: erros,
    dados: DadosTreinamento(
      nome: r.nome.trim(),
      conteudo: _semEspacos(r.conteudo),
      instrutor: _semEspacos(r.instrutor),
      dataRealizacao: dataIso(lerData(r.dataRealizacao.trim())!),
      cargaHoraria: _vazio(r.cargaHoraria)
          ? null
          : _inteiroPositivoOpcional(r.cargaHoraria),
      validadeMeses: _vazio(r.validadeMeses)
          ? null
          : _inteiroPositivoOpcional(r.validadeMeses),
      // Sem repetição e na ordem, para o corpo enviado ser previsível.
      colaboradoresIds: ({...r.colaboradoresIds}.toList()..sort()),
    ),
  );
}

// ------------------------------------------------------------------ Exigência

enum CampoExigencia { nomeCapacitacao, tipo, alvo, alvoId }

class RascunhoExigencia {
  const RascunhoExigencia({
    this.nomeCapacitacao = '',
    this.tipo,
    this.alvo,
    this.alvoId,
  });

  final String nomeCapacitacao;
  final TipoCapacitacao? tipo;
  final AlvoExigencia? alvo;
  final int? alvoId;
}

String? validarNomeExigencia(String? valor) =>
    _obrigatorio(valor, 'Informe a certificação ou o treinamento exigido.');

String? validarTipoCapacitacao(TipoCapacitacao? tipo) => tipo == null
    ? 'Indique se a exigência é de certificação ou de treinamento.'
    : null;

String? validarAlvoExigencia(AlvoExigencia? alvo) => alvo == null
    ? 'Indique se a exigência vale para uma tarefa ou para um EPI.'
    : null;

/// O item escolhido precisa ser do tipo do alvo: tarefa para TAREFA, EPI para EPI.
String? validarAlvoId(AlvoExigencia? alvo, int? alvoId) {
  if (alvo == null || alvoId != null) return null;
  return switch (alvo) {
    AlvoExigencia.tarefa => 'Selecione a tarefa.',
    AlvoExigencia.epi => 'Selecione o EPI.',
  };
}

Validacao<DadosExigencia, CampoExigencia> validarExigencia(
  RascunhoExigencia r,
) {
  final erros = {
    CampoExigencia.nomeCapacitacao: ?validarNomeExigencia(r.nomeCapacitacao),
    CampoExigencia.tipo: ?validarTipoCapacitacao(r.tipo),
    CampoExigencia.alvo: ?validarAlvoExigencia(r.alvo),
    CampoExigencia.alvoId: ?validarAlvoId(r.alvo, r.alvoId),
  };
  if (erros.isNotEmpty) return (dados: null, erros: erros);
  return (
    erros: erros,
    dados: DadosExigencia(
      nomeCapacitacao: r.nomeCapacitacao.trim(),
      tipo: r.tipo!,
      alvo: r.alvo!,
      alvoId: r.alvoId!,
    ),
  );
}
