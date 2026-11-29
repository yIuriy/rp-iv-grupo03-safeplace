// Testes unitários de leitura defensiva dos modelos do módulo de áreas de risco (#323):
// histórico de alterações e inspeções, além de casos extremos de área e setor.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/data/historico_area.dart';
import 'package:safeplace/features/areas_risco/data/inspecao.dart';

void main() {
  group('RegistroHistoricoArea', () {
    test('lê registro completo do backend', () {
      final registro = RegistroHistoricoArea.ler({
        'id': 12,
        'tipoOperacao': 'ALTERACAO',
        'dataHora': '2026-11-20T14:30:00',
        'responsavel': 'gestor@safeplace.com',
        'descricao': 'Nível de perigo: MEDIO -> ALTO. Justificativa: revisão.',
      });

      expect(registro.id, 12);
      expect(registro.tipoOperacao, 'ALTERACAO');
      expect(registro.dataHora, DateTime(2026, 11, 20, 14, 30));
      expect(registro.responsavel, 'gestor@safeplace.com');
      expect(
        registro.descricao,
        'Nível de perigo: MEDIO -> ALTO. Justificativa: revisão.',
      );
    });

    test('suporta campos ausentes, nulos ou com tipo inesperado sem falhar', () {
      final registro = RegistroHistoricoArea.ler({
        'id': 'abc',
        'tipoOperacao': '   ',
        'dataHora': 'data-invalida',
        'responsavel': null,
        'descricao': 42,
      });

      expect(registro.id, isNull);
      expect(registro.tipoOperacao, isNull);
      expect(registro.dataHora, isNull);
      expect(registro.responsavel, isNull);
      expect(registro.descricao, isNull);
    });

    test('recusa corpo que não é lista ou objeto', () {
      expect(() => RegistroHistoricoArea.ler('texto'), throwsFormatException);
      expect(() => lerHistoricoArea({'id': 1}), throwsFormatException);
    });
  });

  group('Inspecao e ItemVerificado', () {
    test('lê inspeção completa com itens e contagem de não conformidades', () {
      final inspecoes = lerInspecoes([
        {
          'id': 7,
          'areaRiscoId': 3,
          'dataInspecao': '2026-11-25',
          'responsavelId': 1,
          'responsavelNome': 'Gestor Demo',
          'naoConformidades': 1,
          'itens': [
            {
              'id': 10,
              'descricao': 'NR-26: sinalização',
              'conformidade': false,
              'observacoes': 'Faixa apagada no corredor',
            },
            {
              'id': 11,
              'descricao': 'NR-12: proteção de máquinas',
              'conformidade': true,
              'observacoes': null,
            },
          ],
        },
      ]);

      expect(inspecoes, hasLength(1));
      final inspecao = inspecoes.first;
      expect(inspecao.id, 7);
      expect(inspecao.areaRiscoId, 3);
      expect(inspecao.dataInspecao, DateTime(2026, 11, 25));
      expect(inspecao.responsavelId, 1);
      expect(inspecao.responsavelNome, 'Gestor Demo');
      expect(inspecao.naoConformidades, 1);
      expect(inspecao.itens, hasLength(2));
      expect(inspecao.itens[0].descricao, 'NR-26: sinalização');
      expect(inspecao.itens[0].conformidade, isFalse);
      expect(inspecao.itens[0].observacoes, 'Faixa apagada no corredor');
      expect(inspecao.itens[1].conformidade, isTrue);
      expect(inspecao.itens[1].observacoes, isNull);
    });

    test('calcula não conformidades pelos itens quando campo vem ausente', () {
      final inspecao = Inspecao.ler({
        'itens': [
          {'descricao': 'Item 1', 'conformidade': false},
          {'descricao': 'Item 2', 'conformidade': true},
          {'descricao': 'Item 3', 'conformidade': false},
        ],
      });

      expect(inspecao.id, isNull);
      expect(inspecao.dataInspecao, isNull);
      expect(inspecao.responsavelNome, isNull);
      expect(inspecao.naoConformidades, 2);
      expect(inspecao.itens, hasLength(3));
    });

    test('usa reservas seguras quando campos do item ou da inspeção faltam', () {
      final inspecao = Inspecao.ler({
        'dataInspecao': 'invalida',
        'naoConformidades': 'dois',
        'itens': [
          {'descricao': '   ', 'conformidade': 'sim', 'observacoes': ''},
        ],
      });

      expect(inspecao.dataInspecao, isNull);
      expect(inspecao.naoConformidades, 0);
      expect(inspecao.itens.single.descricao, 'Item sem descrição');
      expect(inspecao.itens.single.conformidade, isNull);
      expect(inspecao.itens.single.observacoes, isNull);
    });

    test('recusa corpo que não segue o formato esperado', () {
      expect(() => Inspecao.ler(123), throwsFormatException);
      expect(() => ItemVerificado.ler(null), throwsFormatException);
      expect(() => lerInspecoes({'nao': 'lista'}), throwsFormatException);
    });
  });

  group('AreaRisco e Setor (leitura defensiva)', () {
    test('tolera objeto mínimo sem derrubar a leitura', () {
      final area = AreaRisco.ler(<String, Object?>{});
      expect(area.id, isNull);
      expect(area.nome, 'Área sem nome');
      expect(area.nivelPerigo, isNull);
      expect(area.agentesRisco, isEmpty);
      expect(area.episObrigatorios, isEmpty);

      final setor = Setor.ler(<String, Object?>{});
      expect(setor.id, isNull);
      expect(setor.nome, 'Setor sem nome');
      expect(setor.status, isNull);
      expect(setor.descricaoCurta, 'Setor sem nome');
    });
  });
}
