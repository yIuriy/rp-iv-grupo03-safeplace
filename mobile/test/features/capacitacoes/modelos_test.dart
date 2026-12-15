// Leitura defensiva dos modelos de capacitações: respostas completas, campos ausentes, nulos ou de
// outro tipo não derrubam a tela.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';

import 'apoio_capacitacoes.dart';

void main() {
  group('resumo do colaborador', () {
    test('lê a resposta completa', () {
      final joao = ResumoColaborador.ler(resumoJoaoJson);
      expect(joao.colaboradorId, 10);
      expect(joao.colaboradorNome, 'João da Silva');
      expect(joao.situacaoCertificacoes, SituacaoCertificacao.vencida);
      expect(joao.totalCertificacoes, 2);
      expect(joao.totalTreinamentos, 1);

      final ana = ResumoColaborador.ler(resumoAnaJson);
      expect(ana.situacaoCertificacoes, isNull);
      expect(ana.pendenteIntegracaoAdmissional, isTrue);
    });

    test('campos ausentes ou fora do contrato usam a reserva', () {
      final vazio = ResumoColaborador.ler(<String, Object?>{});
      expect(vazio.colaboradorId, isNull);
      expect(vazio.colaboradorNome, 'Colaborador sem nome');
      expect(vazio.totalCertificacoes, 0);
      expect(vazio.pendenteIntegracaoAdmissional, isFalse);

      final estranho = ResumoColaborador.ler({
        'colaboradorId': 4,
        'colaboradorNome': '  ',
        'situacaoCertificacoes': 'DESCONHECIDA',
        'totalCertificacoes': '3',
        'pendenteIntegracaoAdmissional': 'sim',
      });
      expect(estranho.colaboradorNome, 'Colaborador nº 4');
      expect(estranho.situacaoCertificacoes, isNull);
      expect(estranho.totalCertificacoes, 0);
      expect(estranho.pendenteIntegracaoAdmissional, isFalse);
    });

    test('lista que não é lista é recusada', () {
      expect(
        () => lerResumosColaboradores({'colaboradores': []}),
        throwsFormatException,
      );
    });
  });

  group('detalhe do colaborador', () {
    test('lê certificações, treinamentos e pendências', () {
      final detalhe = CapacitacoesColaborador.ler(detalheJoaoJson);
      expect(detalhe.certificacoes, hasLength(2));
      expect(
        detalhe.certificacoesVencidas.single.nome,
        'NR-35 Trabalho em Altura',
      );
      expect(detalhe.certificacoes.first.dataVencimento, DateTime(2026, 10, 1));

      final treinamento = detalhe.treinamentos.single;
      expect(treinamento.instrutor, 'Carlos Mendes');
      expect(treinamento.cargaHoraria, 16);
      expect(treinamento.validadeMeses, 12);
      expect(treinamento.status, SituacaoTreinamento.realizado);
      expect(detalhe.pendencias, hasLength(1));
    });

    test('listas ausentes viram vazias e itens estranhos são descartados', () {
      final detalhe = CapacitacoesColaborador.ler({
        'colaboradorId': 3,
        'certificacoes': null,
        'pendencias': ['Pendência', 7, null, ''],
      });
      expect(detalhe.colaboradorNome, 'Colaborador nº 3');
      expect(detalhe.certificacoes, isEmpty);
      expect(detalhe.treinamentos, isEmpty);
      expect(detalhe.pendencias, ['Pendência']);
    });

    test(
      'treinamento sem validade não vence e status estranho vale realizado',
      () {
        final treinamento = Treinamento.ler({
          'id': 1,
          'nome': 'Integração',
          'dataRealizacao': '2026-01-05',
          'status': 'OUTRO',
        });
        expect(treinamento.validadeMeses, isNull);
        expect(treinamento.dataVencimento, isNull);
        expect(treinamento.status, SituacaoTreinamento.realizado);
        expect(treinamento.conteudo, isNull);
      },
    );

    test('certificação sem campos não derruba a leitura', () {
      final certificacao = Certificacao.ler(<String, Object?>{});
      expect(certificacao.nome, 'Certificação sem nome');
      expect(certificacao.status, isNull);
      expect(certificacao.dataEmissao, isNull);
    });
  });

  group('alertas', () {
    test('lê as cinco listas e a contagem', () {
      final alertas = AlertasCapacitacao.ler(alertasJson);
      expect(alertas.dataReferencia, DateTime(2026, 11, 29));
      expect(alertas.vencidas.single.colaboradorNome, 'João da Silva');
      expect(
        alertas.proximasDoVencimento.single.status,
        SituacaoCertificacao.proximaDoVencimento,
      );
      expect(
        alertas.treinamentosVencidos.single.status,
        SituacaoTreinamento.vencido,
      );
      expect(alertas.pendencias.single.mensagens, hasLength(1));
      expect(alertas.total, 4);
      expect(alertas.temVencidos, isTrue);
    });

    test('resposta vazia usa a antecedência padrão', () {
      final alertas = AlertasCapacitacao.ler(<String, Object?>{});
      expect(alertas.diasAntecedenciaAlerta, 30);
      expect(alertas.total, 0);
      expect(alertas.temVencidos, isFalse);
    });
  });

  group('aptidão e exigência', () {
    test('sem o campo apto, não afirma aptidão', () {
      final aptidao = Aptidao.ler({
        'tarefaId': 5,
        'impedimentos': ['Motivo', 3],
      });
      expect(aptidao.apto, isFalse);
      expect(aptidao.tarefaDescricao, 'Tarefa nº 5');
      expect(aptidao.impedimentos, ['Motivo']);
    });

    test('exigência lê tipo e alvo', () {
      final exigencia = ExigenciaDefinida.ler({
        'id': 9,
        'nomeCapacitacao': 'NR-35',
        'tipoCapacitacao': 'CERTIFICACAO',
        'alvo': 'EPI',
        'alvoId': 5,
      });
      expect(exigencia.tipo, TipoCapacitacao.certificacao);
      expect(exigencia.alvo, AlvoExigencia.epi);
      expect(AlvoExigencia.ler('OUTRO'), isNull);
    });
  });
}
