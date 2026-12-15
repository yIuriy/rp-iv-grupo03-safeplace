// Cabeçalho do detalhe da tarefa: descrição, grau e dados com a área de risco e os setores pelo nome
// (catálogo da #318).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../areas_risco/data/area_risco.dart';
import '../../areas_risco/data/areas_risco_api.dart';
import '../data/tarefa.dart';
import 'componentes_tarefa.dart';

/// Rótulo e valor dos dados da tarefa. Área e setores aparecem pelo nome quando o catálogo já
/// chegou, e pelo número enquanto isso.
List<(String, String)> dadosDaTarefa(
  Tarefa tarefa, {
  List<AreaRisco> areas = const [],
  List<Setor> setores = const [],
}) {
  String area(int id) {
    for (final a in areas) {
      if (a.id != id) continue;
      return a.codigo == null ? a.nome : '${a.codigo} · ${a.nome}';
    }
    return 'Área nº $id';
  }

  String setor(int id) {
    for (final s in setores) {
      if (s.id == id) return s.descricaoCurta;
    }
    return 'Setor nº $id';
  }

  final areaId = tarefa.areaRiscoId;
  return [
    ('Última avaliação', descreverAvaliacao(tarefa)),
    (
      'Área de risco',
      areaId == null ? 'Sem área de risco específica' : area(areaId),
    ),
    (
      'Setores',
      tarefa.setoresIds.isEmpty
          ? 'Nenhum setor vinculado'
          : tarefa.setoresIds.map(setor).join(', '),
    ),
  ];
}

class CabecalhoTarefa extends ConsumerWidget {
  const CabecalhoTarefa({super.key, required this.tarefa});

  final Tarefa tarefa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final dados = dadosDaTarefa(
      tarefa,
      areas: ref.watch(areasRiscoProvider).value?.dados ?? const [],
      setores: ref.watch(setoresProvider).value?.dados ?? const [],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(tarefa.descricao, style: textos.headlineSmall),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        EtiquetaNivelPerigo(nivel: tarefa.nivelPerigo),
        for (final (nome, valor) in dados) _Dado(nome: nome, valor: valor),
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado({required this.nome, required this.valor});

  final String nome;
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
              nome,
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
