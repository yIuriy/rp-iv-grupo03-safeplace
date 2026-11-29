// Aba "Inspeções" de `/areas-risco` (RF09, US09, #323), exclusiva do Gestor de Segurança:
// seleciona a área de risco, consulta o histórico de inspeções com contagem de não conformidades e
// itens verificados (com cache offline por conta, RNF08) e registra novas inspeções.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/estados.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import '../data/inspecao.dart';
import 'area_risco_picker.dart';
import 'componentes_area_risco.dart';
import 'formulario_inspecao_page.dart';

/// Resumo textual de itens verificados e contagem de não conformidades da inspeção.
String resumoInspecao(Inspecao inspecao) {
  final itens = inspecao.itens.length == 1
      ? '1 item verificado'
      : '${inspecao.itens.length} itens verificados';
  final falhas = switch (inspecao.naoConformidades) {
    0 => 'nenhuma não conformidade',
    1 => '1 não conformidade',
    final total => '$total não conformidades',
  };
  return '$itens, $falhas';
}

class InspecoesPainel extends ConsumerStatefulWidget {
  const InspecoesPainel({super.key});

  @override
  ConsumerState<InspecoesPainel> createState() => _InspecoesPainelState();
}

class _InspecoesPainelState extends ConsumerState<InspecoesPainel> {
  AreaRisco? _area;
  String? _erroArea;

  Future<void> _registrar(BuildContext context) async {
    final area = _area;
    if (area == null || area.id == null) {
      setState(
        () => _erroArea =
            'Selecione a área de risco para registrar a inspeção.',
      );
      return;
    }
    final salva = await abrirFormularioInspecao(context, area: area);
    if (salva == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagemAoRegistrarInspecao(salva))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final area = _area;
    final areasOffline =
        ref.watch(areasRiscoProvider).value?.somenteLeitura ?? false;
    final inspecoesConsulta = area?.id == null
        ? null
        : ref.watch(inspecoesAreaProvider(area!.id!));
    final inspecoesOffline = inspecoesConsulta?.value?.somenteLeitura ?? false;
    final somenteLeitura = areasOffline || inspecoesOffline;
    final secundario = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: context.cores.textoSecundario);

    final lista = ListView(
      padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
      children: [
        AreaRiscoPicker(
          areaId: area?.id,
          rotulo: 'Área de risco inspecionada',
          ajuda:
              'O histórico mostra as inspeções da mais recente para a mais antiga.',
          aoMudar: (escolhida) => setState(() {
            _area = escolhida;
            _erroArea = null;
          }),
        ),
        if (_erroArea != null) ...[
          const SizedBox(height: TokensDimensoes.space8),
          Aviso(
            tom: TomAviso.alerta,
            anunciar: true,
            titulo: 'Escolha uma área de risco',
            mensagem: _erroArea,
          ),
        ],
        const SizedBox(height: TokensDimensoes.space12),
        FilledButton.icon(
          onPressed: somenteLeitura ? null : () => _registrar(context),
          icon: const Icon(Icons.add),
          label: const Text('Registrar inspeção'),
        ),
        if (somenteLeitura) ...[
          const SizedBox(height: TokensDimensoes.space8),
          Text(
            'Cadastros e alterações voltam quando a conexão voltar.',
            style: secundario,
          ),
        ],
        const SizedBox(height: TokensDimensoes.space16),
        if (area?.id == null)
          const EstadoVazio(
            icone: Icons.fact_check_outlined,
            titulo: 'Escolha uma área de risco',
            descricao:
                'Selecione a área para consultar as inspeções registradas e registrar uma nova.',
          )
        else
          ConteudoComCache<List<Inspecao>>(
            valor: inspecoesConsulta!,
            carregando: 'Carregando inspeções...',
            falha: 'Não foi possível carregar as inspeções da área.',
            descreverFalha: descreverFalhaDeConsultaAreaRisco,
            aoTentarDeNovo: () =>
                ref.invalidate(inspecoesAreaProvider(area!.id!)),
            construir: (inspecoes, _) {
              if (inspecoes.isEmpty) {
                return const EstadoVazio(
                  icone: Icons.fact_check_outlined,
                  titulo: 'Nenhuma inspeção registrada',
                  descricao: 'As inspeções desta área aparecerão aqui.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    inspecoes.length == 1
                        ? '1 inspeção registrada'
                        : '${inspecoes.length} inspeções registradas',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: TokensDimensoes.space8),
                  for (final inspecao in inspecoes) ...[
                    _CartaoInspecao(inspecao: inspecao),
                    const SizedBox(height: TokensDimensoes.space12),
                  ],
                ],
              );
            },
          ),
      ],
    );

    if (area?.id == null) return lista;
    return RefreshIndicator(
      onRefresh: () => ref
          .refresh(inspecoesAreaProvider(area!.id!).future)
          .then((_) {}, onError: (_) {}),
      child: lista,
    );
  }
}

class _CartaoInspecao extends StatelessWidget {
  const _CartaoInspecao({required this.inspecao});

  final Inspecao inspecao;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final secundario = textos.bodyMedium?.copyWith(
      color: cores.textoSecundario,
    );
    final dataTexto = inspecao.dataInspecao == null
        ? 'data não informada'
        : formatarData(inspecao.dataInspecao!);
    final responsavel =
        inspecao.responsavelNome ?? 'responsável não registrado';
    final temFalhas = inspecao.naoConformidades > 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(TokensDimensoes.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Inspeção de $dataTexto', style: textos.titleMedium),
            ),
            const SizedBox(height: TokensDimensoes.space8),
            _EtiquetaConformidade(
              texto: inspecao.naoConformidades == 0
                  ? 'Sem não conformidades'
                  : inspecao.naoConformidades == 1
                  ? '1 não conformidade'
                  : '${inspecao.naoConformidades} não conformidades',
              frente: temFalhas ? cores.perigo : cores.sucesso,
              fundo: temFalhas ? cores.perigoFundo : cores.sucessoFundo,
            ),
            const SizedBox(height: TokensDimensoes.space8),
            Text(
              'Registrada por $responsavel; ${resumoInspecao(inspecao)}.',
              style: secundario,
            ),
            if (inspecao.itens.isNotEmpty) ...[
              const SizedBox(height: TokensDimensoes.space12),
              const Divider(height: 1),
              for (final item in inspecao.itens) ...[
                const SizedBox(height: TokensDimensoes.space12),
                _LinhaItemInspecao(item: item),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _LinhaItemInspecao extends StatelessWidget {
  const _LinhaItemInspecao({required this.item});

  final ItemVerificado item;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = Theme.of(context).textTheme;
    final (rotulo, frente, fundo) = switch (item.conformidade) {
      true => ('Conformidade', cores.sucesso, cores.sucessoFundo),
      false => ('Não conformidade', cores.perigo, cores.perigoFundo),
      null => ('Não informado', cores.textoSecundario, cores.fundoDesabilitado),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: TokensDimensoes.space8,
          runSpacing: TokensDimensoes.space4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(item.descricao, style: textos.titleSmall),
            _EtiquetaConformidade(texto: rotulo, frente: frente, fundo: fundo),
          ],
        ),
        if (item.observacoes != null) ...[
          const SizedBox(height: TokensDimensoes.space4),
          Text(item.observacoes!, style: textos.bodyMedium),
        ],
      ],
    );
  }
}

class _EtiquetaConformidade extends StatelessWidget {
  const _EtiquetaConformidade({
    required this.texto,
    required this.frente,
    required this.fundo,
  });

  final String texto;
  final Color frente;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(TokensDimensoes.radius16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TokensDimensoes.space8,
          vertical: TokensDimensoes.space4,
        ),
        child: Text(
          texto,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: frente),
        ),
      ),
    );
  }
}
