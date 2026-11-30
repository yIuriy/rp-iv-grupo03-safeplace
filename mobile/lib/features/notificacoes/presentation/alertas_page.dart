// Tela `/alertas` (#322): Notificações internas (UC09 e UC07) e Projeções de substituição /
// Alertas preventivos de reposição de EPIs (RF21, UC10, US21), exclusiva do Gestor de Segurança.
// Leituras com cache offline por conta (RNF08) e solicitação de análise desabilitada sem conexão.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/estados.dart';
import '../data/notificacao.dart';
import '../data/notificacoes_api.dart';
import '../data/projecao.dart';
import '../domain/validacao_e_ordenacao.dart';
import 'componentes_notificacoes.dart';

enum SecaoAlertas { notificacoes, projecoes }

class AlertasPage extends ConsumerStatefulWidget {
  const AlertasPage({
    super.key,
    required this.aoAbrirOcorrencia,
    required this.aoAbrirOcorrencias,
    required this.aoAbrirEpi,
    this.secaoInicial = SecaoAlertas.notificacoes,
  });

  final void Function(int ocorrenciaId) aoAbrirOcorrencia;
  final VoidCallback aoAbrirOcorrencias;
  final void Function(int epiId) aoAbrirEpi;
  final SecaoAlertas secaoInicial;

  @override
  ConsumerState<AlertasPage> createState() => _AlertasPageState();
}

class _AlertasPageState extends ConsumerState<AlertasPage> {
  late SecaoAlertas _secao = widget.secaoInicial;

  @override
  Widget build(BuildContext context) {
    final ocorrencias =
        ref.watch(notificacoesOcorrenciaProvider).value?.dados ??
        const <NotificacaoOcorrencia>[];
    final acoes =
        ref.watch(notificacoesAcaoProvider).value?.dados ??
        const <NotificacaoAcao>[];
    final totalNotificacoes = ocorrencias.length + acoes.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TokensDimensoes.layoutMobilePadding,
            TokensDimensoes.space12,
            TokensDimensoes.layoutMobilePadding,
            0,
          ),
          child: SegmentedButton<SecaoAlertas>(
            segments: [
              ButtonSegment(
                value: SecaoAlertas.notificacoes,
                icon: const Icon(Icons.notifications_outlined),
                label: Text(
                  totalNotificacoes > 0
                      ? 'Notificações ($totalNotificacoes)'
                      : 'Notificações',
                ),
              ),
              const ButtonSegment(
                value: SecaoAlertas.projecoes,
                icon: Icon(Icons.insights_outlined),
                label: Text('Projeções e EPIs'),
              ),
            ],
            selected: {_secao},
            onSelectionChanged: (nova) {
              if (nova.isNotEmpty) {
                setState(() => _secao = nova.first);
              }
            },
          ),
        ),
        Expanded(
          child: switch (_secao) {
            SecaoAlertas.notificacoes => _SecaoNotificacoes(
              aoAbrirOcorrencia: widget.aoAbrirOcorrencia,
              aoAbrirOcorrencias: widget.aoAbrirOcorrencias,
            ),
            SecaoAlertas.projecoes => _SecaoProjecoes(
              aoAbrirEpi: widget.aoAbrirEpi,
            ),
          },
        ),
      ],
    );
  }
}

class _SecaoNotificacoes extends ConsumerWidget {
  const _SecaoNotificacoes({
    required this.aoAbrirOcorrencia,
    required this.aoAbrirOcorrencias,
  });

  final void Function(int ocorrenciaId) aoAbrirOcorrencia;
  final VoidCallback aoAbrirOcorrencias;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final consultaOcorrencias = ref.watch(notificacoesOcorrenciaProvider);
    final consultaAcoes = ref.watch(notificacoesAcaoProvider);

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        ref.refresh(notificacoesOcorrenciaProvider.future),
        ref.refresh(notificacoesAcaoProvider.future),
      ]).then((_) {}, onError: (_) {}),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Acompanhe os novos relatos de ocorrências que aguardam triagem e os alertas de prazo ou reatribuição das ações do plano.',
              style: textos.bodyMedium?.copyWith(color: cores.textoSecundario),
            ),
            const SizedBox(height: TokensDimensoes.space16),
            Semantics(
              header: true,
              child: Text(
                'Novos relatos aguardando triagem',
                style: textos.titleLarge,
              ),
            ),
            const SizedBox(height: TokensDimensoes.space8),
            ConteudoComCache<List<NotificacaoOcorrencia>>(
              valor: consultaOcorrencias,
              carregando: 'Carregando notificações de ocorrências...',
              falha:
                  'Não foi possível carregar as notificações de ocorrências.',
              descreverFalha: descreverFalhaDeNotificacoes,
              aoTentarDeNovo: () =>
                  ref.invalidate(notificacoesOcorrenciaProvider),
              construir: (itens, _) {
                if (itens.isEmpty) {
                  return const EstadoVazio(
                    icone: Icons.assignment_turned_in_outlined,
                    titulo: 'Nenhum novo relato pendente',
                    descricao: 'As notificações de novas ocorrências registradas aparecerão aqui.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in itens)
                      CartaoNotificacaoOcorrencia(
                        notificacao: item,
                        aoAbrirOcorrencia: aoAbrirOcorrencia,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: TokensDimensoes.space24),
            Semantics(
              header: true,
              child: Text(
                'Avisos das ações do plano',
                style: textos.titleLarge,
              ),
            ),
            const SizedBox(height: TokensDimensoes.space8),
            ConteudoComCache<List<NotificacaoAcao>>(
              valor: consultaAcoes,
              carregando: 'Carregando avisos das ações do plano...',
              falha: 'Não foi possível carregar os avisos das ações do plano.',
              descreverFalha: descreverFalhaDeNotificacoes,
              aoTentarDeNovo: () => ref.invalidate(notificacoesAcaoProvider),
              construir: (itens, _) {
                if (itens.isEmpty) {
                  return const EstadoVazio(
                    icone: Icons.event_available_outlined,
                    titulo: 'Nenhum aviso de prazo ou reatribuição',
                    descricao: 'Alertas de vencimento e avisos de reatribuição das ações do plano aparecerão aqui.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in itens)
                      CartaoNotificacaoAcao(
                        notificacao: item,
                        aoAbrirOcorrencia: aoAbrirOcorrencia,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: TokensDimensoes.space12),
            OutlinedButton.icon(
              onPressed: aoAbrirOcorrencias,
              icon: const Icon(Icons.assignment_outlined),
              label: const Text('Ver todas as ocorrências'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecaoProjecoes extends ConsumerStatefulWidget {
  const _SecaoProjecoes({required this.aoAbrirEpi});

  final void Function(int epiId) aoAbrirEpi;

  @override
  ConsumerState<_SecaoProjecoes> createState() => _SecaoProjecoesState();
}

class _SecaoProjecoesState extends ConsumerState<_SecaoProjecoes> {
  final _dataController = TextEditingController();
  String? _dataReferenciaIso;
  String? _erroData;

  bool _analisando = false;
  ResultadoAnaliseProjecao? _resultadoAnalise;
  String? _falhaAnalise;

  @override
  void dispose() {
    _dataController.dispose();
    super.dispose();
  }

  void _aplicarDataReferencia() {
    final erro = validarDataReferencia(_dataController.text);
    if (erro != null) {
      setState(() => _erroData = erro);
      return;
    }
    setState(() {
      _erroData = null;
      _dataReferenciaIso = converterDataReferenciaIso(_dataController.text);
    });
  }

  void _limparDataReferencia() {
    _dataController.clear();
    setState(() {
      _erroData = null;
      _dataReferenciaIso = null;
    });
  }

  Future<void> _solicitarAnalise() async {
    if (_analisando) return;
    setState(() {
      _analisando = true;
      _falhaAnalise = null;
    });
    try {
      final resultado = await ref
          .read(projecoesRepositoryProvider)
          .solicitarAnalise();
      if (!mounted) return;
      setState(() {
        _analisando = false;
        _resultadoAnalise = resultado;
      });
      ref.invalidate(alertasReposicaoProvider(_dataReferenciaIso));
      ref.invalidate(projecoesProvider);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _analisando = false;
        _resultadoAnalise = null;
        _falhaAnalise = descreverFalhaDeAnalise(erro);
      });
    }
  }

  void _verHistoricoEpi(int epiId, String nomeEpi) {
    abrirHistoricoProjecoesEpi(
      context,
      epiId: epiId,
      nomeEpi: nomeEpi,
      aoAbrirEpi: widget.aoAbrirEpi,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final consultaAlertas = ref.watch(
      alertasReposicaoProvider(_dataReferenciaIso),
    );
    final consultaProjecoes = ref.watch(projecoesProvider);
    final somenteLeitura =
        (consultaAlertas.value?.somenteLeitura ?? false) ||
        (consultaProjecoes.value?.somenteLeitura ?? false);

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        ref.refresh(alertasReposicaoProvider(_dataReferenciaIso).future),
        ref.refresh(projecoesProvider.future),
      ]).then((_) {}, onError: (_) {}),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'O servidor calcula a previsão com o uso registrado nos empréstimos, a vida útil do EPI, o risco do setor e a validade do CA.',
              style: textos.bodyMedium?.copyWith(color: cores.textoSecundario),
            ),
            const SizedBox(height: TokensDimensoes.space12),
            FilledButton.icon(
              onPressed: (somenteLeitura || _analisando)
                  ? null
                  : _solicitarAnalise,
              icon: const Icon(Icons.auto_graph),
              label: Text(
                _analisando
                    ? 'Calculando projeções...'
                    : 'Solicitar análise de projeção',
              ),
            ),
            if (somenteLeitura) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Text(
                'Ações de escrita voltam quando a conexão voltar.',
                style: textos.bodySmall?.copyWith(color: cores.textoSecundario),
              ),
            ],
            if (_falhaAnalise case final falha?) ...[
              const SizedBox(height: TokensDimensoes.space16),
              Aviso(
                tom: TomAviso.perigo,
                anunciar: true,
                titulo: 'Análise não concluída',
                mensagem: falha,
                rotuloAcao: 'Tentar novamente',
                aoAgir: somenteLeitura ? null : _solicitarAnalise,
              ),
            ] else if (_resultadoAnalise case final resultado?) ...[
              const SizedBox(height: TokensDimensoes.space16),
              _PainelResultadoAnalise(
                resultado: resultado,
                habilitado: !somenteLeitura && !_analisando,
                aoTentarNovamente: _solicitarAnalise,
              ),
            ],
            const SizedBox(height: TokensDimensoes.space24),
            Semantics(
              header: true,
              child: Text('Lista de reposição', style: textos.titleLarge),
            ),
            const SizedBox(height: TokensDimensoes.space4),
            Text(
              'Alertas de descarte estimado, CA vencendo em até 30 dias e estoque crítico, ordenados por urgência.',
              style: textos.bodyMedium?.copyWith(color: cores.textoSecundario),
            ),
            const SizedBox(height: TokensDimensoes.space12),
            CampoTexto(
              rotulo: 'Data de referência dos alertas',
              controlador: _dataController,
              dica: 'dd/mm/aaaa',
              ajuda: 'Opcional. Em branco usa a data atual do servidor.',
              formatadores: const [MascaraData()],
              teclado: TextInputType.datetime,
              erroDoServidor: _erroData,
              aoMudar: (_) {
                if (_erroData != null) setState(() => _erroData = null);
              },
              aoEnviar: (_) => _aplicarDataReferencia(),
            ),
            const SizedBox(height: TokensDimensoes.space8),
            Wrap(
              spacing: TokensDimensoes.space8,
              runSpacing: TokensDimensoes.space8,
              children: [
                OutlinedButton.icon(
                  onPressed: _aplicarDataReferencia,
                  icon: const Icon(Icons.event),
                  label: const Text('Consultar data'),
                ),
                if (_dataReferenciaIso != null ||
                    _dataController.text.trim().isNotEmpty)
                  TextButton(
                    onPressed: _limparDataReferencia,
                    child: const Text('Usar data atual'),
                  ),
              ],
            ),
            const SizedBox(height: TokensDimensoes.space12),
            ConteudoComCache<List<AlertaReposicao>>(
              valor: consultaAlertas,
              carregando: 'Carregando lista de reposição...',
              falha: 'Não foi possível carregar a lista de reposição.',
              descreverFalha: descreverFalhaDeProjecoes,
              aoTentarDeNovo: () =>
                  ref.invalidate(alertasReposicaoProvider(_dataReferenciaIso)),
              construir: (itens, _) {
                final ordenados = ordenarAlertasPorUrgencia(itens);
                if (ordenados.isEmpty) {
                  return const EstadoVazio(
                    icone: Icons.verified_outlined,
                    titulo: 'Nenhum alerta de reposição',
                    descricao: 'Nenhum EPI atende agora às condições de alerta preventivo.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final alerta in ordenados)
                      CartaoAlertaReposicao(
                        alerta: alerta,
                        aoVerHistoricoEpi: _verHistoricoEpi,
                        aoAbrirEpi: widget.aoAbrirEpi,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: TokensDimensoes.space24),
            Semantics(
              header: true,
              child: Text('Projeções registradas', style: textos.titleLarge),
            ),
            const SizedBox(height: TokensDimensoes.space4),
            Text(
              'Projeção mais recente de cada EPI, da data estimada de descarte mais próxima para a mais distante.',
              style: textos.bodyMedium?.copyWith(color: cores.textoSecundario),
            ),
            const SizedBox(height: TokensDimensoes.space12),
            ConteudoComCache<List<ProjecaoSubstituicao>>(
              valor: consultaProjecoes,
              carregando: 'Carregando projeções...',
              falha: 'Não foi possível carregar as projeções.',
              descreverFalha: descreverFalhaDeProjecoes,
              aoTentarDeNovo: () => ref.invalidate(projecoesProvider),
              construir: (itens, _) {
                final recentes = maisRecentesPorEpi(itens);
                if (recentes.isEmpty) {
                  return const EstadoVazio(
                    icone: Icons.insights_outlined,
                    titulo: 'Nenhuma projeção registrada',
                    descricao: 'Solicite a análise de projeção para calcular a previsão de substituição dos EPIs.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final projecao in recentes)
                      CartaoProjecao(
                        projecao: projecao,
                        aoVerHistoricoEpi: _verHistoricoEpi,
                        aoAbrirEpi: widget.aoAbrirEpi,
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PainelResultadoAnalise extends StatelessWidget {
  const _PainelResultadoAnalise({
    required this.resultado,
    required this.habilitado,
    required this.aoTentarNovamente,
  });

  final ResultadoAnaliseProjecao resultado;
  final bool habilitado;
  final VoidCallback aoTentarNovamente;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    if (resultado.totalPendencias == 0) {
      return Aviso(
        tom: TomAviso.sucesso,
        anunciar: true,
        titulo: 'Análise concluída',
        mensagem: resultado.totalSucesso == 1
            ? '1 EPI com projeção calculada.'
            : '${resultado.totalSucesso} EPIs com projeção calculada.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Aviso(
          tom: TomAviso.alerta,
          anunciar: true,
          titulo: 'Análise concluída com pendências',
          mensagem:
              '${resultado.totalSucesso} de ${resultado.totalProcessados} EPIs com projeção calculada. '
              'Os EPIs abaixo não têm dados suficientes; corrija os dados e solicite nova tentativa.',
          rotuloAcao: 'Solicitar nova tentativa',
          aoAgir: habilitado ? aoTentarNovamente : null,
        ),
        const SizedBox(height: TokensDimensoes.space8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(TokensDimensoes.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('EPIs sem projeção calculada', style: textos.titleSmall),
                const SizedBox(height: TokensDimensoes.space8),
                for (final pendencia in resultado.pendencias)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: TokensDimensoes.space8,
                    ),
                    child: Text(
                      '• ${pendencia.nomeEpi}: ${pendencia.motivo}',
                      style: textos.bodyMedium,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
