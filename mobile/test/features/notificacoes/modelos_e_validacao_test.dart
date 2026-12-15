// Testes unitários dos modelos (leitura defensiva) e das regras de domínio de notificações e projeções (#322).

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/notificacoes/data/notificacao.dart';
import 'package:safeplace/features/notificacoes/data/projecao.dart';
import 'package:safeplace/features/notificacoes/domain/validacao_e_ordenacao.dart';

void main() {
  group('NotificacaoOcorrencia.ler', () {
    test('lê todos os campos do contrato do backend', () {
      final n = NotificacaoOcorrencia.ler({
        'id': 10,
        'ocorrenciaId': 42,
        'tipoOcorrencia': 'ACIDENTE',
        'numeroProtocoloCAT': 'CAT-2026-009',
        'areaNome': 'Caldeira Principal',
        'mensagem': 'Novo acidente registrado na Caldeira Principal.',
        'criadaEm': '2026-11-29T14:30:00',
      });

      expect(n.id, 10);
      expect(n.ocorrenciaId, 42);
      expect(n.ehAcidente, isTrue);
      expect(n.rotuloTipo, 'Acidente');
      expect(n.numeroProtocoloCat, 'CAT-2026-009');
      expect(n.areaNome, 'Caldeira Principal');
      expect(n.areaExibicao, 'Caldeira Principal');
      expect(n.tituloExibicao, 'Ocorrência #42');
      expect(n.mensagem, 'Novo acidente registrado na Caldeira Principal.');
      expect(n.criadaEm, DateTime(2026, 11, 29, 14, 30));
    });

    test(
      'leitura defensiva: campos ausentes ou nulos usam reservas seguras',
      () {
        final n = NotificacaoOcorrencia.ler(<String, Object?>{});

        expect(n.id, isNull);
        expect(n.ocorrenciaId, isNull);
        expect(n.ehAcidente, isFalse);
        expect(n.rotuloTipo, 'Incidente');
        expect(n.numeroProtocoloCat, isNull);
        expect(n.areaExibicao, 'Área não vinculada');
        expect(n.tituloExibicao, 'Nova ocorrência');
        expect(n.mensagem, 'Novo relato aguardando triagem.');
        expect(n.criadaEm, isNull);
      },
    );

    test('recusa dado que não é objeto JSON', () {
      expect(
        () => NotificacaoOcorrencia.ler('invalido'),
        throwsFormatException,
      );
    });
  });

  group('NotificacaoAcao.ler', () {
    test('lê aviso de prazo vencido e aviso de reatribuição', () {
      final prazo = NotificacaoAcao.ler({
        'id': 1,
        'idAcao': 7,
        'idOcorrencia': 15,
        'motivo': 'PRAZO',
        'responsavelTipo': 'COLABORADOR',
        'responsavelId': 3,
        'responsavelNome': 'Carlos Mendes',
        'prazo': '2026-11-20',
        'dataAviso': '2026-11-25',
        'mensagem': 'Ação #7 da ocorrência #15 em atraso.',
        'criadaEm': '2026-11-25T08:00:00',
      });

      expect(prazo.id, 1);
      expect(prazo.idAcao, 7);
      expect(prazo.idOcorrencia, 15);
      expect(prazo.motivo, MotivoAvisoAcao.prazo);
      expect(prazo.rotuloMotivo, 'Alerta de prazo');
      expect(prazo.tituloExibicao, 'Ação #7 · Ocorrência #15');
      expect(prazo.responsavelExibicao, 'Carlos Mendes (colaborador)');
      expect(prazo.prazoVencido, isTrue);

      final reatribuicao = NotificacaoAcao.ler({
        'id': 2,
        'idAcao': 8,
        'motivo': 'REATRIBUICAO',
        'responsavelTipo': 'SETOR',
        'responsavelId': 4,
        'responsavelNome': 'Manutenção Elétrica',
        'prazo': '2026-12-10',
        'dataAviso': '2026-11-25',
      });

      expect(reatribuicao.motivo, MotivoAvisoAcao.reatribuicao);
      expect(reatribuicao.rotuloMotivo, 'Reatribuição');
      expect(reatribuicao.responsavelExibicao, 'Setor Manutenção Elétrica');
      expect(reatribuicao.prazoVencido, isFalse);
    });

    test(
      'leitura defensiva: campos ausentes ou motivo desconhecido não falham',
      () {
        final n = NotificacaoAcao.ler({'motivo': 'NOVO_MOTIVO'});

        expect(n.id, isNull);
        expect(n.idAcao, isNull);
        expect(n.idOcorrencia, isNull);
        expect(n.motivo, isNull);
        expect(n.rotuloMotivo, 'Novo motivo');
        expect(n.tituloExibicao, 'Ação do plano');
        expect(n.responsavelExibicao, 'Não informado');
        expect(n.mensagem, 'Aviso sobre ação do plano.');
        expect(n.prazoVencido, isFalse);
      },
    );
  });

  group('ProjecaoSubstituicao, AlertaReposicao e ResultadoAnaliseProjecao', () {
    test('lê projeção, alerta e resultado da análise com campos completos e parciais', () {
      final projecao = ProjecaoSubstituicao.ler({
        'id': 5,
        'epiId': 12,
        'nomeEpi': 'Capacete Classe B',
        'dataProjecao': '2026-11-01',
        'dataEstimadaDescarte': '2026-12-15',
        'justificativa': 'Taxa de uso de 0.8 em setor de risco alto.',
        'validadeCa': '2027-05-10',
        'quantidadeDisponivel': 8,
        'estoqueMinimo': 3,
      });

      expect(projecao.id, 5);
      expect(projecao.epiId, 12);
      expect(projecao.nomeEpi, 'Capacete Classe B');
      expect(projecao.saldoExibicao, '8 (mínimo 3)');

      final projecaoMinima = ProjecaoSubstituicao.ler(<String, Object?>{});
      expect(projecaoMinima.nomeEpi, 'EPI não identificado');
      expect(projecaoMinima.saldoExibicao, 'Não informado');

      final alerta = AlertaReposicao.ler({
        'epiId': 9,
        'nomeEpi': 'Luva Isolante',
        'tipoAlerta': 'CA_PROXIMO_VENCIMENTO',
        'mensagem': 'CA vence em breve.',
        'dataLimiteEstimada': '2026-12-05',
        'diasRestantes': -2,
        'prioridade': 'ALTA',
      });

      expect(alerta.rotuloTipo, 'CA perto do vencimento');
      expect(alerta.rotuloPrioridade, 'Alta');
      expect(alerta.textoPrazo, 'Vencido há 2 dias');

      final resultado = ResultadoAnaliseProjecao.ler({
        'projecoes': [
          {'epiId': 1, 'nomeEpi': 'Capacete'},
        ],
        'pendenciasFalhas': [
          {'epiId': 2, 'nomeEpi': 'Bota', 'motivoFalha': 'Sem setor vinculado'},
        ],
      });

      expect(resultado.totalSucesso, 1);
      expect(resultado.totalPendencias, 1);
      expect(resultado.totalProcessados, 2);
      expect(resultado.pendencias.single.nomeEpi, 'Bota');
      expect(resultado.pendencias.single.motivo, 'Sem setor vinculado');
    });
  });

  group('Regras de domínio: ordenação, maisRecentesPorEpi e validação', () {
    test(
      'ordenarAlertasPorUrgencia ordena por prioridade e menor diasRestantes',
      () {
        final baixa = AlertaReposicao.ler({
          'epiId': 1,
          'nomeEpi': 'Protetor Auricular',
          'tipoAlerta': 'DESCARTE_PROXIMO',
          'diasRestantes': 25,
          'prioridade': 'BAIXA',
        });
        final media = AlertaReposicao.ler({
          'epiId': 2,
          'nomeEpi': 'Óculos Ampla Visão',
          'tipoAlerta': 'DESCARTE_PROXIMO',
          'diasRestantes': 12,
          'prioridade': 'MEDIA',
        });
        final alta5Dias = AlertaReposicao.ler({
          'epiId': 3,
          'nomeEpi': 'Capacete',
          'tipoAlerta': 'DESCARTE_PROXIMO',
          'diasRestantes': 5,
          'prioridade': 'ALTA',
        });
        final altaVencida = AlertaReposicao.ler({
          'epiId': 4,
          'nomeEpi': 'Luva Térmica',
          'tipoAlerta': 'CA_PROXIMO_VENCIMENTO',
          'diasRestantes': -3,
          'prioridade': 'ALTA',
        });
        final critica = AlertaReposicao.ler({
          'epiId': 5,
          'nomeEpi': 'Respirador PFF2',
          'tipoAlerta': 'ESTOQUE_CRITICO',
          'diasRestantes': null,
          'prioridade': 'CRITICA',
        });

        final ordenados = ordenarAlertasPorUrgencia([
          baixa,
          alta5Dias,
          media,
          critica,
          altaVencida,
        ]);

        expect(ordenados.map((a) => a.nomeEpi).toList(), [
          'Respirador PFF2', // CRITICA
          'Luva Térmica', // ALTA (-3 dias)
          'Capacete', // ALTA (5 dias)
          'Óculos Ampla Visão', // MEDIA (12 dias)
          'Protetor Auricular', // BAIXA (25 dias)
        ]);
      },
    );

    test('maisRecentesPorEpi mantém só a última projeção de cada EPI e ordena por descarte', () {
      final antigaEpi1 = ProjecaoSubstituicao.ler({
        'id': 1,
        'epiId': 10,
        'nomeEpi': 'Capacete',
        'dataProjecao': '2026-10-01',
        'dataEstimadaDescarte': '2026-12-01',
      });
      final novaEpi1 = ProjecaoSubstituicao.ler({
        'id': 2,
        'epiId': 10,
        'nomeEpi': 'Capacete',
        'dataProjecao': '2026-11-01',
        'dataEstimadaDescarte': '2026-12-20',
      });
      final epi2MaisProximo = ProjecaoSubstituicao.ler({
        'id': 3,
        'epiId': 20,
        'nomeEpi': 'Luva',
        'dataProjecao': '2026-11-01',
        'dataEstimadaDescarte': '2026-12-05',
      });

      final resultado = maisRecentesPorEpi([
        antigaEpi1,
        novaEpi1,
        epi2MaisProximo,
      ]);

      expect(resultado, hasLength(2));
      expect(resultado.first.epiId, 20);
      expect(resultado.last.id, 2);
    });

    test('validarDataReferencia aceita vazio ou data válida e recusa data inválida', () {
      expect(validarDataReferencia(''), isNull);
      expect(validarDataReferencia('   '), isNull);
      expect(validarDataReferencia('30/11/2026'), isNull);
      expect(converterDataReferenciaIso('30/11/2026'), '2026-11-30');

      expect(
        validarDataReferencia('31/02/2026'),
        'Informe uma data válida no formato dd/mm/aaaa.',
      );
      expect(converterDataReferenciaIso('31/02/2026'), isNull);
    });
  });
}
