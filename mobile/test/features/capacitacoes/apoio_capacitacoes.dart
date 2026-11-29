// Apoio dos testes de capacitações: registros de exemplo como o backend devolve e um servidor falso
// que responde o módulo e os catálogos usados nos formulários (colaboradores, tarefas e EPIs).

import 'package:safeplace/shared/formularios/data.dart';

import '../tarefas/apoio_tarefas.dart';
import '../usuarios/apoio_usuarios.dart' show responderPadrao;

export '../tarefas/apoio_tarefas.dart';

/// Data `dd/mm/aaaa` a [dias] de hoje, para os formulários que comparam com o relógio do aparelho.
String diaRelativo(int dias) => formatarData(hoje().add(Duration(days: dias)));

/// Data `aaaa-mm-dd` a [dias] de hoje, como a API recebe.
String isoRelativo(int dias) => dataIso(hoje().add(Duration(days: dias)));

const resumoJoaoJson = <String, Object?>{
  'colaboradorId': 10,
  'colaboradorNome': 'João da Silva',
  'situacaoCertificacoes': 'VENCIDA',
  'semCertificacoes': false,
  'totalCertificacoes': 2,
  'totalTreinamentos': 1,
  'pendenteIntegracaoAdmissional': false,
};

const resumoAnaJson = <String, Object?>{
  'colaboradorId': 11,
  'colaboradorNome': 'Ana Souza',
  'situacaoCertificacoes': null,
  'semCertificacoes': true,
  'totalCertificacoes': 0,
  'totalTreinamentos': 0,
  'pendenteIntegracaoAdmissional': true,
};

const nr35VencidaJson = <String, Object?>{
  'id': 1,
  'nome': 'NR-35 Trabalho em Altura',
  'status': 'VENCIDA',
  'dataVencimento': '2026-10-01',
  'dataEmissao': '2024-10-01',
};

const nr10EmDiaJson = <String, Object?>{
  'id': 2,
  'nome': 'NR-10 Segurança em Eletricidade',
  'status': 'EM_DIA',
  'dataVencimento': '2027-06-30',
  'dataEmissao': '2025-06-30',
};

const soldaSeguraJson = <String, Object?>{
  'id': 7,
  'nome': 'Solda segura',
  'conteudo': 'Procedimentos de solda em altura',
  'instrutor': 'Carlos Mendes',
  'dataRealizacao': '2026-03-10',
  'cargaHoraria': 16,
  'validadeMeses': 12,
  'dataVencimento': '2027-03-10',
  'status': 'REALIZADO',
};

const detalheJoaoJson = <String, Object?>{
  'colaboradorId': 10,
  'colaboradorNome': 'João da Silva',
  'situacaoCertificacoes': 'VENCIDA',
  'certificacoes': [nr35VencidaJson, nr10EmDiaJson],
  'treinamentos': [soldaSeguraJson],
  'certificacoesVencidas': [nr35VencidaJson],
  'certificacoesProximasDoVencimento': <Object?>[],
  'pendenteIntegracaoAdmissional': false,
  'pendencias': [
    'Certificação NR-35 Trabalho em Altura vencida em 01/10/2026.',
  ],
};

const detalheAnaJson = <String, Object?>{
  'colaboradorId': 11,
  'colaboradorNome': 'Ana Souza',
  'situacaoCertificacoes': null,
  'certificacoes': <Object?>[],
  'treinamentos': <Object?>[],
  'certificacoesVencidas': <Object?>[],
  'certificacoesProximasDoVencimento': <Object?>[],
  'pendenteIntegracaoAdmissional': true,
  'pendencias': ['Pendência da trilha inicial de integração.'],
};

const alertasJson = <String, Object?>{
  'dataReferencia': '2026-11-29',
  'diasAntecedenciaAlerta': 30,
  'proximasDoVencimento': [
    {
      'certificacaoId': 3,
      'nome': 'NR-33 Espaço Confinado',
      'status': 'PROXIMA_DO_VENCIMENTO',
      'dataVencimento': '2026-12-15',
      'dataEmissao': '2024-12-15',
      'colaboradorId': 10,
      'colaboradorNome': 'João da Silva',
    },
  ],
  'vencidas': [
    {
      'certificacaoId': 1,
      'nome': 'NR-35 Trabalho em Altura',
      'status': 'VENCIDA',
      'dataVencimento': '2026-10-01',
      'dataEmissao': '2024-10-01',
      'colaboradorId': 10,
      'colaboradorNome': 'João da Silva',
    },
  ],
  'pendencias': [
    {
      'colaboradorId': 11,
      'colaboradorNome': 'Ana Souza',
      'mensagens': ['Pendência da trilha inicial de integração.'],
    },
  ],
  'treinamentosProximosDoVencimento': <Object?>[],
  'treinamentosVencidos': [
    {
      'treinamentoId': 8,
      'nome': 'Brigada de incêndio',
      'status': 'VENCIDO',
      'dataRealizacao': '2025-01-10',
      'dataVencimento': '2026-01-10',
      'colaboradorId': 10,
      'colaboradorNome': 'João da Silva',
    },
  ],
};

const alertasVaziosJson = <String, Object?>{
  'dataReferencia': '2026-11-29',
  'diasAntecedenciaAlerta': 30,
  'proximasDoVencimento': <Object?>[],
  'vencidas': <Object?>[],
  'pendencias': <Object?>[],
  'treinamentosProximosDoVencimento': <Object?>[],
  'treinamentosVencidos': <Object?>[],
};

const impedimentosSolda = [
  'Certificação NR-35 Trabalho em Altura vencida em 01/10/2026.',
  'Treinamento Solda segura pendente.',
];

/// Respostas de leitura do módulo; escritas caem no [UnimplementedError] até o teste trocar.
Object? responderCapacitacoes(Requisicao r) => switch ((r.metodo, r.caminho)) {
  ('GET', '/capacitacoes/colaboradores') => switch (r.consulta?['situacao']) {
    null => [resumoJoaoJson, resumoAnaJson],
    'VENCIDA' => [resumoJoaoJson],
    _ => <Object?>[],
  },
  ('GET', '/capacitacoes/colaboradores/10') => detalheJoaoJson,
  ('GET', '/capacitacoes/colaboradores/11') => detalheAnaJson,
  ('GET', '/capacitacoes/alertas') => alertasJson,
  ('GET', '/capacitacoes/colaboradores/10/aptidao') =>
    switch (r.consulta?['tarefaId']) {
      1 => {
        'apto': false,
        'tarefaId': 1,
        'tarefaDescricao': 'Solda em altura na estrutura metálica',
        'colaboradorId': 10,
        'colaboradorNome': 'João da Silva',
        'impedimentos': impedimentosSolda,
      },
      _ => {
        'apto': true,
        'tarefaId': 2,
        'tarefaDescricao': 'Limpeza do almoxarifado',
        'colaboradorId': 10,
        'colaboradorNome': 'João da Silva',
        'impedimentos': <Object?>[],
      },
    },
  ('GET', '/usuarios/colaboradores') => responderPadrao(r),
  _ => responderTarefas(r),
};
