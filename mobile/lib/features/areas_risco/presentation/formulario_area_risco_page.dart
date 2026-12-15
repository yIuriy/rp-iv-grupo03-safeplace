// Formulário de cadastro e edição de área de risco (UC03, #323), exclusivo do Gestor de Segurança:
// código (só na criação), nome, grau de perigo, setor opcional, limites, agentes de risco,
// descrição opcional, EPIs obrigatórios via `EpiPicker` e justificativa obrigatória na edição.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../../epis/data/epi.dart';
import '../../epis/presentation/epi_picker.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import '../domain/validacao_area_risco.dart';

/// Abre o formulário em tela cheia. Sem [area], cadastra; com ela, edita.
Future<AreaRisco?> abrirFormularioAreaRisco(
  BuildContext context, {
  AreaRisco? area,
}) {
  return Navigator.of(context, rootNavigator: true).push<AreaRisco>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FormularioAreaRiscoPage(area: area),
    ),
  );
}

final descreverFalhaDeAreaRisco = criarDescritorDeFalha(
  porStatus: {
    403: fixa(
      'Seu perfil não tem permissão para salvar áreas de risco. Apenas o Gestor de Segurança cadastra e edita.',
    ),
    404: usarMensagemDaApi(
      'Área de risco, setor ou EPI não encontrado. Volte e recarregue a lista.',
    ),
    409: usarMensagemDaApi('Já existe uma área de risco com este código.'),
  },
  padrao:
      'Não foi possível salvar a área de risco. Verifique os dados e tente novamente.',
);

/// Mensagem exibida após salvar com sucesso, seguindo o padrão do web.
String mensagemAoSalvarAreaRisco(AreaRisco salva, {required bool editando}) {
  final identificacao = salva.codigo ?? salva.nome;
  return editando
      ? 'Área de risco $identificacao atualizada com sucesso.'
      : 'Área de risco $identificacao cadastrada com sucesso.';
}

class _EpiSelecionado {
  const _EpiSelecionado({
    required this.id,
    required this.nome,
    this.numeroCa,
  });

  final int id;
  final String nome;
  final String? numeroCa;

  String get rotulo => numeroCa == null ? nome : '$nome (CA $numeroCa)';
}

class FormularioAreaRiscoPage extends ConsumerStatefulWidget {
  const FormularioAreaRiscoPage({super.key, this.area});

  final AreaRisco? area;

  @override
  ConsumerState<FormularioAreaRiscoPage> createState() =>
      _FormularioAreaRiscoPageState();
}

class _FormularioAreaRiscoPageState
    extends ConsumerState<FormularioAreaRiscoPage> {
  final _form = GlobalKey<FormState>();
  late final _codigo = TextEditingController(text: widget.area?.codigo);
  late final _nome = TextEditingController(text: widget.area?.nome);
  late final _limites = TextEditingController(text: widget.area?.limites);
  late final _agentes = TextEditingController(
    text: widget.area?.agentesRisco.join(', '),
  );
  late final _descricao = TextEditingController(text: widget.area?.descricao);
  late final _justificativa = TextEditingController();

  late NivelPerigo? _nivelPerigo = widget.area?.nivelPerigo ?? NivelPerigo.medio;
  late int? _setorId = widget.area?.setorId;
  late final List<_EpiSelecionado> _epis = [
    for (final epi in widget.area?.episObrigatorios ?? const <EpiResumo>[])
      if (epi.id != null)
        _EpiSelecionado(
          id: epi.id!,
          nome: epi.nome,
          numeroCa: epi.numeroCa,
        ),
  ];

  int _chaveSeletorEpi = 0;
  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  bool get _editando => widget.area != null;

  Set<int> get _idsEpisSelecionados => {for (final epi in _epis) epi.id};

  @override
  void dispose() {
    _codigo.dispose();
    _nome.dispose();
    _limites.dispose();
    _agentes.dispose();
    _descricao.dispose();
    _justificativa.dispose();
    super.dispose();
  }

  void _marcarAlterado() {
    if (!_alterado) setState(() => _alterado = true);
  }

  void _adicionarEpi(Epi? epi) {
    final id = epi?.id;
    if (id == null || _idsEpisSelecionados.contains(id)) return;
    setState(() {
      _alterado = true;
      _epis.add(
        _EpiSelecionado(id: id, nome: epi!.nome, numeroCa: epi.numeroCa),
      );
      _chaveSeletorEpi++;
    });
  }

  void _removerEpi(int id) {
    setState(() {
      _alterado = true;
      _epis.removeWhere((epi) => epi.id == id);
    });
  }

  Future<void> _enviar() async {
    setState(() => _falha = null);
    if (!_form.currentState!.validate()) return;

    final repositorio = ref.read(areaRiscoRepositoryProvider);
    setState(() => _enviando = true);

    try {
      final AreaRisco salva;
      if (_editando) {
        final id = widget.area!.id!;
        final dados = montarAtualizacaoArea(
          nome: _nome.text,
          descricao: _descricao.text,
          nivelPerigo: _nivelPerigo,
          setorId: _setorId,
          agentesTexto: _agentes.text,
          limites: _limites.text,
          episObrigatoriosIds: _idsEpisSelecionados,
          justificativa: _justificativa.text,
        )!;
        salva = await repositorio.atualizarArea(id, dados);
        if (!mounted) return;
        ref.invalidate(areaRiscoProvider(id));
        ref.invalidate(historicoAreaRiscoProvider(id));
      } else {
        final dados = montarCadastroArea(
          codigo: _codigo.text,
          nome: _nome.text,
          descricao: _descricao.text,
          nivelPerigo: _nivelPerigo,
          setorId: _setorId,
          agentesTexto: _agentes.text,
          limites: _limites.text,
          episObrigatoriosIds: _idsEpisSelecionados,
        )!;
        salva = await repositorio.cadastrarArea(dados);
        if (!mounted) return;
      }
      ref.invalidate(areasRiscoProvider);
      ref.invalidate(areasRiscoPorNivelProvider);
      Navigator.of(context).pop<AreaRisco>(salva);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = descreverFalhaDeAreaRisco(erro);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.area;
    final setores = [
      for (final setor
          in ref.watch(setoresProvider).value?.dados ?? const <Setor>[])
        if (setor.id != null) setor,
    ];
    final setorAtualConhecido =
        _setorId == null || setores.any((s) => s.id == _setorId);

    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _editando
                ? 'Editar área: ${area!.codigo ?? area.nome}'
                : 'Cadastrar área de risco',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _form,
            onChanged: _marcarAlterado,
            child: ListView(
              padding: const EdgeInsets.all(
                TokensDimensoes.layoutMobilePadding,
              ),
              children: [
                Text(
                  _editando
                      ? 'Atualize perigos, agentes, limites e os EPIs obrigatórios para acesso.'
                      : 'Cadastre uma nova área de risco com as diretrizes e EPIs obrigatórios de acesso.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.cores.textoSecundario,
                  ),
                ),
                const SizedBox(height: TokensDimensoes.space24),
                CampoTexto(
                  rotulo: 'Código da área',
                  controlador: _codigo,
                  habilitado: !_editando && !_enviando,
                  dica: 'Ex.: SET-01, DOCA-02',
                  ajuda: _editando
                      ? 'O código da área é fixo após o cadastro.'
                      : null,
                  validador: _editando ? null : validarCodigoArea,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Nome da área',
                  controlador: _nome,
                  habilitado: !_enviando,
                  dica: 'Nome descritivo da área',
                  validador: validarNomeArea,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoSelecao<NivelPerigo>(
                  rotulo: 'Grau de perigo',
                  valor: _nivelPerigo,
                  habilitado: !_enviando,
                  ajuda: 'Vocabulário aprovado de classificação de risco.',
                  opcoes: [
                    for (final nivel in NivelPerigo.values)
                      (valor: nivel, rotulo: nivel.rotulo),
                  ],
                  validador: validarNivelPerigoArea,
                  aoMudar: (valor) {
                    _marcarAlterado();
                    setState(() => _nivelPerigo = valor);
                  },
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoSelecao<int?>(
                  rotulo: 'Setor físico (opcional)',
                  valor: _setorId,
                  habilitado: !_enviando,
                  ajuda: 'Vincule à planta industrial se aplicável.',
                  opcoes: [
                    const (valor: null, rotulo: 'Sem setor físico específico'),
                    for (final setor in setores)
                      (valor: setor.id, rotulo: setor.descricaoCurta),
                    if (!setorAtualConhecido)
                      (valor: _setorId, rotulo: 'Setor nº $_setorId'),
                  ],
                  aoMudar: (valor) {
                    _marcarAlterado();
                    setState(() => _setorId = valor);
                  },
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Limites físicos ou operacionais',
                  controlador: _limites,
                  habilitado: !_enviando,
                  dica: 'Ex.: Entre os pilares A e B, piso térreo',
                  ajuda: 'Demarcação dos limites para orientar o acesso seguro.',
                  validador: validarLimitesArea,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Agentes de risco identificados',
                  controlador: _agentes,
                  habilitado: !_enviando,
                  dica: 'Ex.: Ruído, Poeira, Alta tensão',
                  ajuda: 'Separe múltiplos agentes por vírgula.',
                  validador: validarAgentesRisco,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Descrição detalhada (opcional)',
                  controlador: _descricao,
                  habilitado: !_enviando,
                  linhas: 3,
                  dica:
                      'Informações adicionais sobre as operações realizadas no local',
                ),
                const SizedBox(height: TokensDimensoes.space16),
                KeyedSubtree(
                  key: ValueKey(_chaveSeletorEpi),
                  child: EpiPicker(
                    rotulo: 'Adicionar EPI obrigatório',
                    ajuda:
                        'Escolha ao menos um EPI de uso obrigatório para acesso à área.',
                    habilitado: !_enviando,
                    filtro: (epi) =>
                        EpiPicker.naoDescartado(epi) &&
                        !_idsEpisSelecionados.contains(epi.id),
                    validador: (_) =>
                        validarEpisObrigatorios(_idsEpisSelecionados),
                    aoMudar: _adicionarEpi,
                  ),
                ),
                if (_epis.isNotEmpty) ...[
                  const SizedBox(height: TokensDimensoes.space8),
                  Wrap(
                    spacing: TokensDimensoes.space8,
                    runSpacing: TokensDimensoes.space4,
                    children: [
                      for (final epi in _epis)
                        InputChip(
                          label: Text(epi.rotulo),
                          onDeleted: _enviando
                              ? null
                              : () => _removerEpi(epi.id),
                        ),
                    ],
                  ),
                ],
                if (_editando) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  CampoTexto(
                    rotulo: 'Justificativa da alteração',
                    controlador: _justificativa,
                    habilitado: !_enviando,
                    linhas: 2,
                    dica: 'Ex.: Revisão periódica de perigos do setor',
                    ajuda: 'Obrigatória na edição para auditoria no histórico.',
                    validador: validarJustificativaEdicao,
                  ),
                ],
                if (_falha != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  Aviso(
                    tom: TomAviso.perigo,
                    anunciar: true,
                    titulo: 'Não foi possível salvar',
                    mensagem: _falha,
                  ),
                ],
                const SizedBox(height: TokensDimensoes.space24),
                FilledButton.icon(
                  onPressed: _enviando ? null : _enviar,
                  icon: _enviando
                      ? const SizedBox.square(
                          dimension: TokensDimensoes.sizeIcon,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(
                    _editando ? 'Salvar alterações' : 'Cadastrar área',
                  ),
                ),
                const SizedBox(height: TokensDimensoes.space8),
                TextButton(
                  onPressed: _enviando
                      ? null
                      : () => Navigator.of(context).maybePop(),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
