// Aba "Setores físicos" de `/areas-risco` (RF05, UC03, #323): lista setores com grau de perigo e
// quantidade de áreas vinculadas, com cache offline por conta (RNF08). Gestor cadastra e edita;
// Supervisor apenas consulta.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/estados.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import 'componentes_area_risco.dart';
import 'formulario_setor_page.dart';

/// Quantas áreas de risco apontam para [setor]. Sem a lista de áreas carregada, devolve
/// "Indisponível" em vez de mostrar zero.
String descreverAreasVinculadas(Setor setor, List<AreaRisco>? areas) {
  if (areas == null || setor.id == null) return 'Indisponível';
  final total = areas.where((area) => area.setorId == setor.id).length;
  return total == 1 ? '1 área' : '$total áreas';
}

class SetoresPainel extends ConsumerWidget {
  const SetoresPainel({super.key});

  Future<void> _abrirFormulario(BuildContext context, {Setor? setor}) async {
    final salvo = await abrirFormularioSetor(context, setor: setor);
    if (salvo == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagemAoSalvarSetor(salvo, editando: setor != null)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consultaSetores = ref.watch(setoresProvider);
    final areas = ref.watch(areasRiscoProvider).value?.dados;
    final somenteLeitura = consultaSetores.value?.somenteLeitura ?? false;
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;
    final secundario = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: context.cores.textoSecundario);

    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(areasRiscoProvider);
        return ref
            .refresh(setoresProvider.future)
            .then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Text(
            'Setores físicos agrupam as áreas de risco da planta. O grau de perigo do setor também orienta a projeção de substituição de EPIs.',
            style: secundario,
          ),
          if (gestor) ...[
            const SizedBox(height: TokensDimensoes.space12),
            FilledButton.icon(
              onPressed: somenteLeitura ? null : () => _abrirFormulario(context),
              icon: const Icon(Icons.add),
              label: const Text('Cadastrar setor'),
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
          ConteudoComCache<List<Setor>>(
            valor: consultaSetores,
            carregando: 'Carregando setores...',
            falha: 'Não foi possível carregar os setores.',
            descreverFalha: descreverFalhaDeConsultaAreaRisco,
            aoTentarDeNovo: () => ref.invalidate(setoresProvider),
            construir: (setores, offline) {
              if (setores.isEmpty) {
                return EstadoVazio(
                  icone: Icons.domain_outlined,
                  titulo: 'Nenhum setor cadastrado',
                  descricao: gestor
                      ? 'Cadastre o primeiro setor para vincular as áreas de risco à planta.'
                      : 'O Gestor de Segurança ainda não cadastrou setores físicos.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    setores.length == 1
                        ? '1 setor cadastrado'
                        : '${setores.length} setores cadastrados',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: TokensDimensoes.space8),
                  for (final setor in setores) ...[
                    _CartaoSetor(
                      setor: setor,
                      areasVinculadas: descreverAreasVinculadas(setor, areas),
                      aoEditar: gestor && setor.id != null && !offline
                          ? () => _abrirFormulario(context, setor: setor)
                          : null,
                      mostrarBotaoEditar: gestor && setor.id != null,
                    ),
                    const SizedBox(height: TokensDimensoes.space12),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CartaoSetor extends StatelessWidget {
  const _CartaoSetor({
    required this.setor,
    required this.areasVinculadas,
    required this.mostrarBotaoEditar,
    this.aoEditar,
  });

  final Setor setor;
  final String areasVinculadas;
  final bool mostrarBotaoEditar;
  final VoidCallback? aoEditar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final secundario = textos.bodyMedium?.copyWith(
      color: context.cores.textoSecundario,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(TokensDimensoes.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(setor.nome, style: textos.titleMedium),
            ),
            const SizedBox(height: TokensDimensoes.space8),
            EtiquetaNivelPerigoArea(nivel: setor.status),
            const SizedBox(height: TokensDimensoes.space8),
            Text(
              'Localização: ${setor.localizacao ?? 'Não informada'}',
              style: secundario,
            ),
            const SizedBox(height: TokensDimensoes.space4),
            Text('Áreas vinculadas: $areasVinculadas', style: secundario),
            const SizedBox(height: TokensDimensoes.space4),
            Text(setor.descricao ?? 'Sem descrição', style: secundario),
            if (mostrarBotaoEditar) ...[
              const SizedBox(height: TokensDimensoes.space12),
              OutlinedButton.icon(
                onPressed: aoEditar,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
