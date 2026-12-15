// Período dos relatórios: mesmas regras do `PeriodoRelatorioValidador` do backend.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/relatorios/domain/validacao_periodo.dart';

void main() {
  group('mês e ano', () {
    test(
      'mês vira do primeiro ao último dia, inclusive fevereiro bissexto',
      () {
        expect(periodoDoMes(DateTime(2026, 11)), (
          inicio: '2026-11-01',
          fim: '2026-11-30',
        ));
        expect(periodoDoMes(DateTime(2028, 2)), (
          inicio: '2028-02-01',
          fim: '2028-02-29',
        ));
      },
    );

    test('ano vai de 1º de janeiro a 31 de dezembro', () {
      expect(periodoDoAno(2026), (inicio: '2026-01-01', fim: '2026-12-31'));
    });

    test('lerMes aceita mm/aaaa válido e recusa o resto', () {
      expect(lerMes('03/2026'), DateTime(2026, 3));
      expect(lerMes('13/2026'), isNull);
      expect(lerMes('00/2026'), isNull);
      expect(lerMes('3/2026'), isNull);
      expect(lerMes('03/1999'), isNull);
    });

    test('validações de mês e ano', () {
      expect(validarMes('11/2026'), isNull);
      expect(validarMes(''), mensagemMes);
      expect(validarAno('2026'), isNull);
      expect(validarAno('1999'), mensagemAno);
      expect(validarAno('abc'), mensagemAno);
      expect(validarAno(null), mensagemAno);
    });
  });

  group('período personalizado', () {
    test('início depois do fim é recusado', () {
      expect(validarFim('01/03/2026', inicio: '02/03/2026'), mensagemOrdem);
      final r = validarPeriodo(
        const RascunhoPeriodo(
          recorte: Recorte.personalizado,
          inicio: '10/05/2026',
          fim: '01/05/2026',
        ),
      );
      expect(r.periodo, isNull);
      expect(r.erros, {CampoPeriodo.fim: mensagemOrdem});
    });

    test('mesmo dia no início e no fim é aceito', () {
      expect(validarFim('02/03/2026', inicio: '02/03/2026'), isNull);
    });

    test('no máximo um ano, contando os dois dias', () {
      expect(validarFim('31/12/2026', inicio: '01/01/2026'), isNull);
      expect(validarFim('01/01/2027', inicio: '01/01/2026'), mensagemDuracao);
    });

    test('29/02 tem como limite 27/02 do ano seguinte, como no Java', () {
      expect(limiteDoPeriodo(DateTime(2028, 2, 29)), DateTime(2029, 2, 27));
      expect(validarFim('27/02/2029', inicio: '29/02/2028'), isNull);
      expect(validarFim('28/02/2029', inicio: '29/02/2028'), mensagemDuracao);
    });

    test('datas obrigatórias e válidas', () {
      expect(validarInicio(''), 'Informe a data inicial do período.');
      expect(validarInicio('31/02/2026'), mensagemDataInvalida);
      expect(validarFim(' '), 'Informe a data final do período.');
      expect(validarFim('99/99/2026'), mensagemDataInvalida);
      // Sem início legível, o erro fica só no início.
      expect(validarFim('01/03/2026', inicio: 'x'), isNull);
    });

    test('período válido sai em aaaa-mm-dd', () {
      final r = validarPeriodo(
        const RascunhoPeriodo(
          recorte: Recorte.personalizado,
          inicio: '01/03/2026',
          fim: '15/04/2026',
        ),
      );
      expect(r.erros, isEmpty);
      expect(r.periodo, (inicio: '2026-03-01', fim: '2026-04-15'));
    });
  });

  test('validarPeriodo confere só os campos do recorte', () {
    final anual = validarPeriodo(
      const RascunhoPeriodo(recorte: Recorte.anual, ano: '2025', mes: 'lixo'),
    );
    expect(anual.periodo, (inicio: '2025-01-01', fim: '2025-12-31'));

    final mensal = validarPeriodo(
      const RascunhoPeriodo(recorte: Recorte.mensal, mes: '2026'),
    );
    expect(mensal.erros, {CampoPeriodo.mes: mensagemMes});
  });

  test('máscara de mês', () {
    const mascara = MascaraMes();
    String aplicar(String texto) => mascara
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: texto))
        .text;
    expect(aplicar('1'), '1');
    expect(aplicar('112'), '11/2');
    expect(aplicar('11/20269'), '11/2026');
  });
}
