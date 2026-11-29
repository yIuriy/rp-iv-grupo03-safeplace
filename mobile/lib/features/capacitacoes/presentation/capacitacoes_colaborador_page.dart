// Tela `/capacitacoes/{colaboradorId}` (UC02, passos 4 a 7; US10, critério 1): certificações com
// emissão, vencimento e situação, treinamentos com conteúdo, instrutor, realização e carga
// horária, pendências (cenários I e III) e a consulta de aptidão para a tarefa pretendida. O Gestor
// registra certificação ou treinamento já com o colaborador escolhido. Com o servidor fora do ar,
// mostra a cópia local com um único aviso no topo (RNF08).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../core/sessao/controlador_sessao.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/estados.dart';
import '../../tarefas/presentation/tarefa_picker.dart';
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import 'componentes_capacitacao.dart';
import 'novo_registro.dart';

/// Linhas de apoio do cartão de um treinamento, como as colunas da tabela do web.
List<String> linhasDoTreinamento(Treinamento treinamento) => [
  ?treinamento.conteudo,
  'Instrutor: ${treinamento.instrutor ?? 'não informado'}',
  'Realizado em ${dataOuNaoInformada(treinamento.dataRealizacao)}',
  'Carga horária: ${treinamento.cargaHoraria == null ? 'não informada' : '${treinamento.cargaHoraria} h'}',
  treinamento.dataVencimento == null
      ? 'Não vence'
      : 'Vence em ${dataOuNaoInformada(treinamento.dataVencimento)}',
];

class CapacitacoesColaboradorPage extends ConsumerWidget {
  const CapacitacoesColaboradorPage({super.key, required this.id});

  /// Nulo quando o endereço não traz um número (`/capacitacoes/abc`).
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    final lista = ListView(
      padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
      children: [
        if (id == null)
          const EstadoVazio(
            titulo: 'Colaborador não encontrado',
            descricao: 'O endereço não indica um colaborador. Volte para a lista e escolha um item.',
          )
        else
          _Conteudo(id: id),
      ],
    );
    if (id == null) return lista;
    return RefreshIndicator(
      onRefresh: () => ref
          .refresh(capacitacoesColaboradorProvider(id).future)
          .then((_) {}, onError: (_) {}),
      child: lista,
    );
  }
}

class _Conteudo extends ConsumerWidget {
  const _Conteudo({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gestor =
        ref.watch(controladorSessaoProvider).value?.sessao?.ehGestor ?? false;
    return ConteudoComCache<CapacitacoesColaborador>(
      valor: ref.watch(capacitacoesColaboradorProvider(id)),
      carregando: 'Carregando capacitações...',
      falha: 'Não foi possível consultar as capacitações.',
      descreverFalha: descreverFalhaDeConsultaCapacitacao,
      aoTentarDeNovo: () => ref.invalidate(capacitacoesColaboradorProvider(id)),
      construir: (detalhe, somenteLeitura) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Resumo(detalhe: detalhe),
          if (gestor) _AcoesDoGestor(id: id, somenteLeitura: somenteLeitura),
          const SizedBox(height: TokensDimensoes.space24),
          _Certificacoes(certificacoes: detalhe.certificacoes),
          const SizedBox(height: TokensDimensoes.space24),
          _Treinamentos(treinamentos: detalhe.treinamentos),
          const SizedBox(height: TokensDimensoes.space24),
          SecaoAptidao(
            colaboradorId: id,
            colaboradorNome: detalhe.colaboradorNome,
            somenteLeitura: somenteLeitura,
          ),
        ],
      ),
    );
  }
}

class _Resumo extends StatelessWidget {
  const _Resumo({required this.detalhe});

  final CapacitacoesColaborador detalhe;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final vencidas = detalhe.certificacoesVencidas.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(detalhe.colaboradorNome, style: textos.headlineSmall),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        EtiquetaSituacao.certificacao(detalhe.situacaoCertificacoes),
        const SizedBox(height: TokensDimensoes.space8),
        Text(
          '${plural(detalhe.certificacoes.length, 'certificação', 'certificações')}, '
          '${plural(detalhe.treinamentos.length, 'treinamento', 'treinamentos')}',
          style: textos.bodyLarge,
        ),
        if (detalhe.pendencias.isNotEmpty) ...[
          const SizedBox(height: TokensDimensoes.space16),
          Aviso(
            tom: vencidas ? TomAviso.perigo : TomAviso.alerta,
            titulo: vencidas
                ? 'Certificações necessitam de renovação'
                : 'Pendências de capacitação',
            mensagem: itensComMarcador(detalhe.pendencias),
          ),
        ],
      ],
    );
  }
}

/// Registro já com este colaborador escolhido. Só o Gestor vê; sem conexão, fica desabilitado.
class _AcoesDoGestor extends StatelessWidget {
  const _AcoesDoGestor({required this.id, required this.somenteLeitura});

  final int id;
  final bool somenteLeitura;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: TokensDimensoes.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: somenteLeitura
                ? null
                : () => abrirNovoRegistro(
                    context,
                    NovoRegistro.certificacao,
                    colaboradorId: id,
                  ),
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Registrar certificação'),
          ),
          const SizedBox(height: TokensDimensoes.space8),
          OutlinedButton.icon(
            onPressed: somenteLeitura
                ? null
                : () => abrirNovoRegistro(
                    context,
                    NovoRegistro.treinamento,
                    colaboradorId: id,
                  ),
            icon: const Icon(Icons.school_outlined),
            label: const Text('Registrar treinamento'),
          ),
          if (somenteLeitura) ...[
            const SizedBox(height: TokensDimensoes.space8),
            Text(
              textoCadastrosOffline,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.cores.textoSecundario),
            ),
          ],
        ],
      ),
    );
  }
}

class _Certificacoes extends StatelessWidget {
  const _Certificacoes({required this.certificacoes});

  final List<Certificacao> certificacoes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloDeSecao(
          titulo: 'Certificações',
          quantidade: certificacoes.length,
        ),
        if (certificacoes.isEmpty)
          const Text(
            '$textoSemCertificacoes. Não há histórico de certificações para este colaborador.',
          )
        else
          for (final certificacao in certificacoes) ...[
            CartaoCapacitacao(
              titulo: certificacao.nome,
              etiqueta: EtiquetaSituacao(
                rotulo: rotuloDaSituacao(certificacao.status),
                tom: tomDaSituacao(certificacao.status),
                assunto: 'Situação da certificação',
              ),
              linhas: [
                'Emitida em ${dataOuNaoInformada(certificacao.dataEmissao)}',
                'Vence em ${dataOuNaoInformada(certificacao.dataVencimento)}',
              ],
              destaque: certificacao.status == SituacaoCertificacao.vencida
                  ? 'Necessita de renovação'
                  : null,
            ),
            const SizedBox(height: TokensDimensoes.space8),
          ],
      ],
    );
  }
}

class _Treinamentos extends StatelessWidget {
  const _Treinamentos({required this.treinamentos});

  final List<Treinamento> treinamentos;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloDeSecao(
          titulo: 'Treinamentos',
          quantidade: treinamentos.length,
          descricao: 'Só vencem os treinamentos cadastrados com validade. Os obrigatórios dependem da tarefa e aparecem na consulta de aptidão.',
        ),
        if (treinamentos.isEmpty)
          const Text('Nenhum treinamento registrado para este colaborador.')
        else
          for (final treinamento in treinamentos) ...[
            CartaoCapacitacao(
              titulo: treinamento.nome,
              etiqueta: EtiquetaSituacao.treinamento(treinamento.status),
              linhas: linhasDoTreinamento(treinamento),
              destaque: treinamento.status == SituacaoTreinamento.vencido
                  ? 'Não atende a exigência da tarefa'
                  : null,
            ),
            const SizedBox(height: TokensDimensoes.space8),
          ],
      ],
    );
  }
}

/// Consulta de aptidão para a tarefa pretendida (US10, critérios 3 e 4; UC02, exceção I). Vem da
/// mesma regra da confirmação de alocação (#117) e é só informativa: a alocação é validada de novo
/// pelo servidor no momento da confirmação.
class SecaoAptidao extends ConsumerStatefulWidget {
  const SecaoAptidao({
    super.key,
    required this.colaboradorId,
    required this.colaboradorNome,
    required this.somenteLeitura,
  });

  final int colaboradorId;
  final String colaboradorNome;

  /// Sem conexão, a consulta não tem como ir ao servidor e fica desabilitada.
  final bool somenteLeitura;

  static const mensagemSemTarefa = 'Selecione a tarefa pretendida.';

  @override
  ConsumerState<SecaoAptidao> createState() => _SecaoAptidaoState();
}

class _SecaoAptidaoState extends ConsumerState<SecaoAptidao> {
  final _form = GlobalKey<FormState>();
  int? _tarefaId;

  /// Consulta em andamento ou concluída; nula antes de verificar ou depois de trocar a tarefa.
  Future<Aptidao>? _consulta;

  void _verificar() {
    if (!_form.currentState!.validate()) return;
    final consulta = ref
        .read(capacitacaoRepositoryProvider)
        .consultarAptidao(widget.colaboradorId, _tarefaId!);
    // A falha pode chegar antes do FutureBuilder assinar; quem mostra o erro é ele.
    consulta.ignore();
    setState(() {
      _consulta = consulta;
    });
  }

  @override
  Widget build(BuildContext context) {
    final secundario = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.cores.textoSecundario);
    final consulta = _consulta;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloDeSecao(
            titulo: 'Aptidão para tarefa',
            descricao:
                'Verifique se ${widget.colaboradorNome} atende às certificações e aos treinamentos exigidos pela tarefa pretendida.',
          ),
          TarefaPicker(
            rotulo: 'Tarefa pretendida',
            tarefaId: _tarefaId,
            validador: (tarefa) =>
                tarefa == null ? SecaoAptidao.mensagemSemTarefa : null,
            aoMudar: (tarefa) => setState(() {
              _tarefaId = tarefa?.id;
              _consulta = null;
            }),
          ),
          const SizedBox(height: TokensDimensoes.space12),
          FilledButton.tonalIcon(
            onPressed: widget.somenteLeitura ? null : _verificar,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Verificar aptidão'),
          ),
          if (widget.somenteLeitura) ...[
            const SizedBox(height: TokensDimensoes.space8),
            Text(
              'A consulta de aptidão precisa de conexão com o servidor.',
              style: secundario,
            ),
          ],
          if (consulta != null) ...[
            const SizedBox(height: TokensDimensoes.space16),
            _ResultadoDaAptidao(
              // Recria o FutureBuilder a cada consulta.
              key: ObjectKey(consulta),
              consulta: consulta,
            ),
          ],
          const SizedBox(height: TokensDimensoes.space12),
          Text(
            'A consulta é informativa. A alocação só é confirmada pelo servidor, que valida novamente as exigências no momento da confirmação.',
            style: secundario,
          ),
        ],
      ),
    );
  }
}

/// O 404 da aptidão pode ser da tarefa ou do colaborador; o resto segue as consultas do módulo.
final descreverFalhaDeAptidao = criarDescritorDeFalha(
  porStatus: {
    403: fixa('Seu perfil não tem permissão para consultar capacitações.'),
    404: usarMensagemDaApi(
      'Tarefa ou colaborador não encontrado. Recarregue a lista de tarefas.',
    ),
  },
  padrao: 'Verifique sua conexão ou tente novamente em alguns instantes.',
);

class _ResultadoDaAptidao extends StatelessWidget {
  const _ResultadoDaAptidao({super.key, required this.consulta});

  final Future<Aptidao> consulta;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Aptidao>(
      future: consulta,
      builder: (context, estado) {
        if (estado.connectionState != ConnectionState.done) {
          return const EstadoCarregando(texto: 'Verificando aptidão...');
        }
        final aptidao = estado.data;
        if (aptidao == null) {
          return Aviso(
            tom: TomAviso.perigo,
            anunciar: true,
            titulo: 'Não foi possível verificar a aptidão.',
            mensagem: descreverFalhaDeAptidao(estado.error ?? 'erro'),
          );
        }
        final tarefaId = aptidao.tarefaId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (aptidao.apto)
              Aviso(
                tom: TomAviso.sucesso,
                anunciar: true,
                titulo: 'Sem impedimentos para "${aptidao.tarefaDescricao}"',
                mensagem:
                    '${aptidao.colaboradorNome} atende às exigências de capacitação registradas para a tarefa na data de hoje.',
              )
            else
              Aviso(
                tom: TomAviso.perigo,
                anunciar: true,
                titulo: 'Alocação impedida em "${aptidao.tarefaDescricao}"',
                mensagem: aptidao.impedimentos.isEmpty
                    ? 'O servidor não informou os motivos.'
                    : 'Motivos informados pelo servidor:\n'
                          '${itensComMarcador(aptidao.impedimentos)}',
              ),
            if (tarefaId != null) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/tarefas/$tarefaId'),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir tarefa para alocar'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
