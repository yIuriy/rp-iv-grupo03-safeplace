// Modelos de `/api/capacitacoes` (RF10, UC02, US10), portados de
// `frontend/src/features/capacitacoes/api.ts`. A leitura é defensiva: campo ausente, nulo ou de
// outro tipo vira o valor de reserva da tela, sem derrubá-la. Registro sem identificador continua
// na lista, só não abre o detalhe.

import '../../../core/api/leitura.dart';
import '../../tarefas/data/tarefa.dart' show TipoCapacitacao;

export '../../tarefas/data/tarefa.dart' show TipoCapacitacao;

/// Situação de `Certificacao.status` calculada pelo backend (UC02, cenário alternativo IV).
enum SituacaoCertificacao {
  emDia('EM_DIA', 'Em dia'),
  proximaDoVencimento('PROXIMA_DO_VENCIMENTO', 'Próxima do vencimento'),
  vencida('VENCIDA', 'Vencida');

  const SituacaoCertificacao(this.codigo, this.rotulo);

  final String codigo;
  final String rotulo;

  /// Valor fora do contrato vira `null`: a tela mostra a ausência em vez de inventar uma situação.
  static SituacaoCertificacao? ler(Object? valor) {
    for (final situacao in values) {
      if (situacao.codigo == valor) return situacao;
    }
    return null;
  }
}

/// Situação de `Treinamento.status`. Os dois últimos só existem para treinamento com validade.
enum SituacaoTreinamento {
  pendente('PENDENTE', 'Pendente'),
  realizado('REALIZADO', 'Realizado'),
  proximoDoVencimento('PROXIMO_DO_VENCIMENTO', 'Próximo do vencimento'),
  vencido('VENCIDO', 'Vencido');

  const SituacaoTreinamento(this.codigo, this.rotulo);

  final String codigo;
  final String rotulo;

  /// Como o web: valor fora do contrato conta como realizado.
  static SituacaoTreinamento ler(Object? valor) {
    for (final situacao in values) {
      if (situacao.codigo == valor) return situacao;
    }
    return realizado;
  }
}

/// Onde a exigência de capacitação vale (`TipoAlvo` do backend).
enum AlvoExigencia {
  tarefa('TAREFA', 'Tarefa'),
  epi('EPI', 'EPI');

  const AlvoExigencia(this.codigo, this.rotulo);

  final String codigo;
  final String rotulo;

  static AlvoExigencia? ler(Object? valor) {
    for (final alvo in values) {
      if (alvo.codigo == valor) return alvo;
    }
    return null;
  }
}

int? _inteiro(Object? valor) => numeroOuNulo(valor)?.toInt();

bool _verdadeiro(Object? valor) => valor == true;

List<String> _textos(Object? dado) => [
  for (final item in listaOuVazia(dado, textoOuNulo)) ?item,
];

String _nomeDoColaborador(Bruto b) =>
    textoOuNulo(b['colaboradorNome']) ??
    switch (_inteiro(b['colaboradorId'])) {
      final id? => 'Colaborador nº $id',
      null => 'Colaborador sem nome',
    };

/// Linha da listagem (`ColaboradorCapacitacaoResumoOutputDTO`).
class ResumoColaborador {
  const ResumoColaborador({
    this.colaboradorId,
    required this.colaboradorNome,
    this.situacaoCertificacoes,
    this.totalCertificacoes = 0,
    this.totalTreinamentos = 0,
    this.pendenteIntegracaoAdmissional = false,
  });

  final int? colaboradorId;
  final String colaboradorNome;

  /// A mais crítica entre as certificações; nula quando não há certificação cadastrada.
  final SituacaoCertificacao? situacaoCertificacoes;
  final int totalCertificacoes;
  final int totalTreinamentos;
  final bool pendenteIntegracaoAdmissional;

  factory ResumoColaborador.ler(Object? dado) {
    final b = objeto(dado, 'Colaborador inválido');
    return ResumoColaborador(
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
      situacaoCertificacoes: SituacaoCertificacao.ler(
        b['situacaoCertificacoes'],
      ),
      totalCertificacoes: _inteiro(b['totalCertificacoes']) ?? 0,
      totalTreinamentos: _inteiro(b['totalTreinamentos']) ?? 0,
      pendenteIntegracaoAdmissional: _verdadeiro(
        b['pendenteIntegracaoAdmissional'],
      ),
    );
  }
}

List<ResumoColaborador> lerResumosColaboradores(Object? dado) =>
    lista(dado, ResumoColaborador.ler, 'Esperava uma lista de colaboradores');

/// Atributos de `Certificacao` no diagrama de classes.
class Certificacao {
  const Certificacao({
    this.id,
    required this.nome,
    this.status,
    this.dataEmissao,
    this.dataVencimento,
  });

  final int? id;
  final String nome;
  final SituacaoCertificacao? status;
  final DateTime? dataEmissao;
  final DateTime? dataVencimento;

  factory Certificacao.ler(Object? dado) {
    final b = objeto(dado, 'Certificação inválida');
    return Certificacao(
      id: _inteiro(b['id']),
      nome: texto(b['nome'], 'Certificação sem nome'),
      status: SituacaoCertificacao.ler(b['status']),
      dataEmissao: dataOuNula(b['dataEmissao']),
      dataVencimento: dataOuNula(b['dataVencimento']),
    );
  }
}

/// Atributos de `Treinamento` no diagrama de classes, mais a validade opcional em meses (#192).
class Treinamento {
  const Treinamento({
    this.id,
    required this.nome,
    this.conteudo,
    this.instrutor,
    this.dataRealizacao,
    this.cargaHoraria,
    this.validadeMeses,
    this.dataVencimento,
    this.status = SituacaoTreinamento.realizado,
  });

  final int? id;
  final String nome;
  final String? conteudo;
  final String? instrutor;
  final DateTime? dataRealizacao;
  final int? cargaHoraria;

  /// Sem validade, o treinamento não vence.
  final int? validadeMeses;
  final DateTime? dataVencimento;
  final SituacaoTreinamento status;

  factory Treinamento.ler(Object? dado) {
    final b = objeto(dado, 'Treinamento inválido');
    return Treinamento(
      id: _inteiro(b['id']),
      nome: texto(b['nome'], 'Treinamento sem nome'),
      conteudo: textoOuNulo(b['conteudo']),
      instrutor: textoOuNulo(b['instrutor']),
      dataRealizacao: dataOuNula(b['dataRealizacao']),
      cargaHoraria: _inteiro(b['cargaHoraria']),
      validadeMeses: _inteiro(b['validadeMeses']),
      dataVencimento: dataOuNula(b['dataVencimento']),
      status: SituacaoTreinamento.ler(b['status']),
    );
  }
}

/// Detalhe de um colaborador (`CapacitacoesColaboradorOutputDTO`, UC02 passos 4 a 7).
class CapacitacoesColaborador {
  const CapacitacoesColaborador({
    this.colaboradorId,
    required this.colaboradorNome,
    this.situacaoCertificacoes,
    this.certificacoes = const [],
    this.treinamentos = const [],
    this.certificacoesVencidas = const [],
    this.certificacoesProximasDoVencimento = const [],
    this.pendenteIntegracaoAdmissional = false,
    this.pendencias = const [],
  });

  final int? colaboradorId;
  final String colaboradorNome;
  final SituacaoCertificacao? situacaoCertificacoes;
  final List<Certificacao> certificacoes;
  final List<Treinamento> treinamentos;
  final List<Certificacao> certificacoesVencidas;
  final List<Certificacao> certificacoesProximasDoVencimento;
  final bool pendenteIntegracaoAdmissional;

  /// Mensagens de alerta e pendência prontas para exibição.
  final List<String> pendencias;

  factory CapacitacoesColaborador.ler(Object? dado) {
    final b = objeto(dado, 'Capacitações do colaborador inválidas');
    return CapacitacoesColaborador(
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
      situacaoCertificacoes: SituacaoCertificacao.ler(
        b['situacaoCertificacoes'],
      ),
      certificacoes: listaOuVazia(b['certificacoes'], Certificacao.ler),
      treinamentos: listaOuVazia(b['treinamentos'], Treinamento.ler),
      certificacoesVencidas: listaOuVazia(
        b['certificacoesVencidas'],
        Certificacao.ler,
      ),
      certificacoesProximasDoVencimento: listaOuVazia(
        b['certificacoesProximasDoVencimento'],
        Certificacao.ler,
      ),
      pendenteIntegracaoAdmissional: _verdadeiro(
        b['pendenteIntegracaoAdmissional'],
      ),
      pendencias: _textos(b['pendencias']),
    );
  }
}

/// Certificação vencida ou próxima do vencimento (`AlertaCertificacaoOutputDTO`).
class AlertaCertificacao {
  const AlertaCertificacao({
    this.certificacaoId,
    required this.nome,
    this.status,
    this.dataEmissao,
    this.dataVencimento,
    this.colaboradorId,
    required this.colaboradorNome,
  });

  final int? certificacaoId;
  final String nome;
  final SituacaoCertificacao? status;
  final DateTime? dataEmissao;
  final DateTime? dataVencimento;
  final int? colaboradorId;
  final String colaboradorNome;

  factory AlertaCertificacao.ler(Object? dado) {
    final b = objeto(dado, 'Alerta de certificação inválido');
    return AlertaCertificacao(
      certificacaoId: _inteiro(b['certificacaoId']),
      nome: texto(b['nome'], 'Certificação sem nome'),
      status: SituacaoCertificacao.ler(b['status']),
      dataEmissao: dataOuNula(b['dataEmissao']),
      dataVencimento: dataOuNula(b['dataVencimento']),
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
    );
  }
}

/// Treinamento com validade vencido ou próximo do vencimento (`AlertaTreinamentoOutputDTO`).
class AlertaTreinamento {
  const AlertaTreinamento({
    this.treinamentoId,
    required this.nome,
    this.status = SituacaoTreinamento.realizado,
    this.dataRealizacao,
    this.dataVencimento,
    this.colaboradorId,
    required this.colaboradorNome,
  });

  final int? treinamentoId;
  final String nome;
  final SituacaoTreinamento status;
  final DateTime? dataRealizacao;
  final DateTime? dataVencimento;
  final int? colaboradorId;
  final String colaboradorNome;

  factory AlertaTreinamento.ler(Object? dado) {
    final b = objeto(dado, 'Alerta de treinamento inválido');
    return AlertaTreinamento(
      treinamentoId: _inteiro(b['treinamentoId']),
      nome: texto(b['nome'], 'Treinamento sem nome'),
      status: SituacaoTreinamento.ler(b['status']),
      dataRealizacao: dataOuNula(b['dataRealizacao']),
      dataVencimento: dataOuNula(b['dataVencimento']),
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
    );
  }
}

/// Colaborador sem histórico de certificações (UC02, cenário alternativo III).
class PendenciaColaborador {
  const PendenciaColaborador({
    this.colaboradorId,
    required this.colaboradorNome,
    this.mensagens = const [],
  });

  final int? colaboradorId;
  final String colaboradorNome;
  final List<String> mensagens;

  factory PendenciaColaborador.ler(Object? dado) {
    final b = objeto(dado, 'Pendência inválida');
    return PendenciaColaborador(
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
      mensagens: _textos(b['mensagens']),
    );
  }
}

/// Alertas calculados pelo backend na data da consulta (`AlertasCapacitacaoOutputDTO`).
class AlertasCapacitacao {
  const AlertasCapacitacao({
    this.dataReferencia,
    this.diasAntecedenciaAlerta = diasAntecedenciaPadrao,
    this.proximasDoVencimento = const [],
    this.vencidas = const [],
    this.pendencias = const [],
    this.treinamentosProximosDoVencimento = const [],
    this.treinamentosVencidos = const [],
  });

  /// Antecedência da regra 1 do UC02, usada quando a resposta não traz o campo.
  static const diasAntecedenciaPadrao = 30;

  final DateTime? dataReferencia;
  final int diasAntecedenciaAlerta;
  final List<AlertaCertificacao> proximasDoVencimento;
  final List<AlertaCertificacao> vencidas;
  final List<PendenciaColaborador> pendencias;
  final List<AlertaTreinamento> treinamentosProximosDoVencimento;
  final List<AlertaTreinamento> treinamentosVencidos;

  int get total =>
      proximasDoVencimento.length +
      vencidas.length +
      pendencias.length +
      treinamentosProximosDoVencimento.length +
      treinamentosVencidos.length;

  /// Há algo vencido, e não só perto de vencer.
  bool get temVencidos =>
      vencidas.isNotEmpty || treinamentosVencidos.isNotEmpty;

  factory AlertasCapacitacao.ler(Object? dado) {
    final b = objeto(dado, 'Alertas de capacitação inválidos');
    return AlertasCapacitacao(
      dataReferencia: dataOuNula(b['dataReferencia']),
      diasAntecedenciaAlerta:
          _inteiro(b['diasAntecedenciaAlerta']) ?? diasAntecedenciaPadrao,
      proximasDoVencimento: listaOuVazia(
        b['proximasDoVencimento'],
        AlertaCertificacao.ler,
      ),
      vencidas: listaOuVazia(b['vencidas'], AlertaCertificacao.ler),
      pendencias: listaOuVazia(b['pendencias'], PendenciaColaborador.ler),
      treinamentosProximosDoVencimento: listaOuVazia(
        b['treinamentosProximosDoVencimento'],
        AlertaTreinamento.ler,
      ),
      treinamentosVencidos: listaOuVazia(
        b['treinamentosVencidos'],
        AlertaTreinamento.ler,
      ),
    );
  }
}

/// Diagnóstico de aptidão para uma tarefa (`ConsultaAptidaoOutputDTO`). É informativo: a alocação
/// é validada de novo pelo servidor no momento da confirmação (#117).
class Aptidao {
  const Aptidao({
    required this.apto,
    this.tarefaId,
    required this.tarefaDescricao,
    this.colaboradorId,
    required this.colaboradorNome,
    this.impedimentos = const [],
  });

  final bool apto;
  final int? tarefaId;
  final String tarefaDescricao;
  final int? colaboradorId;
  final String colaboradorNome;
  final List<String> impedimentos;

  factory Aptidao.ler(Object? dado) {
    final b = objeto(dado, 'Consulta de aptidão inválida');
    final tarefaId = _inteiro(b['tarefaId']);
    return Aptidao(
      // Sem o campo, a tela não afirma aptidão.
      apto: _verdadeiro(b['apto']),
      tarefaId: tarefaId,
      tarefaDescricao:
          textoOuNulo(b['tarefaDescricao']) ??
          (tarefaId == null ? 'Tarefa sem descrição' : 'Tarefa nº $tarefaId'),
      colaboradorId: _inteiro(b['colaboradorId']),
      colaboradorNome: _nomeDoColaborador(b),
      impedimentos: _textos(b['impedimentos']),
    );
  }
}

/// Exigência registrada (`ExigenciaCapacitacaoOutputDTO`).
class ExigenciaDefinida {
  const ExigenciaDefinida({
    this.id,
    required this.nomeCapacitacao,
    required this.tipo,
    this.alvo,
    this.alvoId,
  });

  final int? id;
  final String nomeCapacitacao;
  final TipoCapacitacao tipo;
  final AlvoExigencia? alvo;
  final int? alvoId;

  factory ExigenciaDefinida.ler(Object? dado) {
    final b = objeto(dado, 'Exigência de capacitação inválida');
    return ExigenciaDefinida(
      id: _inteiro(b['id']),
      nomeCapacitacao: texto(b['nomeCapacitacao'], 'Capacitação sem nome'),
      tipo: TipoCapacitacao.ler(b['tipoCapacitacao']),
      alvo: AlvoExigencia.ler(b['alvo']),
      alvoId: _inteiro(b['alvoId']),
    );
  }
}
