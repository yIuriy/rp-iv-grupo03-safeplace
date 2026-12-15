// Seções em lista do detalhe da tarefa: alocações e histórico.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/estados.dart';
import '../data/alocacao.dart';
import '../data/tarefa.dart';
import '../data/tarefas_api.dart';
import 'componentes_tarefa.dart';

String rotuloDaOperacao(String? tipo) => switch (tipo) {
  'CADASTRO' => 'Cadastro',
  'ALTERACAO' => 'Alteração',
  'REMOCAO' => 'Remoção',
  _ => 'Operação registrada',
};

class SecaoAlocacoes extends ConsumerWidget {
  const SecaoAlocacoes({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SecaoDeLista<AlocacaoTarefa>(
      titulo: 'Alocações',
      falha: 'Não foi possível carregar as alocações.',
      valor: ref.watch(alocacoesProvider(id)),
      aoTentarDeNovo: () => ref.invalidate(alocacoesProvider(id)),
      vazio: const EstadoVazio(
        icone: Icons.group_outlined,
        titulo: 'Nenhuma alocação registrada',
        descricao: 'Os colaboradores alocados nesta tarefa aparecerão aqui.',
      ),
      item: (alocacao) => ItemDeSecao(
        quando: alocacao.dataAlocacao,
        titulo: alocacao.colaboradorNome,
        linhas: [
          'Alocado por ${alocacao.responsavelNome ?? 'responsável não registrado'}',
          ?alocacao.observacao,
        ],
      ),
    );
  }
}

/// Só o Gestor: o backend recusa o histórico ao Supervisor (403).
class SecaoHistorico extends ConsumerWidget {
  const SecaoHistorico({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SecaoDeLista<RegistroHistorico>(
      titulo: 'Histórico da tarefa',
      falha: 'Não foi possível carregar o histórico.',
      valor: ref.watch(historicoTarefaProvider(id)),
      aoTentarDeNovo: () => ref.invalidate(historicoTarefaProvider(id)),
      vazio: const EstadoVazio(
        icone: Icons.history,
        titulo: 'Sem registros',
        descricao: 'O cadastro e cada classificação aparecerão aqui, do mais recente ao mais antigo.',
      ),
      item: (registro) => ItemDeSecao(
        quando: registro.dataHora,
        titulo: rotuloDaOperacao(registro.tipoOperacao),
        linhas: [
          ?registro.descricao,
          'Por ${registro.responsavel ?? 'responsável não registrado'}',
        ],
      ),
    );
  }
}
