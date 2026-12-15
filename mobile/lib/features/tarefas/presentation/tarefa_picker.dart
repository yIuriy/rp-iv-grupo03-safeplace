// Escolha de uma tarefa nos formulários dos outros módulos (#325): exigências de capacitação e
// consulta de aptidão. Usa o `SeletorComBusca` sobre `GET /api/tarefas`, com a cópia offline da
// conta, como o `EpiPicker` e o `ColaboradorPicker`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/seletor_com_busca.dart';
import '../data/tarefa.dart';
import '../data/tarefas_api.dart';

/// Campo de escolha de tarefa que participa do `Form` como qualquer outro.
///
/// A busca confere a descrição e o grau de perigo, ignorando maiúsculas e acentos. Tarefas sem `id`
/// nunca aparecem, porque não há como vinculá-las.
///
/// ```dart
/// TarefaPicker(
///   tarefaId: _tarefaId,               // seleção inicial, por id (opcional)
///   obrigatorio: true,                 // "Escolha a tarefa." no validate() do Form
///   aoMudar: (tarefa) => setState(() => _tarefaId = tarefa?.id),
/// )
/// ```
class TarefaPicker extends ConsumerWidget {
  const TarefaPicker({
    super.key,
    required this.aoMudar,
    this.tarefaId,
    this.rotulo = 'Tarefa',
    this.ajuda,
    this.obrigatorio = false,
    this.validador,
    this.habilitado = true,
  });

  final ValueChanged<Tarefa?> aoMudar;

  /// Tarefa já escolhida, por id.
  final int? tarefaId;
  final String rotulo;
  final String? ajuda;

  /// Sem [validador], recusa a falta de escolha com [mensagemObrigatorio].
  final bool obrigatorio;
  final FormFieldValidator<Tarefa>? validador;
  final bool habilitado;

  static const mensagemObrigatorio = 'Escolha a tarefa.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consulta = tarefasProvider(null);
    final valor = ref.watch(consulta);
    final consultado = valor.value;
    final opcoes = [
      for (final tarefa in consultado?.dados ?? const <Tarefa>[])
        if (tarefa.id != null) tarefa,
    ];
    Tarefa? inicial;
    for (final opcao in opcoes) {
      if (opcao.id == tarefaId) inicial = opcao;
    }
    final falhou = valor.hasError && !valor.hasValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeletorComBusca<Tarefa>(
          // O FormField só lê o valor inicial ao nascer: recria quando a lista chega ou quando a
          // escolha muda por fora.
          key: ValueKey((valor.hasValue, tarefaId)),
          rotulo: rotulo,
          rotuloBusca: 'Buscar pela descrição',
          opcoes: opcoes,
          valor: inicial,
          descrever: (tarefa) => tarefa.descricao,
          detalhar: detalharTarefa,
          aoMudar: aoMudar,
          validator:
              validador ??
              (obrigatorio
                  ? (escolhida) =>
                        escolhida == null ? mensagemObrigatorio : null
                  : null),
          habilitado: habilitado,
          carregando: valor.isLoading && !valor.hasValue,
          falha: falhou ? 'Não foi possível carregar as tarefas.' : null,
          ajuda: consultado != null && consultado.somenteLeitura
              ? 'Lista salva no aparelho: pode não ter as tarefas mais recentes.'
              : ajuda,
        ),
        if (falhou)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: TokensDimensoes.space4),
              child: TextButton(
                onPressed: () => ref.invalidate(consulta),
                child: const Text('Tentar novamente'),
              ),
            ),
          ),
      ],
    );
  }
}

/// Linha de apoio de cada opção: o grau de perigo, ou a falta dele.
String detalharTarefa(Tarefa tarefa) =>
    'Grau ${tarefa.nivelPerigo?.rotulo ?? 'não classificado'}';
