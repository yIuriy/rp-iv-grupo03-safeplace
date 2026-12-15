import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/cpf.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/seletor_multiplo_com_busca.dart';
import '../data/usuario.dart';
import '../data/usuarios_api.dart';

/// Escolha de vários colaboradores de uma vez (#325), como os que realizaram um treinamento. É o
/// par do [ColaboradorPicker]: mesma lista (`GET /api/usuarios/colaboradores`, com a cópia offline
/// da conta), mesma busca por nome ou CPF e as mesmas regras de cadastros ativos.
///
/// ```dart
/// ColaboradorPickerMultiplo(
///   colaboradoresIds: _ids,                    // seleção inicial (opcional)
///   minimo: 1,                                 // "Selecione ao menos um colaborador." no validate()
///   aoMudar: (lista) => setState(() => _ids = [for (final c in lista) c.id!]),
/// )
/// ```
class ColaboradorPickerMultiplo extends ConsumerWidget {
  const ColaboradorPickerMultiplo({
    super.key,
    required this.aoMudar,
    this.colaboradoresIds = const [],
    this.rotulo = 'Colaboradores',
    this.ajuda,
    this.minimo = 0,
    this.validador,
    this.somenteAtivos = true,
    this.habilitado = true,
  });

  final ValueChanged<List<Usuario>> aoMudar;

  /// Colaboradores já escolhidos, por id.
  final List<int> colaboradoresIds;
  final String rotulo;
  final String? ajuda;

  /// Sem [validador], recusa menos que [minimo] escolhidos com [mensagemMinimo].
  final int minimo;
  final FormFieldValidator<List<Usuario>>? validador;
  final bool somenteAtivos;
  final bool habilitado;

  static const mensagemMinimo = 'Selecione ao menos um colaborador.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consulta = colaboradoresProvider(FiltroColaboradores.nenhum);
    final valor = ref.watch(consulta);
    final consultado = valor.value;
    final opcoes = [
      for (final colaborador in consultado?.dados ?? const <Usuario>[])
        if (colaborador.id != null &&
            (!somenteAtivos ||
                colaborador.ativo ||
                colaboradoresIds.contains(colaborador.id)))
          colaborador,
    ];
    final iniciais = [
      for (final opcao in opcoes)
        if (colaboradoresIds.contains(opcao.id)) opcao,
    ];
    final falhou = valor.hasError && !valor.hasValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeletorMultiploComBusca<Usuario>(
          // O FormField só lê o valor inicial ao nascer: recria quando a lista chega ou quando a
          // escolha muda por fora.
          key: ValueKey((valor.hasValue, Object.hashAll(colaboradoresIds))),
          rotulo: rotulo,
          rotuloBusca: 'Buscar por nome ou CPF',
          opcoes: opcoes,
          valor: iniciais,
          descrever: (colaborador) => colaborador.nome,
          identificar: (colaborador) => colaborador.id!,
          detalhar: _detalhar,
          termosDeBusca: (colaborador) => colaborador.cpf == null
              ? ''
              : '${colaborador.cpf} ${mascararCpf(colaborador.cpf!)}',
          aoMudar: aoMudar,
          validator:
              validador ??
              (minimo > 0
                  ? (escolhidos) => (escolhidos?.length ?? 0) < minimo
                        ? mensagemMinimo
                        : null
                  : null),
          habilitado: habilitado,
          carregando: valor.isLoading && !valor.hasValue,
          falha: falhou ? 'Não foi possível carregar os colaboradores.' : null,
          ajuda: consultado != null && consultado.somenteLeitura
              ? 'Lista salva no aparelho: pode não ter os cadastros mais recentes.'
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

  static String _detalhar(Usuario colaborador) => [
    if (colaborador.cpf case final cpf?) 'CPF ${ocultarCpf(cpf)}',
    ?colaborador.email,
    if (!colaborador.ativo) 'Inativo',
  ].join(' · ');
}
