// Tela `/areas-risco/{id}` (UC03, #323): consulta completa de uma área de risco (grau, setor,
// limites, agentes e EPIs obrigatórios) e, só para o Gestor de Segurança, o histórico de
// alterações (`GET /api/areas-risco/{id}/historico`). Suporta cache offline por conta (RNF08).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/estados.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import '../data/historico_area.dart';
import 'componentes_area_risco.dart';
import 'formulario_area_risco_page.dart';

class AreaRiscoDetalhePage extends ConsumerWidget {
  const AreaRiscoDetalhePage({super.key, required this.id});

  /// Nulo quando o endereço não traz um número (`/areas-risco/abc`).
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;

    final lista = ListView(
      padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
      children: [
        if (id == null)
          const EstadoVazio(
            titulo: 'Área de risco não encontrada',
            descricao:
                'O endereço não indica uma área de risco. Volte para a lista e escolha um item.',
          )
        else
          _ConteudoAreaRisco(id: id, gestor: gestor),
      ],
    );
    if (id == null) return lista;

    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(setoresProvider);
        if (gestor) ref.invalidate(historicoAreaRiscoProvider(id));
        return ref
            .refresh(areaRiscoProvider(id).future)
            .then((_) {}, onError: (_) {});
      },
      child: lista,
    );
  }
}

class _ConteudoAreaRisco extends ConsumerWidget {
  const _ConteudoAreaRisco({required this.id, required this.gestor});

  final int id;
  final bool gestor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ConteudoComCache<AreaRisco>(
      valor: ref.watch(areaRiscoProvider(id)),
      carregando: 'Carregando área de risco...',
      falha: 'Não foi possível carregar a área de risco.',
      descreverFalha: descreverFalhaDeConsultaAreaRisco,
      aoTentarDeNovo: () => ref.invalidate(areaRiscoProvider(id)),
      construir: (area, somenteLeitura) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DadosAreaRisco(area: area),
          if (gestor) ...[
            const SizedBox(height: TokensDimensoes.space16),
            OutlinedButton.icon(
              onPressed: somenteLeitura || area.id == null
                  ? null
                  : () async {
                      final salva = await abrirFormularioAreaRisco(
                        context,
                        area: area,
                      );
                      if (salva == null || !context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            mensagemAoSalvarAreaRisco(salva, editando: true),
                          ),
                        ),
                      );
                    },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar área'),
            ),
            if (somenteLeitura) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Text(
                'Cadastros e alterações voltam quando a conexão voltar.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.cores.textoSecundario,
                ),
              ),
            ],
          ],
          const SizedBox(height: TokensDimensoes.space16),
          const Aviso(
            tom: TomAviso.info,
            titulo: 'Requisito de proteção para ingresso na área',
            mensagem:
                'Estes EPIs são exigidos para qualquer pessoa que acesse ou circule neste setor físico.',
          ),
          // O backend recusa `/historico` ao Supervisor (403); a seção só existe para o Gestor.
          if (gestor) ...[
            const SizedBox(height: TokensDimensoes.space24),
            SecaoListaArea<RegistroHistoricoArea>(
              titulo: 'Histórico de alterações',
              falha: 'Não foi possível carregar o histórico.',
              valor: ref.watch(historicoAreaRiscoProvider(id)),
              aoTentarDeNovo: () =>
                  ref.invalidate(historicoAreaRiscoProvider(id)),
              vazio: const EstadoVazio(
                icone: Icons.history,
                titulo: 'Nenhuma alteração registrada',
                descricao:
                    'As alterações passam a aparecer aqui a partir da próxima atualização.',
              ),
              item: (registro) => ItemListaDetalhe(
                quando: registro.dataHora,
                titulo: rotuloOperacaoHistorico(registro.tipoOperacao),
                linhas: [
                  registro.descricao ?? 'Sem detalhes registrados.',
                  'Por ${registro.responsavel ?? 'responsável não registrado'}',
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DadosAreaRisco extends ConsumerWidget {
  const _DadosAreaRisco({required this.area});

  final AreaRisco area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final rotulo = textos.labelMedium?.copyWith(
      color: context.cores.textoSecundario,
    );
    final secundario = textos.bodyMedium?.copyWith(
      color: context.cores.textoSecundario,
    );
    final setores = ref.watch(setoresProvider).value?.dados ?? const <Setor>[];
    Setor? setorEncontrado;
    if (area.setorId != null) {
      for (final s in setores) {
        if (s.id == area.setorId) {
          setorEncontrado = s;
          break;
        }
      }
    }
    final localizacao =
        setorEncontrado?.descricaoCurta ?? area.limites ?? 'Não informado';

    final dados = <(String, String)>[
      ('Localização / Setor', localizacao),
      if (area.limites != null) ('Limites demarcados', area.limites!),
      if (area.descricao != null) ('Descrição', area.descricao!),
      (
        'Agentes de risco identificados',
        area.agentesRisco.isEmpty
            ? 'Nenhum agente específico cadastrado'
            : area.agentesRisco.join(', '),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(tituloAreaRisco(area), style: textos.headlineSmall),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        EtiquetaNivelPerigoArea(nivel: area.nivelPerigo),
        for (final (nome, valor) in dados)
          Padding(
            padding: const EdgeInsets.only(top: TokensDimensoes.space12),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nome, style: rotulo),
                  Text(valor, style: textos.bodyLarge),
                ],
              ),
            ),
          ),
        const SizedBox(height: TokensDimensoes.space16),
        Text('EPIs obrigatórios para acesso', style: textos.titleSmall),
        const SizedBox(height: TokensDimensoes.space4),
        if (area.episObrigatorios.isEmpty)
          Text('Nenhum EPI obrigatório cadastrado.', style: secundario)
        else
          for (final epi in area.episObrigatorios)
            Text(
              epi.numeroCa == null
                  ? '• ${epi.nome}'
                  : '• ${epi.nome} (CA ${epi.numeroCa})',
            ),
      ],
    );
  }
}
