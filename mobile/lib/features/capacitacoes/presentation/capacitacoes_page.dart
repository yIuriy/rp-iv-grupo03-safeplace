// Tela `/capacitacoes` (RF10, UC02, US10): Gestor de Segurança e Supervisor consultam a situação
// das certificações por colaborador e os alertas de vencimento; tocar num colaborador abre o
// detalhe com a aptidão para tarefas. Só o Gestor registra certificações, treinamentos e
// exigências (matriz do backend). Sem conexão, mostra a cópia local da conta e desabilita os
// cadastros (RNF08).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/estados.dart';
import '../../../shared/widgets/seletor_com_busca.dart' show normalizarBusca;
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import 'alertas_painel.dart';
import 'componentes_capacitacao.dart';
import 'novo_registro.dart';

/// Colaboradores cujo nome contém o [termo], ignorando maiúsculas e acentos (como o web).
List<ResumoColaborador> filtrarColaboradores(
  List<ResumoColaborador> colaboradores,
  String termo,
) {
  final busca = normalizarBusca(termo);
  if (busca.isEmpty) return colaboradores;
  return colaboradores
      .where((c) => normalizarBusca(c.colaboradorNome).contains(busca))
      .toList();
}

/// Itens do aviso de alertas exibido ao abrir a tela (UC02, regra 1): o sistema alerta sem que a
/// pessoa precise procurar.
List<String> itensDoResumoDeAlertas(AlertasCapacitacao alertas) {
  final dias = alertas.diasAntecedenciaAlerta;
  return [
    if (alertas.vencidas.isNotEmpty)
      plural(
        alertas.vencidas.length,
        'certificação vencida',
        'certificações vencidas',
      ),
    if (alertas.proximasDoVencimento.isNotEmpty)
      '${plural(alertas.proximasDoVencimento.length, 'certificação vence', 'certificações vencem')} em até $dias dias',
    if (alertas.pendencias.isNotEmpty)
      plural(
        alertas.pendencias.length,
        'colaborador sem certificações',
        'colaboradores sem certificações',
      ),
    if (alertas.treinamentosVencidos.isNotEmpty)
      plural(
        alertas.treinamentosVencidos.length,
        'treinamento vencido',
        'treinamentos vencidos',
      ),
    if (alertas.treinamentosProximosDoVencimento.isNotEmpty)
      '${plural(alertas.treinamentosProximosDoVencimento.length, 'treinamento vence', 'treinamentos vencem')} em até $dias dias',
  ];
}

class CapacitacoesPage extends StatelessWidget {
  const CapacitacoesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: const TabBar(
              tabs: [
                Tab(text: 'Colaboradores'),
                Tab(text: 'Alertas de vencimento'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [ColaboradoresCapacitacaoPainel(), AlertasPainel()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista do UC02 (passo 2) com o filtro por situação, aplicado pelo servidor, e a busca local por
/// nome. Quem não tem certificação aparece com essa ausência informada (cenário III).
class ColaboradoresCapacitacaoPainel extends ConsumerStatefulWidget {
  const ColaboradoresCapacitacaoPainel({super.key});

  @override
  ConsumerState<ColaboradoresCapacitacaoPainel> createState() =>
      _ColaboradoresCapacitacaoPainelState();
}

class _ColaboradoresCapacitacaoPainelState
    extends ConsumerState<ColaboradoresCapacitacaoPainel> {
  final _busca = TextEditingController();
  String _termo = '';
  SituacaoCertificacao? _situacao;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  void _limpar() {
    _busca.clear();
    setState(() {
      _termo = '';
      _situacao = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = capacitacoesColaboradoresProvider(_situacao);
    final consulta = ref.watch(provider);
    final somenteLeitura = consulta.value?.somenteLeitura ?? false;
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;
    final alertas = ref.watch(alertasCapacitacaoProvider).value?.dados;
    final dias =
        alertas?.diasAntecedenciaAlerta ??
        AlertasCapacitacao.diasAntecedenciaPadrao;
    final secundario = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.cores.textoSecundario);
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(alertasCapacitacaoProvider);
        return ref.refresh(provider.future).then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Text(
            gestor
                ? 'Consulte as certificações e os treinamentos dos colaboradores e registre novas capacitações e exigências.'
                : 'Consulte as certificações e os treinamentos dos colaboradores, os vencimentos e os impedimentos para tarefas.',
            style: secundario,
          ),
          if (gestor) ...[
            const SizedBox(height: TokensDimensoes.space12),
            FilledButton.icon(
              // Cadastro precisa do servidor: sem conexão, fica desabilitado (RNF08).
              onPressed: somenteLeitura
                  ? null
                  : () => escolherNovoRegistro(context),
              icon: const Icon(Icons.add),
              label: const Text('Novo registro'),
            ),
            if (somenteLeitura) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Text(textoCadastrosOffline, style: secundario),
            ],
          ],
          if (alertas != null && alertas.total > 0) ...[
            const SizedBox(height: TokensDimensoes.space16),
            Aviso(
              tom: alertas.temVencidos ? TomAviso.perigo : TomAviso.alerta,
              titulo: 'Alertas de capacitação',
              mensagem: itensComMarcador(itensDoResumoDeAlertas(alertas)),
              rotuloAcao: 'Ver alertas',
              aoAgir: () => DefaultTabController.of(context).animateTo(1),
            ),
          ],
          const SizedBox(height: TokensDimensoes.space16),
          CampoTexto(
            rotulo: 'Buscar colaborador',
            controlador: _busca,
            dica: 'Parte do nome',
            acaoTeclado: TextInputAction.search,
            aoMudar: (valor) => setState(() => _termo = valor),
          ),
          const SizedBox(height: TokensDimensoes.space12),
          _FiltroDeSituacao(
            situacao: _situacao,
            dias: dias,
            aoMudar: (situacao) => setState(() => _situacao = situacao),
          ),
          const SizedBox(height: TokensDimensoes.space8),
          Text(
            'A situação de cada colaborador é a da certificação mais crítica.',
            style: secundario,
          ),
          const SizedBox(height: TokensDimensoes.space16),
          ConteudoComCache<List<ResumoColaborador>>(
            valor: consulta,
            carregando: 'Carregando colaboradores...',
            falha:
                'Não foi possível carregar as capacitações dos colaboradores.',
            descreverFalha: descreverFalhaDeConsultaCapacitacao,
            aoTentarDeNovo: () => ref.invalidate(provider),
            construir: (colaboradores, _) => _ListaDeColaboradores(
              visiveis: filtrarColaboradores(colaboradores, _termo),
              vazioDoServidor: colaboradores.isEmpty,
              situacao: _situacao,
              aoLimpar: _limpar,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Todas" e as três situações, uma de cada vez.
class _FiltroDeSituacao extends StatelessWidget {
  const _FiltroDeSituacao({
    required this.situacao,
    required this.dias,
    required this.aoMudar,
  });

  final SituacaoCertificacao? situacao;
  final int dias;
  final ValueChanged<SituacaoCertificacao?> aoMudar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Situação das certificações',
      child: Wrap(
        spacing: TokensDimensoes.space8,
        runSpacing: TokensDimensoes.space4,
        children: [
          ChoiceChip(
            label: const Text('Todas'),
            selected: situacao == null,
            onSelected: (_) => aoMudar(null),
          ),
          for (final opcao in SituacaoCertificacao.values)
            ChoiceChip(
              label: Text(rotuloDoFiltro(opcao, dias)),
              selected: situacao == opcao,
              onSelected: (_) => aoMudar(opcao),
            ),
        ],
      ),
    );
  }
}

class _ListaDeColaboradores extends StatelessWidget {
  const _ListaDeColaboradores({
    required this.visiveis,
    required this.vazioDoServidor,
    required this.situacao,
    required this.aoLimpar,
  });

  final List<ResumoColaborador> visiveis;
  final bool vazioDoServidor;
  final SituacaoCertificacao? situacao;
  final VoidCallback aoLimpar;

  @override
  Widget build(BuildContext context) {
    if (visiveis.isEmpty) {
      final situacao = this.situacao;
      if (vazioDoServidor && situacao == null) {
        return const EstadoVazio(
          icone: Icons.school_outlined,
          titulo: 'Nenhum colaborador cadastrado',
          descricao: 'Os colaboradores cadastrados em Usuários aparecerão aqui com a situação das capacitações.',
        );
      }
      return EstadoVazio(
        titulo: vazioDoServidor && situacao != null
            ? 'Nenhum colaborador na situação "${situacao.rotulo}"'
            : 'Nenhum colaborador encontrado',
        descricao: 'Ajuste a busca ou escolha outra situação.',
        rotuloAcao: 'Limpar filtros',
        aoAgir: aoLimpar,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          plural(visiveis.length, 'colaborador', 'colaboradores'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: TokensDimensoes.space8),
        for (final colaborador in visiveis) ...[
          CartaoCapacitacao(
            titulo: colaborador.colaboradorNome,
            etiqueta: EtiquetaSituacao.certificacao(
              colaborador.situacaoCertificacoes,
            ),
            linhas: [
              '${plural(colaborador.totalCertificacoes, 'certificação', 'certificações')} · '
                  '${plural(colaborador.totalTreinamentos, 'treinamento', 'treinamentos')}',
              if (colaborador.pendenteIntegracaoAdmissional)
                'Pendência de integração e treinamentos admissionais',
            ],
            rotuloAcao:
                'Consultar capacitações de ${colaborador.colaboradorNome}',
            aoTocar: colaborador.colaboradorId == null
                ? null
                : () =>
                      context.go('/capacitacoes/${colaborador.colaboradorId}'),
          ),
          const SizedBox(height: TokensDimensoes.space12),
        ],
      ],
    );
  }
}
