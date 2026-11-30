// Ações do detalhe da tarefa por perfil, conforme a matriz do backend (RNF03): Gestor e Supervisor
// alocam; só o Gestor classifica, vincula EPIs e edita. Sem conexão, os botões ficam desabilitados
// com o motivo (RNF08).

import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../data/tarefa.dart';
import 'formulario_alocacao_page.dart';
import 'formulario_classificacao_page.dart';
import 'formulario_epis_tarefa_page.dart';
import 'formulario_tarefa_page.dart';

class AcoesTarefa extends StatelessWidget {
  const AcoesTarefa({
    super.key,
    required this.tarefa,
    required this.gestor,
    required this.somenteLeitura,
  });

  final Tarefa tarefa;
  final bool gestor;
  final bool somenteLeitura;

  /// Abre o formulário e, se ele devolver o registro salvo, avisa com a mensagem correspondente.
  Future<void> _executar<T>(
    BuildContext context,
    Future<T?> Function() abrir,
    String Function(T salvo) mensagem,
  ) async {
    final salvo = await abrir();
    if (salvo == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem(salvo))));
  }

  @override
  Widget build(BuildContext context) {
    final bloqueado = somenteLeitura || tarefa.id == null;
    VoidCallback? acao<T>(
      Future<T?> Function() abrir,
      String Function(T salvo) mensagem,
    ) => bloqueado ? null : () => _executar(context, abrir, mensagem);

    return Padding(
      padding: const EdgeInsets.only(top: TokensDimensoes.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TokensDimensoes.space8,
        children: [
          FilledButton.icon(
            onPressed: acao(
              () => abrirFormularioAlocacao(context, tarefa: tarefa),
              mensagemDeAlocacao,
            ),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Alocar colaborador'),
          ),
          if (gestor) ...[
            OutlinedButton.icon(
              onPressed: acao(
                () => abrirFormularioClassificacao(context, tarefa: tarefa),
                mensagemDeClassificacao,
              ),
              icon: const Icon(Icons.rule),
              label: Text(
                tarefa.classificada ? 'Reavaliar risco' : 'Classificar',
              ),
            ),
            OutlinedButton.icon(
              onPressed: acao(
                () => abrirFormularioEpisTarefa(context, tarefa: tarefa),
                mensagemDeVinculoEpis,
              ),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Vincular EPIs'),
            ),
            OutlinedButton.icon(
              onPressed: acao(
                () => abrirFormularioTarefa(context, tarefa: tarefa),
                (Tarefa salva) => mensagemAoSalvarTarefa(salva, editando: true),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar tarefa'),
            ),
          ],
          if (somenteLeitura)
            Text(
              'Cadastros e alterações voltam quando a conexão voltar.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.cores.textoSecundario),
            ),
        ],
      ),
    );
  }
}
