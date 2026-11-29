// Alertas do UC02 calculados pelo backend na data da consulta: certificações vencidas que
// necessitam de renovação (cenário I), certificações que vencem dentro da antecedência de alerta
// (regra 1), treinamentos com validade vencidos ou perto de vencer (#192) e colaboradores sem
// histórico de certificações (cenário III). Tocar num item abre o detalhe do colaborador.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import 'componentes_capacitacao.dart';

class AlertasPainel extends ConsumerWidget {
  const AlertasPainel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => ref
          .refresh(alertasCapacitacaoProvider.future)
          .then((_) {}, onError: (_) {}),
      child: ListView(
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          ConteudoComCache<AlertasCapacitacao>(
            valor: ref.watch(alertasCapacitacaoProvider),
            carregando: 'Carregando alertas...',
            falha: 'Não foi possível carregar os alertas de capacitação.',
            descreverFalha: descreverFalhaDeConsultaCapacitacao,
            aoTentarDeNovo: () => ref.invalidate(alertasCapacitacaoProvider),
            construir: (alertas, _) => _Alertas(alertas: alertas),
          ),
        ],
      ),
    );
  }
}

class _Alertas extends StatelessWidget {
  const _Alertas({required this.alertas});

  final AlertasCapacitacao alertas;

  void _consultar(BuildContext context, int? colaboradorId) =>
      context.go('/capacitacoes/$colaboradorId');

  VoidCallback? _aoTocar(BuildContext context, int? colaboradorId) =>
      colaboradorId == null ? null : () => _consultar(context, colaboradorId);

  @override
  Widget build(BuildContext context) {
    final dias = alertas.diasAntecedenciaAlerta;
    final referencia = alertas.dataReferencia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            '${referencia == null ? 'Situação calculada na data da consulta.' : 'Situação calculada em ${dataOuNaoInformada(referencia)}.'} '
            'Alertas de vencimento com $dias dias de antecedência.'
            '${alertas.total == 0 ? ' Nenhum alerta no momento.' : ''}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.cores.textoSecundario),
          ),
        ),
        _Secao<AlertaCertificacao>(
          titulo: 'Certificações vencidas',
          descricao: 'Necessitam de renovação. A certificação vence na própria data de vencimento.',
          vazio: 'Nenhuma certificação vencida.',
          itens: alertas.vencidas,
          cartao: (alerta) => _cartaoCertificacao(context, alerta),
        ),
        _Secao<AlertaCertificacao>(
          titulo: 'Certificações que vencem em até $dias dias',
          descricao: 'Da que vence primeiro para a última.',
          vazio: 'Nenhuma certificação próxima do vencimento.',
          itens: alertas.proximasDoVencimento,
          cartao: (alerta) => _cartaoCertificacao(context, alerta),
        ),
        _Secao<AlertaTreinamento>(
          titulo: 'Treinamentos vencidos',
          descricao: 'Só vencem os treinamentos cadastrados com validade. Treinamento vencido não atende a exigência da tarefa.',
          vazio: 'Nenhum treinamento vencido.',
          itens: alertas.treinamentosVencidos,
          cartao: (alerta) => _cartaoTreinamento(context, alerta),
        ),
        _Secao<AlertaTreinamento>(
          titulo: 'Treinamentos que vencem em até $dias dias',
          descricao: 'Do que vence primeiro para o último.',
          vazio: 'Nenhum treinamento próximo do vencimento.',
          itens: alertas.treinamentosProximosDoVencimento,
          cartao: (alerta) => _cartaoTreinamento(context, alerta),
        ),
        _Secao<PendenciaColaborador>(
          titulo: textoSemCertificacoes,
          descricao: 'A ausência de histórico indica pendência da trilha inicial de integração e de treinamentos admissionais.',
          vazio: 'Todos os colaboradores têm certificações cadastradas.',
          itens: alertas.pendencias,
          cartao: (pendencia) => CartaoCapacitacao(
            titulo: pendencia.colaboradorNome,
            linhas: [
              pendencia.mensagens.isEmpty
                  ? 'Pendência de capacitação.'
                  : pendencia.mensagens.join('; '),
            ],
            rotuloAcao:
                'Consultar capacitações de ${pendencia.colaboradorNome}',
            aoTocar: _aoTocar(context, pendencia.colaboradorId),
          ),
        ),
      ],
    );
  }

  Widget _cartaoCertificacao(
    BuildContext context,
    AlertaCertificacao alerta,
  ) => CartaoCapacitacao(
    titulo: alerta.colaboradorNome,
    etiqueta: EtiquetaSituacao.certificacao(alerta.status),
    linhas: [
      alerta.nome,
      if (alerta.dataEmissao case final emissao?)
        'Emitida em ${dataOuNaoInformada(emissao)}',
      'Vencimento em ${dataOuNaoInformada(alerta.dataVencimento)}',
    ],
    rotuloAcao:
        'Consultar capacitações de ${alerta.colaboradorNome} (${alerta.nome})',
    aoTocar: _aoTocar(context, alerta.colaboradorId),
  );

  Widget _cartaoTreinamento(
    BuildContext context,
    AlertaTreinamento alerta,
  ) => CartaoCapacitacao(
    titulo: alerta.colaboradorNome,
    etiqueta: EtiquetaSituacao.treinamento(alerta.status),
    linhas: [
      alerta.nome,
      'Realizado em ${dataOuNaoInformada(alerta.dataRealizacao)}',
      'Vencimento em ${dataOuNaoInformada(alerta.dataVencimento)}',
    ],
    rotuloAcao:
        'Consultar capacitações de ${alerta.colaboradorNome} (${alerta.nome})',
    aoTocar: _aoTocar(context, alerta.colaboradorId),
  );
}

class _Secao<T> extends StatelessWidget {
  const _Secao({
    required this.titulo,
    required this.descricao,
    required this.vazio,
    required this.itens,
    required this.cartao,
  });

  final String titulo;
  final String descricao;
  final String vazio;
  final List<T> itens;
  final Widget Function(T item) cartao;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: TokensDimensoes.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloDeSecao(
            titulo: titulo,
            quantidade: itens.length,
            descricao: descricao,
          ),
          if (itens.isEmpty)
            Text(vazio)
          else
            for (final item in itens) ...[
              cartao(item),
              const SizedBox(height: TokensDimensoes.space8),
            ],
        ],
      ),
    );
  }
}
