// Formulário de cadastro e edição de setor físico (RF05, UC03, #323), exclusivo do Gestor de
// Segurança, portado de `frontend/src/features/areas-risco/SetorFormDialog.tsx`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import '../domain/validacao_setor.dart';

/// Abre o formulário de setor em tela cheia. Sem [setor], cadastra; com ele, edita.
Future<Setor?> abrirFormularioSetor(BuildContext context, {Setor? setor}) {
  return Navigator.of(context, rootNavigator: true).push<Setor>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FormularioSetorPage(setor: setor),
    ),
  );
}

final descreverFalhaDeSetor = criarDescritorDeFalha(
  porStatus: {
    403: fixa('Seu perfil não tem permissão para gerenciar setores.'),
    404: usarMensagemDaApi(
      'Setor não encontrado. Volte e recarregue a lista.',
    ),
    409: usarMensagemDaApi('Já existe um setor cadastrado com este nome.'),
  },
  padrao:
      'O servidor não confirmou a operação. Verifique a conexão e tente novamente.',
);

String mensagemAoSalvarSetor(Setor salvo, {required bool editando}) => editando
    ? 'Setor ${salvo.nome} atualizado com sucesso.'
    : 'Setor ${salvo.nome} cadastrado. Ele já pode ser escolhido no cadastro de áreas de risco.';

class FormularioSetorPage extends ConsumerStatefulWidget {
  const FormularioSetorPage({super.key, this.setor});

  final Setor? setor;

  @override
  ConsumerState<FormularioSetorPage> createState() =>
      _FormularioSetorPageState();
}

class _FormularioSetorPageState extends ConsumerState<FormularioSetorPage> {
  final _form = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.setor?.nome);
  late final _localizacao = TextEditingController(
    text: widget.setor?.localizacao,
  );
  late final _descricao = TextEditingController(text: widget.setor?.descricao);
  late NivelPerigo? _status = widget.setor?.status;

  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  bool get _editando => widget.setor != null;

  @override
  void dispose() {
    _nome.dispose();
    _localizacao.dispose();
    _descricao.dispose();
    super.dispose();
  }

  void _marcarAlterado() {
    if (!_alterado) setState(() => _alterado = true);
  }

  Future<void> _enviar() async {
    setState(() => _falha = null);
    if (!_form.currentState!.validate()) return;

    final dados = montarDadosSetor(
      nome: _nome.text,
      status: _status,
      localizacao: _localizacao.text,
      descricao: _descricao.text,
    );
    if (dados == null) return;

    setState(() => _enviando = true);
    final repositorio = ref.read(areaRiscoRepositoryProvider);
    try {
      final id = widget.setor?.id;
      final salvo = id == null
          ? await repositorio.cadastrarSetor(dados)
          : await repositorio.atualizarSetor(id, dados);
      if (!mounted) return;
      ref.invalidate(setoresProvider);
      if (id != null) ref.invalidate(setorProvider(id));
      Navigator.of(context).pop<Setor>(salvo);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = descreverFalhaDeSetor(erro);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final setor = widget.setor;
    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _editando
                ? 'Editar setor: ${setor!.nome}'
                : 'Cadastrar setor físico',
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
                      ? 'Atualize o grau de perigo, localização e descrição do setor físico.'
                      : 'O setor reúne áreas de risco da planta. Nome e grau de perigo são obrigatórios.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.cores.textoSecundario,
                  ),
                ),
                const SizedBox(height: TokensDimensoes.space24),
                CampoTexto(
                  rotulo: 'Nome do setor',
                  controlador: _nome,
                  habilitado: !_enviando,
                  tamanhoMaximo: tamanhoMaximoNomeSetor,
                  ajuda:
                      'Use o mesmo nome informado na localização dos EPIs deste setor.',
                  validador: validarNomeSetor,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoSelecao<NivelPerigo>(
                  rotulo: 'Grau de perigo',
                  valor: _status,
                  habilitado: !_enviando,
                  dica: 'Selecione o grau',
                  ajuda:
                      'A projeção de substituição de EPIs aplica este grau aos EPIs localizados neste setor.',
                  opcoes: [
                    for (final nivel in NivelPerigo.values)
                      (valor: nivel, rotulo: nivel.rotulo),
                  ],
                  validador: validarStatusSetor,
                  aoMudar: (valor) {
                    _marcarAlterado();
                    setState(() => _status = valor);
                  },
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Localização na planta (opcional)',
                  controlador: _localizacao,
                  habilitado: !_enviando,
                  tamanhoMaximo: tamanhoMaximoLocalizacaoSetor,
                  dica: 'Ex.: Bloco 2, piso térreo',
                  validador: validarLocalizacaoSetor,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Descrição (opcional)',
                  controlador: _descricao,
                  habilitado: !_enviando,
                  linhas: 3,
                  dica: 'Atividades e características do setor',
                ),
                if (_falha != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  Aviso(
                    tom: TomAviso.perigo,
                    anunciar: true,
                    titulo: 'Não foi possível salvar o setor',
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
                    _editando ? 'Salvar alterações' : 'Cadastrar setor',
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
