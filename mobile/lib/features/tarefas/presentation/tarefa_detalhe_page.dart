// Tela `/tarefas/{id}` (UC11): compõe cabeçalho, ações por perfil, exigências, alocações e, para o
// Gestor, histórico. Gestor e Supervisor consultam. Com o servidor fora do ar, mostra a cópia local
// com um único aviso de modo offline, no topo (RNF08). A seta de voltar fica na barra da casca (#335).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/estados.dart';
import '../data/tarefa.dart';
import '../data/tarefas_api.dart';
import 'acoes_tarefa.dart';
import 'cabecalho_tarefa.dart';
import 'componentes_tarefa.dart';
import 'painel_exigencias.dart';
import 'secoes_tarefa.dart';

class TarefaDetalhePage extends ConsumerWidget {
  const TarefaDetalhePage({super.key, required this.id});

  /// Nulo quando o endereço não traz um número (`/tarefas/abc`).
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    final lista = ListView(
      padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
      children: [
        if (id == null)
          const EstadoVazio(
            titulo: 'Tarefa não encontrada',
            descricao: 'O endereço não indica uma tarefa. Volte para a lista e escolha um item.',
          )
        else
          _ConteudoDaTarefa(id: id),
      ],
    );
    if (id == null) return lista;
    return RefreshIndicator(
      onRefresh: () {
        // As seções buscam de novo sozinhas; a espera é só pela tarefa.
        ref.invalidate(historicoTarefaProvider(id));
        ref.invalidate(alocacoesProvider(id));
        ref.invalidate(exigenciasProvider(id));
        return ref
            .refresh(tarefaProvider(id).future)
            .then((_) {}, onError: (_) {});
      },
      child: lista,
    );
  }
}

class _ConteudoDaTarefa extends ConsumerWidget {
  const _ConteudoDaTarefa({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;
    return ConteudoComCache<Tarefa>(
      valor: ref.watch(tarefaProvider(id)),
      carregando: 'Carregando tarefa...',
      falha: 'Não foi possível carregar a tarefa.',
      descreverFalha: descreverFalhaDeConsultaTarefa,
      aoTentarDeNovo: () => ref.invalidate(tarefaProvider(id)),
      construir: (tarefa, somenteLeitura) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TokensDimensoes.space24,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CabecalhoTarefa(tarefa: tarefa),
              AcoesTarefa(
                tarefa: tarefa,
                gestor: gestor,
                somenteLeitura: somenteLeitura,
              ),
            ],
          ),
          PainelExigencias(id: id),
          SecaoAlocacoes(id: id),
          if (gestor) SecaoHistorico(id: id),
        ],
      ),
    );
  }
}
