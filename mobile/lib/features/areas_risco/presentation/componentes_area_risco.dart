// Peças visuais compartilhadas pelas telas de áreas de risco, setores físicos e inspeções (#323):
// etiqueta do grau de perigo (sempre texto + cor, RNF11), cartões, seção de lista no detalhe e
// descritor de falhas das consultas.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../shared/offline/cache_offline.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/estados.dart';
import '../data/area_risco.dart';

/// Mensagem padrão das consultas do módulo quando o servidor responde com erro.
final descreverFalhaDeConsultaAreaRisco = criarDescritorDeFalha(
  porStatus: {
    403: fixa(
      'Seu perfil não tem permissão para esta consulta. Ela é exclusiva do Gestor de Segurança.',
    ),
    404: fixa(
      'Registro não encontrado. Ele pode ter sido removido. Volte e recarregue a lista.',
    ),
  },
  padrao: 'Verifique sua conexão ou tente novamente em alguns instantes.',
);

/// Rótulo amigável das operações registradas no histórico de alterações.
String rotuloOperacaoHistorico(String? tipo) => switch (tipo) {
  'CADASTRO' => 'Cadastro',
  'ALTERACAO' => 'Alteração',
  'REMOCAO' => 'Remoção',
  _ => 'Operação registrada',
};

/// Título legível de uma área de risco (`AR-01 · Caldeiraria` ou apenas o nome quando falta código).
String tituloAreaRisco(AreaRisco area) =>
    area.codigo == null ? area.nome : '${area.codigo} · ${area.nome}';

/// Grau de perigo com texto e cor juntos (a cor nunca carrega a informação sozinha, RNF11).
class EtiquetaNivelPerigoArea extends StatelessWidget {
  const EtiquetaNivelPerigoArea({super.key, required this.nivel});

  final NivelPerigo? nivel;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final (frente, fundo) = switch (nivel) {
      NivelPerigo.baixo => (cores.info, cores.infoFundo),
      NivelPerigo.medio => (cores.alerta, cores.alertaFundo),
      NivelPerigo.alto => (cores.perigo, cores.perigoFundo),
      NivelPerigo.critico => (cores.perigo, cores.perigoFundo),
      null => (cores.textoSecundario, cores.fundoDesabilitado),
    };
    return Semantics(
      label: nivel == null
          ? 'Grau de perigo: não informado'
          : 'Grau de perigo: ${nivel!.rotulo}',
      excludeSemantics: true,
      child: DecoratedBox(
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
            nivel?.rotulo ?? 'Não informado',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: frente),
          ),
        ),
      ),
    );
  }
}

/// Cartão resumido de uma área de risco na listagem principal.
class CartaoAreaRisco extends StatelessWidget {
  const CartaoAreaRisco({
    super.key,
    required this.area,
    this.setor,
    this.aoTocar,
  });

  final AreaRisco area;
  final Setor? setor;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final secundario = textos.bodyMedium?.copyWith(
      color: context.cores.textoSecundario,
    );
    final localizacao =
        setor?.descricaoCurta ?? area.limites ?? 'Localização não especificada';
    final agentes = area.agentesRisco.isEmpty
        ? 'Nenhum agente específico mapeado'
        : area.agentesRisco.join(', ');
    final epis = area.episObrigatorios.isEmpty
        ? 'Nenhum EPI obrigatório cadastrado'
        : area.episObrigatorios.map((epi) => epi.nome).join('; ');

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(TokensDimensoes.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(tituloAreaRisco(area), style: textos.titleMedium),
              ),
              const SizedBox(height: TokensDimensoes.space8),
              EtiquetaNivelPerigoArea(nivel: area.nivelPerigo),
              const SizedBox(height: TokensDimensoes.space8),
              Text(localizacao, style: secundario),
              const SizedBox(height: TokensDimensoes.space4),
              Text('Agentes: $agentes', style: secundario),
              const SizedBox(height: TokensDimensoes.space4),
              Text('EPIs obrigatórios: $epis', style: secundario),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seção do detalhe com lista consultada à parte (ex.: histórico de alterações). O aviso de modo
/// offline fica no topo da tela principal, evitando repetição.
class SecaoListaArea<T> extends StatelessWidget {
  const SecaoListaArea({
    super.key,
    required this.titulo,
    required this.valor,
    required this.aoTentarDeNovo,
    required this.vazio,
    required this.item,
    this.falha = 'Não foi possível carregar a lista.',
  });

  final String titulo;
  final AsyncValue<Consultado<List<T>>> valor;
  final VoidCallback aoTentarDeNovo;
  final Widget vazio;
  final Widget Function(T item) item;
  final String falha;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(titulo, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        valor.when(
          skipLoadingOnReload: true,
          skipLoadingOnRefresh: true,
          loading: () => const EstadoCarregando(),
          error: (erro, _) => Aviso(
            tom: TomAviso.perigo,
            anunciar: true,
            titulo: falha,
            mensagem: descreverFalhaDeConsultaAreaRisco(erro),
            rotuloAcao: 'Tentar novamente',
            aoAgir: aoTentarDeNovo,
          ),
          data: (consultado) => consultado.dados.isEmpty
              ? vazio
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final registro in consultado.dados) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(
                            TokensDimensoes.space12,
                          ),
                          child: item(registro),
                        ),
                      ),
                      const SizedBox(height: TokensDimensoes.space8),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Entrada com data/hora, título e linhas de apoio para o histórico da área.
class ItemListaDetalhe extends StatelessWidget {
  const ItemListaDetalhe({
    super.key,
    this.quando,
    required this.titulo,
    this.linhas = const [],
  });

  final DateTime? quando;
  final String titulo;
  final List<String> linhas;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final quando = this.quando;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (quando != null)
            Text(
              formatarDataHora(quando),
              style: textos.labelMedium?.copyWith(
                color: context.cores.textoSecundario,
              ),
            ),
          Text(titulo, style: textos.titleSmall),
          for (final linha in linhas) Text(linha),
        ],
      ),
    );
  }
}
