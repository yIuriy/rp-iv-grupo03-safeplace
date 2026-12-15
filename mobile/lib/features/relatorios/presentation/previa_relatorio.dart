// Pré-visualização de um relatório (RF18, #326), como o `PreviaRelatorio.tsx` do web: o mesmo
// conteúdo que vai para o CSV e o PDF. Indicadores em cartões e cada seção em tabela; na coluna
// "Total" ou "Quantidade" uma barra proporcional ao maior valor reforça o número, que continua
// escrito (a cor e o tamanho nunca carregam a informação sozinhos).

import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../data/relatorio.dart';

/// "Período de 01/01/2026 a 31/12/2026; gerado em 29/11/2026 10:15." Partes ausentes ficam de fora.
String descreverPeriodoDoRelatorio(Relatorio relatorio) {
  final inicio = relatorio.inicio;
  final fim = relatorio.fim;
  final gerado = relatorio.geradoEm;
  return [
    if (inicio != null && fim != null)
      'Período de ${formatarData(inicio)} a ${formatarData(fim)}',
    if (gerado != null) 'gerado em ${formatarDataHora(gerado)}',
  ].join('; ');
}

class PreviaRelatorio extends StatelessWidget {
  const PreviaRelatorio({super.key, required this.relatorio});

  final Relatorio relatorio;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final periodo = descreverPeriodoDoRelatorio(relatorio);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(relatorio.titulo, style: textos.headlineSmall),
        ),
        if (periodo.isNotEmpty) ...[
          const SizedBox(height: TokensDimensoes.space4),
          Text(
            '$periodo.',
            style: textos.bodyMedium?.copyWith(
              color: context.cores.textoSecundario,
            ),
          ),
        ],
        if (relatorio.semRegistros) ...[
          const SizedBox(height: TokensDimensoes.space16),
          const Aviso(
            tom: TomAviso.info,
            anunciar: true,
            titulo: 'Nenhum registro neste período.',
            mensagem: 'Confira se as datas cadastradas estão dentro do período escolhido. O recorte anual ou outro mês pode trazer os dados.',
          ),
        ],
        for (final secao in relatorio.secoes) ...[
          const SizedBox(height: TokensDimensoes.space24),
          _Secao(secao: secao),
        ],
      ],
    );
  }
}

class _Secao extends StatelessWidget {
  const _Secao({required this.secao});

  final SecaoRelatorio secao;

  @override
  Widget build(BuildContext context) {
    final tabela = secao.tabela;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            secao.titulo,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (secao.indicadores.isNotEmpty) ...[
          const SizedBox(height: TokensDimensoes.space12),
          Wrap(
            spacing: TokensDimensoes.space8,
            runSpacing: TokensDimensoes.space8,
            children: [
              for (final indicador in secao.indicadores)
                _CartaoIndicador(indicador: indicador),
            ],
          ),
        ],
        if (tabela != null) ...[
          const SizedBox(height: TokensDimensoes.space12),
          _TabelaSecao(titulo: secao.titulo, tabela: tabela),
        ],
      ],
    );
  }
}

class _CartaoIndicador extends StatelessWidget {
  const _CartaoIndicador({required this.indicador});

  final Indicador indicador;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '${indicador.rotulo}: ${indicador.valor}',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 140, maxWidth: 220),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(TokensDimensoes.radius8),
            border: Border.all(color: context.cores.borda),
          ),
          child: Padding(
            padding: const EdgeInsets.all(TokensDimensoes.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  indicador.rotulo,
                  style: textos.bodySmall?.copyWith(
                    color: context.cores.textoSecundario,
                  ),
                ),
                const SizedBox(height: TokensDimensoes.space4),
                Text(indicador.valor, style: textos.titleLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabelaSecao extends StatelessWidget {
  const _TabelaSecao({required this.titulo, required this.tabela});

  final String titulo;
  final TabelaRelatorio tabela;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    if (tabela.linhas.isEmpty) {
      return Text(
        tabela.semDados,
        style: textos.bodyMedium?.copyWith(
          color: context.cores.textoSecundario,
        ),
      );
    }
    final barra = tabela.colunaDaBarra;
    final maior = barra == null
        ? 0
        : tabela.linhas
              .map((linha) => int.parse(linha[barra]))
              .reduce((a, b) => a > b ? a : b);
    final numericas = [
      for (var c = 0; c < tabela.colunas.length; c++) tabela.numerica(c),
    ];
    return Semantics(
      label: 'Tabela: $titulo',
      container: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingTextStyle: textos.labelLarge,
          columnSpacing: TokensDimensoes.space24,
          horizontalMargin: TokensDimensoes.space12,
          border: TableBorder(
            horizontalInside: BorderSide(color: context.cores.borda),
          ),
          columns: [
            for (var c = 0; c < tabela.colunas.length; c++)
              DataColumn(label: Text(tabela.colunas[c]), numeric: numericas[c]),
          ],
          rows: [
            for (final linha in tabela.linhas)
              DataRow(
                cells: [
                  for (var c = 0; c < linha.length; c++)
                    DataCell(
                      c == barra
                          ? _CelulaComBarra(
                              valor: linha[c],
                              fracao: maior > 0
                                  ? int.parse(linha[c]) / maior
                                  : 0,
                            )
                          : Text(linha[c]),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CelulaComBarra extends StatelessWidget {
  const _CelulaComBarra({required this.valor, required this.fracao});

  final String valor;
  final double fracao;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 64,
            height: TokensDimensoes.space8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.cores.suave,
                borderRadius: BorderRadius.circular(TokensDimensoes.radius4),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fracao.clamp(0, 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(
                      TokensDimensoes.radius4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: TokensDimensoes.space8),
        Text(valor),
      ],
    );
  }
}
