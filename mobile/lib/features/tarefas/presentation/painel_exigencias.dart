// Exigências da atividade (US06, critério 4): EPIs obrigatórios e capacitações normativas, para o
// Supervisor conferir antes de alocar.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/estados.dart';
import '../data/tarefa.dart';
import '../data/tarefas_api.dart';
import 'componentes_tarefa.dart';

class PainelExigencias extends ConsumerWidget {
  const PainelExigencias({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Exigências da atividade',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        ref
            .watch(exigenciasProvider(id))
            .when(
              skipLoadingOnReload: true,
              skipLoadingOnRefresh: true,
              loading: () => const EstadoCarregando(
                texto: 'Consultando exigências registradas...',
              ),
              error: (erro, _) => Aviso(
                tom: TomAviso.perigo,
                anunciar: true,
                titulo: 'Não foi possível carregar as exigências.',
                mensagem: descreverFalhaDeConsultaTarefa(erro),
                rotuloAcao: 'Tentar novamente',
                aoAgir: () => ref.invalidate(exigenciasProvider(id)),
              ),
              data: (consultado) => _ListasDeExigencias(consultado.dados),
            ),
      ],
    );
  }
}

class _ListasDeExigencias extends StatelessWidget {
  const _ListasDeExigencias(this.exigencias);

  final ExigenciasTarefa exigencias;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ListaComMarcadores(
          titulo: 'EPIs obrigatórios',
          vazio: 'Nenhum EPI vinculado.',
          itens: [
            for (final epi in exigencias.episObrigatorios)
              epi.numeroCa == null
                  ? epi.nome
                  : '${epi.nome} (CA ${epi.numeroCa})',
          ],
        ),
        const SizedBox(height: TokensDimensoes.space12),
        _ListaComMarcadores(
          titulo: 'Capacitações exigidas',
          vazio: 'Nenhuma capacitação exigida.',
          itens: [
            for (final capacitacao in exigencias.capacitacoes)
              '${capacitacao.nome} (${capacitacao.tipo.rotulo})',
          ],
        ),
      ],
    );
  }
}

class _ListaComMarcadores extends StatelessWidget {
  const _ListaComMarcadores({
    required this.titulo,
    required this.vazio,
    required this.itens,
  });

  final String titulo;
  final String vazio;
  final List<String> itens;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: textos.titleSmall),
        if (itens.isEmpty)
          Text(
            vazio,
            style: textos.bodyMedium?.copyWith(
              color: context.cores.textoSecundario,
            ),
          )
        else
          for (final item in itens) Text('• $item'),
      ],
    );
  }
}
