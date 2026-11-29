// Tela `/areas-risco` (RF05, UC03, #323): abas de áreas de risco e setores físicos com busca,
// filtro por `nivelPerigo` no servidor e cache offline somente leitura por conta (RNF08).
// Gestor de Segurança mantém os cadastros; Supervisor apenas consulta áreas e setores.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/estados.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import 'componentes_area_risco.dart';
import 'formulario_area_risco_page.dart';
import 'inspecoes_painel.dart';
import 'setores_painel.dart';

/// Filtra áreas localmente por código, nome, descrição, limites ou agentes de risco.
List<AreaRisco> filtrarAreasRisco(List<AreaRisco> areas, String termo) {
  final busca = termo.trim().toLowerCase();
  if (busca.isEmpty) return areas;
  return areas.where((area) {
    final texto = [
      area.codigo ?? '',
      area.nome,
      area.descricao ?? '',
      area.limites ?? '',
      area.agentesRisco.join(' '),
    ].join(' ').toLowerCase();
    return texto.contains(busca);
  }).toList();
}

class AreasRiscoPage extends ConsumerWidget {
  const AreasRiscoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessao = ref.watch(controladorSessaoProvider).value?.sessao;
    if (sessao == null) return const SizedBox.shrink();

    final gestor = sessao.ehGestor;

    return DefaultTabController(
      key: ValueKey(gestor),
      length: gestor ? 3 : 2,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              tabs: [
                const Tab(text: 'Áreas de risco'),
                const Tab(text: 'Setores físicos'),
                if (gestor) const Tab(text: 'Inspeções'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                const _PainelAreasRisco(),
                const SetoresPainel(),
                if (gestor) const InspecoesPainel(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PainelAreasRisco extends ConsumerStatefulWidget {
  const _PainelAreasRisco();

  @override
  ConsumerState<_PainelAreasRisco> createState() => _PainelAreasRiscoState();
}

class _PainelAreasRiscoState extends ConsumerState<_PainelAreasRisco> {
  final _busca = TextEditingController();
  String _termo = '';
  NivelPerigo? _nivel;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  void _limparFiltros() {
    _busca.clear();
    setState(() {
      _termo = '';
      _nivel = null;
    });
  }

  Future<void> _cadastrarArea() async {
    final salva = await abrirFormularioAreaRisco(context);
    if (salva == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagemAoSalvarAreaRisco(salva, editando: false)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = areasRiscoPorNivelProvider(_nivel);
    final consulta = ref.watch(provider);
    final somenteLeitura = consulta.value?.somenteLeitura ?? false;
    final setores = {
      for (final setor
          in ref.watch(setoresProvider).value?.dados ?? const <Setor>[])
        if (setor.id != null) setor.id!: setor,
    };
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;
    final secundario = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: context.cores.textoSecundario);

    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(setoresProvider);
        return ref.refresh(provider.future).then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Text(
            gestor
                ? 'Consulte, cadastre e gerencie as áreas de risco, agentes mapeados e os EPIs obrigatórios para acesso.'
                : 'Consulte o mapa de riscos, agentes mapeados e as diretrizes de proteção para acesso aos setores.',
            style: secundario,
          ),
          if (gestor) ...[
            const SizedBox(height: TokensDimensoes.space12),
            FilledButton.icon(
              // Escrita exige servidor: desabilitada offline (RNF08).
              onPressed: somenteLeitura ? null : _cadastrarArea,
              icon: const Icon(Icons.add),
              label: const Text('Cadastrar área'),
            ),
            if (somenteLeitura) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Text(
                'Cadastros e alterações voltam quando a conexão voltar.',
                style: secundario,
              ),
            ],
          ],
          const SizedBox(height: TokensDimensoes.space16),
          CampoTexto(
            rotulo: 'Buscar área',
            controlador: _busca,
            dica: 'Código, nome, agente ou demarcação',
            acaoTeclado: TextInputAction.search,
            aoMudar: (valor) => setState(() => _termo = valor),
          ),
          const SizedBox(height: TokensDimensoes.space12),
          _FiltroNivelPerigo(
            nivel: _nivel,
            aoMudar: (nivel) => setState(() => _nivel = nivel),
          ),
          const SizedBox(height: TokensDimensoes.space16),
          ConteudoComCache<List<AreaRisco>>(
            valor: consulta,
            carregando: 'Carregando áreas de risco...',
            falha: 'Não foi possível carregar as áreas de risco.',
            descreverFalha: descreverFalhaDeConsultaAreaRisco,
            aoTentarDeNovo: () => ref.invalidate(provider),
            construir: (areas, _) => _ListaAreasRisco(
              visiveis: filtrarAreasRisco(areas, _termo),
              setores: setores,
              filtrada: _nivel != null || _termo.trim().isNotEmpty,
              aoLimpar: _limparFiltros,
            ),
          ),
        ],
      ),
    );
  }
}

class _FiltroNivelPerigo extends StatelessWidget {
  const _FiltroNivelPerigo({required this.nivel, required this.aoMudar});

  final NivelPerigo? nivel;
  final ValueChanged<NivelPerigo?> aoMudar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Grau de perigo',
      child: Wrap(
        spacing: TokensDimensoes.space8,
        runSpacing: TokensDimensoes.space4,
        children: [
          ChoiceChip(
            label: const Text('Todos os graus'),
            selected: nivel == null,
            onSelected: (_) => aoMudar(null),
          ),
          for (final opcao in NivelPerigo.values)
            ChoiceChip(
              label: Text(opcao.rotulo),
              selected: nivel == opcao,
              onSelected: (_) => aoMudar(opcao),
            ),
        ],
      ),
    );
  }
}

class _ListaAreasRisco extends StatelessWidget {
  const _ListaAreasRisco({
    required this.visiveis,
    required this.setores,
    required this.filtrada,
    required this.aoLimpar,
  });

  final List<AreaRisco> visiveis;
  final Map<int, Setor> setores;
  final bool filtrada;
  final VoidCallback aoLimpar;

  @override
  Widget build(BuildContext context) {
    if (visiveis.isEmpty) {
      if (!filtrada) {
        return const EstadoVazio(
          icone: Icons.place_outlined,
          titulo: 'Nenhuma área de risco cadastrada',
          descricao: 'As áreas de risco cadastradas aparecerão aqui.',
        );
      }
      return EstadoVazio(
        titulo: 'Nenhuma área encontrada',
        descricao:
            'Ajuste o termo de busca ou selecione outro grau de perigo.',
        rotuloAcao: 'Limpar filtros',
        aoAgir: aoLimpar,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          visiveis.length == 1
              ? '1 área encontrada'
              : '${visiveis.length} áreas encontradas',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: TokensDimensoes.space8),
        for (final area in visiveis) ...[
          CartaoAreaRisco(
            area: area,
            setor: area.setorId == null ? null : setores[area.setorId],
            aoTocar: area.id == null
                ? null
                : () => context.go('/areas-risco/${area.id}'),
          ),
          const SizedBox(height: TokensDimensoes.space12),
        ],
      ],
    );
  }
}
