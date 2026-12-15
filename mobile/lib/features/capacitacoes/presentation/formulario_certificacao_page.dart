// Registro de certificação de um colaborador (RF10, UC02, #192), exclusivo do Gestor de Segurança:
// titular, nome, emissão e vencimento. Vencimento anterior à emissão, emissão no futuro e
// vencimento até hoje são recusados aqui antes do envio, e o servidor valida tudo de novo.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../../usuarios/presentation/colaborador_picker.dart';
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import '../domain/validacao_capacitacao.dart';
import 'componentes_capacitacao.dart';

/// Abre o formulário em tela cheia. [colaboradorId] já deixa o titular escolhido.
Future<Certificacao?> abrirFormularioCertificacao(
  BuildContext context, {
  int? colaboradorId,
}) {
  return Navigator.of(context, rootNavigator: true).push<Certificacao>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FormularioCertificacaoPage(colaboradorId: colaboradorId),
    ),
  );
}

String mensagemDeCertificacao(Certificacao salva) =>
    'Certificação "${salva.nome}" cadastrada.';

class FormularioCertificacaoPage extends ConsumerStatefulWidget {
  const FormularioCertificacaoPage({super.key, this.colaboradorId});

  final int? colaboradorId;

  @override
  ConsumerState<FormularioCertificacaoPage> createState() =>
      _FormularioCertificacaoPageState();
}

class _FormularioCertificacaoPageState
    extends ConsumerState<FormularioCertificacaoPage> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _emissao = TextEditingController();
  final _vencimento = TextEditingController();
  late int? _colaboradorId = widget.colaboradorId;
  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  @override
  void dispose() {
    _nome.dispose();
    _emissao.dispose();
    _vencimento.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _falha = null);
    if (!_form.currentState!.validate()) return;
    final validacao = validarCertificacao(
      RascunhoCertificacao(
        colaboradorId: _colaboradorId,
        nome: _nome.text,
        dataEmissao: _emissao.text,
        dataVencimento: _vencimento.text,
      ),
    );
    final dados = validacao.dados;
    if (dados == null) return;
    setState(() => _enviando = true);
    try {
      final salva = await ref
          .read(capacitacaoRepositoryProvider)
          .cadastrarCertificacao(dados);
      if (!mounted) return;
      invalidarCapacitacoes(ref);
      Navigator.of(context).pop<Certificacao>(salva);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = descreverFalhaDeCadastroCapacitacao(erro);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Registrar certificação')),
        body: SafeArea(
          child: Form(
            key: _form,
            onChanged: () {
              if (!_alterado) setState(() => _alterado = true);
            },
            child: ListView(
              padding: const EdgeInsets.all(
                TokensDimensoes.layoutMobilePadding,
              ),
              children: [
                Text(
                  'A certificação entra nos alertas de vencimento e nas exigências que bloqueiam a alocação em tarefas. O cadastro fica na trilha de auditoria.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.cores.textoSecundario),
                ),
                const SizedBox(height: TokensDimensoes.space24),
                ColaboradorPicker(
                  rotulo: 'Colaborador titular',
                  colaboradorId: _colaboradorId,
                  habilitado: !_enviando,
                  validador: (colaborador) =>
                      validarColaboradorTitular(colaborador?.id),
                  aoMudar: (colaborador) => setState(() {
                    _alterado = true;
                    _colaboradorId = colaborador?.id;
                  }),
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Certificação',
                  controlador: _nome,
                  habilitado: !_enviando,
                  dica: 'Ex.: NR-35 Trabalho em Altura',
                  validador: validarNomeCertificacao,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Data de emissão',
                  controlador: _emissao,
                  habilitado: !_enviando,
                  dica: 'dd/mm/aaaa',
                  ajuda: 'Não pode ser posterior a hoje.',
                  teclado: TextInputType.number,
                  formatadores: const [MascaraData()],
                  validador: validarDataEmissao,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Data de vencimento',
                  controlador: _vencimento,
                  habilitado: !_enviando,
                  dica: 'dd/mm/aaaa',
                  ajuda: 'Deve ser posterior à emissão e a hoje.',
                  teclado: TextInputType.number,
                  formatadores: const [MascaraData()],
                  validador: (valor) =>
                      validarDataVencimento(valor, dataEmissao: _emissao.text),
                ),
                if (_falha != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  Aviso(
                    tom: TomAviso.perigo,
                    anunciar: true,
                    titulo: 'Não foi possível cadastrar a certificação',
                    mensagem: _falha,
                  ),
                ],
                const SizedBox(height: TokensDimensoes.space24),
                BotaoDeEnvio(
                  enviando: _enviando,
                  rotulo: 'Cadastrar certificação',
                  aoEnviar: _enviar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
