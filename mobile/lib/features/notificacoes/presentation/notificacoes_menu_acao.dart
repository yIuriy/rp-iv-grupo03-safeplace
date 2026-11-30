// Menu de notificações na AppBar (`BotaoNotificacoesAppBar` + `NotificacoesMenuSheet`, #322):
// - exclusivo do Gestor de Segurança;
// - consulta `GET /api/notificacoes` (novas ocorrências) e `GET /api/notificacoes/acoes` (prazos/ações);
// - atualiza ao abrir o app e sempre que o app volta ao primeiro plano (`AppLifecycleState.resumed`);
// - exibe contador acessível e permite navegar diretamente para a ocorrência/plano ou para `/alertas`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/estados.dart';
import '../data/notificacao.dart';
import '../data/notificacoes_api.dart';
import 'componentes_notificacoes.dart';

const _limiteMenuRapido = 5;

/// Ícone de sino com contador na `AppBar` da `CascaApp`, exclusivo do Gestor de Segurança.
class BotaoNotificacoesAppBar extends ConsumerStatefulWidget {
  const BotaoNotificacoesAppBar({
    super.key,
    required this.aoAbrirOcorrencia,
    required this.aoAbrirOcorrencias,
    required this.aoAbrirAlertas,
  });

  final void Function(int ocorrenciaId) aoAbrirOcorrencia;
  final VoidCallback aoAbrirOcorrencias;
  final VoidCallback aoAbrirAlertas;

  @override
  ConsumerState<BotaoNotificacoesAppBar> createState() =>
      _BotaoNotificacoesAppBarState();
}

class _BotaoNotificacoesAppBarState
    extends ConsumerState<BotaoNotificacoesAppBar>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Atualiza as notificações ao voltar ao primeiro plano (o backend emite alertas de prazo a cada hora).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(notificacoesOcorrenciaProvider);
      ref.invalidate(notificacoesAcaoProvider);
    }
  }

  void _abrirMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NotificacoesMenuSheet(
        aoAbrirOcorrencia: (id) {
          Navigator.of(context).pop();
          widget.aoAbrirOcorrencia(id);
        },
        aoAbrirOcorrencias: () {
          Navigator.of(context).pop();
          widget.aoAbrirOcorrencias();
        },
        aoAbrirAlertas: () {
          Navigator.of(context).pop();
          widget.aoAbrirAlertas();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ocorrencias =
        ref.watch(notificacoesOcorrenciaProvider).value?.dados ??
        const <NotificacaoOcorrencia>[];
    final acoes =
        ref.watch(notificacoesAcaoProvider).value?.dados ??
        const <NotificacaoAcao>[];
    final total = ocorrencias.length + acoes.length;

    final rotulo = switch (total) {
      0 => 'Notificações',
      1 => 'Notificações: 1 aviso pendente',
      _ => 'Notificações: $total avisos pendentes',
    };

    final esquema = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: rotulo,
      onPressed: _abrirMenu,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_outlined),
          if (total > 0)
            Positioned(
              right: -6,
              top: -6,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: esquema.error,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    child: Text(
                      total > 99 ? '99+' : '$total',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: esquema.onError,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Painel rápido (`NotificacoesMenu`) aberto pelo sino da `AppBar`.
class NotificacoesMenuSheet extends ConsumerWidget {
  const NotificacoesMenuSheet({
    super.key,
    required this.aoAbrirOcorrencia,
    required this.aoAbrirOcorrencias,
    required this.aoAbrirAlertas,
  });

  final void Function(int ocorrenciaId) aoAbrirOcorrencia;
  final VoidCallback aoAbrirOcorrencias;
  final VoidCallback aoAbrirAlertas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final consultaOcorrencias = ref.watch(notificacoesOcorrenciaProvider);
    final consultaAcoes = ref.watch(notificacoesAcaoProvider);

    final ocorrencias =
        consultaOcorrencias.value?.dados ?? const <NotificacaoOcorrencia>[];
    final acoes = consultaAcoes.value?.dados ?? const <NotificacaoAcao>[];
    final total = ocorrencias.length + acoes.length;
    final carregando =
        (consultaOcorrencias.isLoading && !consultaOcorrencias.hasValue) ||
        (consultaAcoes.isLoading && !consultaAcoes.hasValue);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('Notificações', style: textos.titleLarge),
                    ),
                    Text(
                      switch (total) {
                        0 => 'Nenhuma notificação pendente',
                        1 => '1 notificação registrada',
                        _ => '$total notificações registradas',
                      },
                      style: textos.bodyMedium?.copyWith(
                        color: cores.textoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Atualizar notificações',
                onPressed: () {
                  ref.invalidate(notificacoesOcorrenciaProvider);
                  ref.invalidate(notificacoesAcaoProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Fechar painel de notificações',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: TokensDimensoes.space12),
          FilledButton.icon(
            onPressed: aoAbrirAlertas,
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Ver todos em Alertas e Projeções'),
          ),
          const SizedBox(height: TokensDimensoes.space16),
          if (carregando)
            const EstadoCarregando(texto: 'Carregando notificações...')
          else if (total == 0)
            const EstadoVazio(
              icone: Icons.notifications_none_outlined,
              titulo: 'Nenhuma notificação no momento',
              descricao: 'Novos relatos aguardando triagem e avisos de prazo das ações do plano aparecerão aqui.',
            )
          else ...[
            if (ocorrencias.isNotEmpty) ...[
              Semantics(
                header: true,
                child: Text(
                  'Novos relatos aguardando triagem (${ocorrencias.length})',
                  style: textos.titleMedium,
                ),
              ),
              const SizedBox(height: TokensDimensoes.space8),
              for (final item in ocorrencias.take(_limiteMenuRapido))
                CartaoNotificacaoOcorrencia(
                  notificacao: item,
                  aoAbrirOcorrencia: aoAbrirOcorrencia,
                ),
            ],
            if (acoes.isNotEmpty) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Semantics(
                header: true,
                child: Text(
                  'Avisos de ações do plano (${acoes.length})',
                  style: textos.titleMedium,
                ),
              ),
              const SizedBox(height: TokensDimensoes.space8),
              for (final item in acoes.take(_limiteMenuRapido))
                CartaoNotificacaoAcao(
                  notificacao: item,
                  aoAbrirOcorrencia: aoAbrirOcorrencia,
                ),
            ],
            const SizedBox(height: TokensDimensoes.space8),
            TextButton(
              onPressed: aoAbrirOcorrencias,
              child: const Text('Ver todas as ocorrências'),
            ),
          ],
        ],
      ),
    );
  }
}
