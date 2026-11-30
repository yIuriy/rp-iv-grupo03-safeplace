// Modelos de `/api/relatorios` (RF18, #326), portados de `frontend/src/features/relatorios/api.ts`.
// A leitura é defensiva: só uma resposta que nem é objeto JSON é recusada. Campo ausente, nulo ou de
// outro tipo vira o valor de reserva; seção, indicador ou célula fora do contrato some ou fica em
// branco, sem derrubar a pré-visualização.

import '../../../core/api/leitura.dart';

enum TipoRelatorio {
  acidentes(
    'acidentes',
    'Acidentes e incidentes',
    'Totais do período, ocorrências por mês, acidentes por gravidade e por área de risco.',
  ),
  treinamentos(
    'treinamentos',
    'Treinamentos e certificações',
    'Treinamentos realizados no período e certificações vencidas ou a vencer no último dia.',
  ),
  areasRisco(
    'areas-risco',
    'Áreas de maior risco',
    'Ranking das áreas pelas ocorrências do período, com nível de perigo e inspeções.',
  );

  const TipoRelatorio(this.caminho, this.rotulo, this.descricao);

  /// Trecho da URL (`/api/relatorios/{caminho}`).
  final String caminho;
  final String rotulo;
  final String descricao;
}

enum FormatoRelatorio {
  pdf('PDF', 'pdf', 'application/pdf'),
  csv('CSV', 'csv', 'text/csv');

  const FormatoRelatorio(this.codigo, this.extensao, this.tipoConteudo);

  /// Valor do parâmetro `formato`.
  final String codigo;
  final String extensao;

  /// Reserva quando o servidor não informa o `Content-Type`.
  final String tipoConteudo;
}

class Indicador {
  const Indicador({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  /// Indicador sem rótulo não diz nada: fica fora (`null`).
  static Indicador? ler(Object? dado) {
    if (dado is! Bruto) return null;
    final rotulo = textoOuNulo(dado['rotulo']);
    if (rotulo == null) return null;
    return Indicador(rotulo: rotulo, valor: _celula(dado['valor'], '-'));
  }
}

/// Texto da célula. O backend manda tudo em texto; número também é aceito.
String _celula(Object? valor, [String reserva = '']) => switch (valor) {
  final String texto => texto,
  final num numero => '$numero',
  _ => reserva,
};

class TabelaRelatorio {
  const TabelaRelatorio({
    required this.colunas,
    required this.linhas,
    required this.semDados,
  });

  final List<String> colunas;

  /// Cada linha tem exatamente uma célula por coluna (completada ou cortada na leitura).
  final List<List<String>> linhas;

  /// O que a tela diz quando não há linhas no período.
  final String semDados;

  static const semDadosPadrao = 'Sem dados no período.';

  static TabelaRelatorio? ler(Object? dado) {
    if (dado is! Bruto) return null;
    final colunas = listaOuVazia(dado['colunas'], (c) => _celula(c));
    if (colunas.isEmpty) return null;
    final linhas = listaOuVazia(dado['linhas'], (linha) {
      final celulas = listaOuVazia(linha, (c) => _celula(c));
      return List.generate(
        colunas.length,
        (i) => i < celulas.length ? celulas[i] : '',
      );
    });
    return TabelaRelatorio(
      colunas: colunas,
      linhas: linhas,
      semDados: texto(dado['semDados'], semDadosPadrao),
    );
  }

  static final _inteiro = RegExp(r'^\d+$');

  /// Coluna toda de inteiros, alinhada à direita na tela.
  bool numerica(int coluna) =>
      linhas.isNotEmpty &&
      linhas.every((linha) => _inteiro.hasMatch(linha[coluna]));

  /// Coluna "Total" ou "Quantidade" que ganha a barra proporcional, como no web; `null` sem ela.
  int? get colunaDaBarra {
    final indice = colunas.indexWhere((c) => c == 'Total' || c == 'Quantidade');
    return indice >= 0 && numerica(indice) ? indice : null;
  }
}

class SecaoRelatorio {
  const SecaoRelatorio({
    required this.titulo,
    this.indicadores = const [],
    this.tabela,
  });

  final String titulo;
  final List<Indicador> indicadores;
  final TabelaRelatorio? tabela;

  static SecaoRelatorio? ler(Object? dado) {
    if (dado is! Bruto) return null;
    final indicadores = [
      for (final i in listaOuVazia(dado['indicadores'], Indicador.ler)) ?i,
    ];
    final tabela = TabelaRelatorio.ler(dado['tabela']);
    final titulo = textoOuNulo(dado['titulo']);
    if (titulo == null && indicadores.isEmpty && tabela == null) return null;
    return SecaoRelatorio(
      titulo: titulo ?? 'Seção sem título',
      indicadores: indicadores,
      tabela: tabela,
    );
  }
}

/// Formato de `RelatorioResponse`: o mesmo conteúdo que vai para o CSV e o PDF.
class Relatorio {
  const Relatorio({
    required this.tipo,
    required this.titulo,
    this.inicio,
    this.fim,
    this.geradoEm,
    this.semRegistros = false,
    this.secoes = const [],
  });

  final String tipo;
  final String titulo;
  final DateTime? inicio;
  final DateTime? fim;
  final DateTime? geradoEm;

  /// Nenhum registro do assunto no período: a tela avisa em vez de mostrar só zeros.
  final bool semRegistros;
  final List<SecaoRelatorio> secoes;

  factory Relatorio.ler(Object? dado) {
    final b = objeto(dado, 'Relatório incompatível com o contrato da API');
    final secoes = [
      for (final s in listaOuVazia(b['secoes'], SecaoRelatorio.ler)) ?s,
    ];
    return Relatorio(
      tipo: texto(b['tipo'], ''),
      titulo: texto(b['titulo'], 'Relatório'),
      inicio: dataOuNula(b['inicio']),
      fim: dataOuNula(b['fim']),
      geradoEm: dataOuNula(b['geradoEm']),
      // Sem seção nenhuma também é um relatório vazio, não um erro.
      semRegistros: b['semRegistros'] == true || secoes.isEmpty,
      secoes: secoes,
    );
  }
}
