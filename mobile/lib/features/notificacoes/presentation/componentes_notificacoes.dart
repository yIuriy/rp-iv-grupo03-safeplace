// Componentes visuais de notificações, projeções e alertas de reposição (#322):
// - cartões de notificação de ocorrência (UC09) e de aviso de ação do plano (UC07);
// - cartões de alerta de reposição (ordenados por urgência) e de projeção de substituição (UC10);
// - diálogo/sheet de histórico de projeções de um EPI específico (`GET /api/projecoes/epi/{epiId}`).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/estados.dart';
import '../data/notificacao.dart';
import '../data/notificacoes_api.dart';
import '../data/projecao.dart';

String formatarDataHoraNotificacao(DateTime? momento) {
  if (momento == null) return 'Não informada';
  final h = momento.hour.toString().padLeft(2, '0');
  final m = momento.minute.toString().padLeft(2, '0');
  return '${formatarData(momento)} às $h:$m';
}

String formatarDataOuReserva(
  DateTime? data, [
  String reserva = 'Não se aplica',
]) => data == null ? reserva : formatarData(data);

/// Selo visual com texto e alto contraste (RNF11: a cor nunca carrega a informação sozinha).
class SeloNotificacao extends StatelessWidget {
  const SeloNotificacao({
    super.key,
    required this.texto,
    required this.frente,
    required this.fundo,
  });

  final String texto;
  final Color frente;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(TokensDimensoes.radius4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TokensDimensoes.space8,
          vertical: 2,
        ),
        child: Text(
          texto,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: frente, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Cartão de uma notificação de nova ocorrência aguardando triagem (`GET /api/notificacoes`).
class CartaoNotificacaoOcorrencia extends StatelessWidget {
  const CartaoNotificacaoOcorrencia({
    super.key,
    required this.notificacao,
    this.aoAbrirOcorrencia,
  });

  final NotificacaoOcorrencia notificacao;
  final void Function(int ocorrenciaId)? aoAbrirOcorrencia;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final ocorrenciaId = notificacao.ocorrenciaId;
    final acaoAbrir = ocorrenciaId != null && aoAbrirOcorrencia != null
        ? () => aoAbrirOcorrencia!(ocorrenciaId)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: TokensDimensoes.space12),
      child: InkWell(
        borderRadius: BorderRadius.circular(TokensDimensoes.radius8),
        onTap: acaoAbrir,
        child: Padding(
          padding: const EdgeInsets.all(TokensDimensoes.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: TokensDimensoes.space8,
                runSpacing: TokensDimensoes.space4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(notificacao.tituloExibicao, style: textos.titleMedium),
                  SeloNotificacao(
                    texto: notificacao.rotuloTipo,
                    frente: notificacao.ehAcidente
                        ? cores.perigo
                        : cores.alerta,
                    fundo: notificacao.ehAcidente
                        ? cores.perigoFundo
                        : cores.alertaFundo,
                  ),
                ],
              ),
              const SizedBox(height: TokensDimensoes.space8),
              Text(notificacao.mensagem, style: textos.bodyLarge),
              const SizedBox(height: TokensDimensoes.space8),
              Text(
                'Área: ${notificacao.areaExibicao}'
                '${notificacao.criadaEm == null ? '' : ' · ${formatarDataHoraNotificacao(notificacao.criadaEm)}'}',
                style: textos.bodyMedium?.copyWith(
                  color: cores.textoSecundario,
                ),
              ),
              if (notificacao.numeroProtocoloCat case final cat?) ...[
                const SizedBox(height: TokensDimensoes.space4),
                Text(
                  'Protocolo CAT: $cat',
                  style: textos.bodyMedium?.copyWith(
                    color: cores.textoSecundario,
                  ),
                ),
              ],
              if (acaoAbrir != null) ...[
                const SizedBox(height: TokensDimensoes.space12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: acaoAbrir,
                    icon: const Icon(Icons.open_in_new),
                    label: Text('Abrir ocorrência #$ocorrenciaId'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão de um aviso de prazo ou reatribuição de ação do plano (`GET /api/notificacoes/acoes`).
class CartaoNotificacaoAcao extends StatelessWidget {
  const CartaoNotificacaoAcao({
    super.key,
    required this.notificacao,
    this.aoAbrirOcorrencia,
  });

  final NotificacaoAcao notificacao;
  final void Function(int ocorrenciaId)? aoAbrirOcorrencia;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final idOcorrencia = notificacao.idOcorrencia;
    final acaoAbrir = idOcorrencia != null && aoAbrirOcorrencia != null
        ? () => aoAbrirOcorrencia!(idOcorrencia)
        : null;

    final vencido = notificacao.prazoVencido;
    final reatribuicao = notificacao.motivo == MotivoAvisoAcao.reatribuicao;
    final (frenteSelo, fundoSelo) = vencido
        ? (cores.perigo, cores.perigoFundo)
        : reatribuicao
        ? (cores.info, cores.infoFundo)
        : (cores.alerta, cores.alertaFundo);

    return Card(
      margin: const EdgeInsets.only(bottom: TokensDimensoes.space12),
      child: InkWell(
        borderRadius: BorderRadius.circular(TokensDimensoes.radius8),
        onTap: acaoAbrir,
        child: Padding(
          padding: const EdgeInsets.all(TokensDimensoes.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: TokensDimensoes.space8,
                runSpacing: TokensDimensoes.space4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(notificacao.tituloExibicao, style: textos.titleMedium),
                  SeloNotificacao(
                    texto: notificacao.rotuloMotivo,
                    frente: frenteSelo,
                    fundo: fundoSelo,
                  ),
                ],
              ),
              const SizedBox(height: TokensDimensoes.space8),
              Text(notificacao.mensagem, style: textos.bodyLarge),
              const SizedBox(height: TokensDimensoes.space8),
              Text(
                'Responsável: ${notificacao.responsavelExibicao}'
                '${notificacao.prazo == null ? '' : ' · Prazo: ${formatarData(notificacao.prazo!)}'}',
                style: textos.bodyMedium?.copyWith(
                  color: cores.textoSecundario,
                ),
              ),
              if (acaoAbrir != null) ...[
                const SizedBox(height: TokensDimensoes.space12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: acaoAbrir,
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text('Abrir plano da ocorrência #$idOcorrencia'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão de um alerta preventivo de reposição de EPI (`GET /api/projecoes/alertas`).
class CartaoAlertaReposicao extends StatelessWidget {
  const CartaoAlertaReposicao({
    super.key,
    required this.alerta,
    this.aoVerHistoricoEpi,
    this.aoAbrirEpi,
  });

  final AlertaReposicao alerta;
  final void Function(int epiId, String nomeEpi)? aoVerHistoricoEpi;
  final void Function(int epiId)? aoAbrirEpi;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final epiId = alerta.epiId;

    final (frentePrioridade, fundoPrioridade) = switch (alerta.prioridade) {
      PrioridadeAlerta.critica ||
      PrioridadeAlerta.alta => (cores.perigo, cores.perigoFundo),
      PrioridadeAlerta.media || null => (cores.alerta, cores.alertaFundo),
      PrioridadeAlerta.baixa => (cores.info, cores.infoFundo),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: TokensDimensoes.space12),
      child: Padding(
        padding: const EdgeInsets.all(TokensDimensoes.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(alerta.nomeEpi, style: textos.titleMedium),
            const SizedBox(height: TokensDimensoes.space8),
            Wrap(
              spacing: TokensDimensoes.space8,
              runSpacing: TokensDimensoes.space4,
              children: [
                SeloNotificacao(
                  texto: 'Urgência: ${alerta.rotuloPrioridade}',
                  frente: frentePrioridade,
                  fundo: fundoPrioridade,
                ),
                SeloNotificacao(
                  texto: alerta.rotuloTipo,
                  frente: cores.info,
                  fundo: cores.infoFundo,
                ),
              ],
            ),
            const SizedBox(height: TokensDimensoes.space8),
            Text(alerta.mensagem, style: textos.bodyLarge),
            const SizedBox(height: TokensDimensoes.space8),
            _LinhaDado(
              rotulo: 'Data limite',
              valor: formatarDataOuReserva(alerta.dataLimiteEstimada),
            ),
            _LinhaDado(rotulo: 'Prazo', valor: alerta.textoPrazo),
            if (epiId != null &&
                (aoVerHistoricoEpi != null || aoAbrirEpi != null)) ...[
              const SizedBox(height: TokensDimensoes.space12),
              Wrap(
                spacing: TokensDimensoes.space8,
                runSpacing: TokensDimensoes.space8,
                children: [
                  if (aoVerHistoricoEpi != null)
                    OutlinedButton.icon(
                      onPressed: () =>
                          aoVerHistoricoEpi!(epiId, alerta.nomeEpi),
                      icon: const Icon(Icons.history),
                      label: const Text('Histórico do EPI'),
                    ),
                  if (aoAbrirEpi != null)
                    TextButton.icon(
                      onPressed: () => aoAbrirEpi!(epiId),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Abrir EPI'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cartão de uma projeção de substituição registrada (`GET /api/projecoes`).
class CartaoProjecao extends StatelessWidget {
  const CartaoProjecao({
    super.key,
    required this.projecao,
    this.aoVerHistoricoEpi,
    this.aoAbrirEpi,
  });

  final ProjecaoSubstituicao projecao;
  final void Function(int epiId, String nomeEpi)? aoVerHistoricoEpi;
  final void Function(int epiId)? aoAbrirEpi;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final epiId = projecao.epiId;

    return Card(
      margin: const EdgeInsets.only(bottom: TokensDimensoes.space12),
      child: Padding(
        padding: const EdgeInsets.all(TokensDimensoes.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(projecao.nomeEpi, style: textos.titleMedium),
            const SizedBox(height: TokensDimensoes.space4),
            _LinhaDado(
              rotulo: 'Descarte estimado',
              valor: formatarDataOuReserva(
                projecao.dataEstimadaDescarte,
                'Não informada',
              ),
            ),
            _LinhaDado(rotulo: 'Justificativa', valor: projecao.justificativa),
            _LinhaDado(
              rotulo: 'Validade do CA',
              valor: formatarDataOuReserva(
                projecao.validadeCa,
                'Não informada',
              ),
            ),
            _LinhaDado(rotulo: 'Saldo', valor: projecao.saldoExibicao),
            _LinhaDado(
              rotulo: 'Calculada em',
              valor: formatarDataOuReserva(
                projecao.dataProjecao,
                'Não informada',
              ),
            ),
            if (epiId != null &&
                (aoVerHistoricoEpi != null || aoAbrirEpi != null)) ...[
              const SizedBox(height: TokensDimensoes.space12),
              Wrap(
                spacing: TokensDimensoes.space8,
                runSpacing: TokensDimensoes.space8,
                children: [
                  if (aoVerHistoricoEpi != null)
                    OutlinedButton.icon(
                      onPressed: () =>
                          aoVerHistoricoEpi!(epiId, projecao.nomeEpi),
                      icon: const Icon(Icons.history),
                      label: const Text('Histórico do EPI'),
                    ),
                  if (aoAbrirEpi != null)
                    TextButton.icon(
                      onPressed: () => aoAbrirEpi!(epiId),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Abrir EPI'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinhaDado extends StatelessWidget {
  const _LinhaDado({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: TokensDimensoes.space8),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rotulo,
              style: textos.labelMedium?.copyWith(
                color: context.cores.textoSecundario,
              ),
            ),
            Text(valor, style: textos.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Abre o modal com o histórico completo de projeções de um EPI (`GET /api/projecoes/epi/{epiId}`).
Future<void> abrirHistoricoProjecoesEpi(
  BuildContext context, {
  required int epiId,
  required String nomeEpi,
  void Function(int epiId)? aoAbrirEpi,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DialogoHistoricoProjecoesEpi(
      epiId: epiId,
      nomeEpi: nomeEpi,
      aoAbrirEpi: aoAbrirEpi,
    ),
  );
}

class DialogoHistoricoProjecoesEpi extends ConsumerWidget {
  const DialogoHistoricoProjecoesEpi({
    super.key,
    required this.epiId,
    required this.nomeEpi,
    this.aoAbrirEpi,
  });

  final int epiId;
  final String nomeEpi;
  final void Function(int epiId)? aoAbrirEpi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final consulta = ref.watch(projecoesPorEpiProvider(epiId));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Histórico de projeções: $nomeEpi',
                    style: textos.titleLarge,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Fechar histórico de projeções',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (aoAbrirEpi != null) ...[
            const SizedBox(height: TokensDimensoes.space8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  aoAbrirEpi!(epiId);
                },
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text('Ver ficha do EPI #$epiId'),
              ),
            ),
          ],
          const SizedBox(height: TokensDimensoes.space16),
          ConteudoComCache<List<ProjecaoSubstituicao>>(
            valor: consulta,
            carregando: 'Carregando histórico de projeções do EPI...',
            falha: 'Não foi possível carregar o histórico de projeções.',
            descreverFalha: descreverFalhaDeProjecoes,
            aoTentarDeNovo: () =>
                ref.invalidate(projecoesPorEpiProvider(epiId)),
            construir: (projecoes, _) {
              if (projecoes.isEmpty) {
                return const EstadoVazio(
                  icone: Icons.history_toggle_off,
                  titulo: 'Nenhuma projeção para este EPI',
                  descricao: 'Solicite uma análise de projeção para calcular a previsão de substituição deste EPI.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final projecao in projecoes)
                    CartaoProjecao(projecao: projecao),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
