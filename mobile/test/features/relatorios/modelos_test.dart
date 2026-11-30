// Leitura defensiva da pré-visualização de relatório: campos ausentes ou de outro tipo não derrubam
// a tela.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/relatorios/data/relatorio.dart';

import 'apoio_relatorios.dart';

void main() {
  test('lê o relatório completo', () {
    final relatorio = Relatorio.ler(relatorioAcidentesJson);

    expect(relatorio.titulo, 'Relatório de acidentes e incidentes');
    expect(relatorio.inicio, DateTime(2026));
    expect(relatorio.fim, DateTime(2026, 12, 31));
    expect(relatorio.geradoEm, DateTime(2026, 11, 29, 10, 15));
    expect(relatorio.semRegistros, isFalse);
    expect(relatorio.secoes, hasLength(2));
    final resumo = relatorio.secoes.first;
    expect(resumo.indicadores.map((i) => '${i.rotulo}=${i.valor}'), [
      'Total de ocorrências=5',
      'Acidentes=3',
    ]);
    expect(resumo.tabela, isNull);
    final tabela = relatorio.secoes.last.tabela!;
    expect(tabela.colunas, ['Gravidade', 'Quantidade']);
    expect(tabela.linhas, [
      ['Alta', '2'],
      ['Baixa', '1'],
    ]);
    expect(tabela.colunaDaBarra, 1);
    expect(tabela.numerica(0), isFalse);
  });

  test('campos ausentes viram reservas, sem exceção', () {
    final relatorio = Relatorio.ler(<String, Object?>{});
    expect(relatorio.titulo, 'Relatório');
    expect(relatorio.inicio, isNull);
    expect(relatorio.geradoEm, isNull);
    expect(relatorio.secoes, isEmpty);
    // Sem seção nenhuma, a tela trata como período sem dados.
    expect(relatorio.semRegistros, isTrue);
  });

  test('itens fora do contrato somem e linhas são ajustadas às colunas', () {
    final relatorio = Relatorio.ler({
      'titulo': 'Áreas',
      'semRegistros': 'sim', // só `true` conta
      'secoes': [
        'texto solto',
        {
          'indicadores': [
            {'valor': '3'}, // sem rótulo
            {'rotulo': 'Áreas', 'valor': 4},
            {'rotulo': 'Inspeções', 'valor': null},
          ],
          'tabela': {
            'colunas': ['Área', 'Total'],
            'linhas': [
              ['Caldeiraria'],
              ['Solda', '2', 'sobra'],
              'linha inválida',
            ],
          },
        },
      ],
    });

    expect(relatorio.semRegistros, isFalse);
    final secao = relatorio.secoes.single;
    expect(secao.titulo, 'Seção sem título');
    expect(secao.indicadores.map((i) => '${i.rotulo}=${i.valor}'), [
      'Áreas=4',
      'Inspeções=-',
    ]);
    final tabela = secao.tabela!;
    expect(tabela.linhas, [
      ['Caldeiraria', ''],
      ['Solda', '2'],
      ['', ''],
    ]);
    expect(tabela.semDados, TabelaRelatorio.semDadosPadrao);
    // Coluna "Total" com célula vazia não é numérica: sem barra.
    expect(tabela.colunaDaBarra, isNull);
  });

  test('tabela sem colunas é descartada', () {
    final secao = SecaoRelatorio.ler({
      'titulo': 'Vazia',
      'tabela': {'colunas': <Object?>[], 'linhas': <Object?>[]},
    });
    expect(secao!.tabela, isNull);
  });

  test('resposta que não é objeto é recusada', () {
    expect(() => Relatorio.ler('erro'), throwsFormatException);
    expect(() => Relatorio.ler(null), throwsFormatException);
  });

  test('tipos e formatos usam os valores da API', () {
    expect(TipoRelatorio.values.map((t) => t.caminho), [
      'acidentes',
      'treinamentos',
      'areas-risco',
    ]);
    expect(FormatoRelatorio.pdf.codigo, 'PDF');
    expect(FormatoRelatorio.csv.extensao, 'csv');
  });
}
