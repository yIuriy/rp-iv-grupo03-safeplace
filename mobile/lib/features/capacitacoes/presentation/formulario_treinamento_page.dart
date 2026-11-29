// Registro de treinamento realizado por um ou mais colaboradores (RF10, UC02, #192), exclusivo do
// Gestor de Segurança. A validade em meses é opcional: sem ela o treinamento não vence (#116).

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formularios/data.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../../usuarios/presentation/colaborador_picker_multiplo.dart';
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import '../domain/validacao_capacitacao.dart';
import 'componentes_capacitacao.dart';

/// Abre o formulário em tela cheia. [colaboradorId] já deixa esse colaborador marcado.
Future<Treinamento?> abrirFormularioTreinamento(
  BuildContext context, {
  int? colaboradorId,
}) {
  return Navigator.of(context, rootNavigator: true).push<Treinamento>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FormularioTreinamentoPage(colaboradorId: colaboradorId),
    ),
  );
}

String mensagemDeTreinamento(Treinamento salvo) =>
    'Treinamento "${salvo.nome}" cadastrado.';

class FormularioTreinamentoPage extends ConsumerStatefulWidget {
  const FormularioTreinamentoPage({super.key, this.colaboradorId});

  final int? colaboradorId;

  @override
  ConsumerState<FormularioTreinamentoPage> createState() =>
      _FormularioTreinamentoPageState();
}

class _FormularioTreinamentoPageState
    extends ConsumerState<FormularioTreinamentoPage> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _conteudo = TextEditingController();
  final _instrutor = TextEditingController();
  final _realizacao = TextEditingController();
  final _cargaHoraria = TextEditingController();
  final _validade = TextEditingController();
  late List<int> _colaboradoresIds = [?widget.colaboradorId];
  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  @override
  void dispose() {
    for (final controlador in [
      _nome,
      _conteudo,
      _instrutor,
      _realizacao,
      _cargaHoraria,
      _validade,
    ]) {
      controlador.dispose();
    }
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _falha = null);
    if (!_form.currentState!.validate()) return;
    final dados = validarTreinamento(
      RascunhoTreinamento(
        nome: _nome.text,
        conteudo: _conteudo.text,
        instrutor: _instrutor.text,
        dataRealizacao: _realizacao.text,
        cargaHoraria: _cargaHoraria.text,
        validadeMeses: _validade.text,
        colaboradoresIds: _colaboradoresIds,
      ),
    ).dados;
    if (dados == null) return;
    setState(() => _enviando = true);
    try {
      final salvo = await ref
          .read(capacitacaoRepositoryProvider)
          .cadastrarTreinamento(dados);
      if (!mounted) return;
      invalidarCapacitacoes(ref);
      Navigator.of(context).pop<Treinamento>(salvo);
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
    final habilitado = !_enviando;
    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Registrar treinamento')),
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
                  'Um registro para todos os colaboradores que realizaram o treinamento. Só vencem os treinamentos cadastrados com validade.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.cores.textoSecundario),
                ),
                const SizedBox(height: TokensDimensoes.space24),
                CampoTexto(
                  rotulo: 'Treinamento',
                  controlador: _nome,
                  habilitado: habilitado,
                  dica: 'Ex.: NR-10 Segurança em Eletricidade',
                  validador: validarNomeTreinamento,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Conteúdo (opcional)',
                  controlador: _conteudo,
                  habilitado: habilitado,
                  linhas: 3,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Instrutor (opcional)',
                  controlador: _instrutor,
                  habilitado: habilitado,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Data de realização',
                  controlador: _realizacao,
                  habilitado: habilitado,
                  dica: 'dd/mm/aaaa',
                  ajuda: 'Não pode ser posterior a hoje.',
                  teclado: TextInputType.number,
                  formatadores: const [MascaraData()],
                  validador: validarDataRealizacao,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Carga horária em horas (opcional)',
                  controlador: _cargaHoraria,
                  habilitado: habilitado,
                  teclado: TextInputType.number,
                  formatadores: [FilteringTextInputFormatter.digitsOnly],
                  validador: validarCargaHoraria,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoTexto(
                  rotulo: 'Validade em meses (opcional)',
                  controlador: _validade,
                  habilitado: habilitado,
                  ajuda: 'Deixe em branco se o treinamento não vence.',
                  teclado: TextInputType.number,
                  formatadores: [FilteringTextInputFormatter.digitsOnly],
                  validador: validarValidadeMeses,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                ColaboradorPickerMultiplo(
                  rotulo: 'Colaboradores que realizaram',
                  colaboradoresIds: _colaboradoresIds,
                  habilitado: habilitado,
                  validador: (escolhidos) => validarColaboradoresTreinamento([
                    for (final colaborador in escolhidos ?? const [])
                      ?colaborador.id,
                  ]),
                  aoMudar: (escolhidos) => setState(() {
                    _alterado = true;
                    _colaboradoresIds = [
                      for (final colaborador in escolhidos) ?colaborador.id,
                    ];
                  }),
                ),
                if (_falha != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  Aviso(
                    tom: TomAviso.perigo,
                    anunciar: true,
                    titulo: 'Não foi possível cadastrar o treinamento',
                    mensagem: _falha,
                  ),
                ],
                const SizedBox(height: TokensDimensoes.space24),
                BotaoDeEnvio(
                  enviando: _enviando,
                  rotulo: 'Cadastrar treinamento',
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
