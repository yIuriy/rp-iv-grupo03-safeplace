// Definição da certificação ou do treinamento exigido para uma tarefa ou um EPI (UC02, exceção I;
// #192), exclusiva do Gestor de Segurança. O seletor do item segue o alvo: tarefas para TAREFA,
// EPIs para EPI. Trocar o alvo limpa o item escolhido.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../../epis/presentation/epi_picker.dart';
import '../../tarefas/data/tarefas_api.dart';
import '../../tarefas/presentation/tarefa_picker.dart';
import '../data/capacitacao.dart';
import '../data/capacitacoes_api.dart';
import '../domain/validacao_capacitacao.dart';
import 'componentes_capacitacao.dart';

Future<ExigenciaDefinida?> abrirFormularioExigencia(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<ExigenciaDefinida>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const FormularioExigenciaPage(),
    ),
  );
}

String mensagemDeExigencia(ExigenciaDefinida salva) =>
    'Exigência "${salva.nomeCapacitacao}" definida.';

class FormularioExigenciaPage extends ConsumerStatefulWidget {
  const FormularioExigenciaPage({super.key});

  @override
  ConsumerState<FormularioExigenciaPage> createState() =>
      _FormularioExigenciaPageState();
}

class _FormularioExigenciaPageState
    extends ConsumerState<FormularioExigenciaPage> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  TipoCapacitacao? _tipo;
  AlvoExigencia? _alvo;
  int? _alvoId;
  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _falha = null);
    if (!_form.currentState!.validate()) return;
    final dados = validarExigencia(
      RascunhoExigencia(
        nomeCapacitacao: _nome.text,
        tipo: _tipo,
        alvo: _alvo,
        alvoId: _alvoId,
      ),
    ).dados;
    if (dados == null) return;
    setState(() => _enviando = true);
    try {
      final salva = await ref
          .read(capacitacaoRepositoryProvider)
          .definirExigencia(dados);
      if (!mounted) return;
      invalidarCapacitacoes(ref);
      // A tarefa mostra as capacitações exigidas no detalhe dela.
      if (dados.alvo == AlvoExigencia.tarefa) {
        ref.invalidate(exigenciasProvider(dados.alvoId));
      }
      Navigator.of(context).pop<ExigenciaDefinida>(salva);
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
    final alvo = _alvo;
    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Definir exigência')),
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
                  'Quem não tiver a capacitação exigida em dia fica impedido de ser alocado na tarefa ou de receber o EPI.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.cores.textoSecundario),
                ),
                const SizedBox(height: TokensDimensoes.space24),
                CampoTexto(
                  rotulo: 'Certificação ou treinamento exigido',
                  controlador: _nome,
                  habilitado: habilitado,
                  ajuda: 'Use o mesmo nome do cadastro da certificação ou do treinamento.',
                  validador: validarNomeExigencia,
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoSelecao<TipoCapacitacao>(
                  rotulo: 'Tipo',
                  valor: _tipo,
                  habilitado: habilitado,
                  dica: 'Selecione',
                  opcoes: [
                    (
                      valor: TipoCapacitacao.certificacao,
                      rotulo: TipoCapacitacao.certificacao.rotulo,
                    ),
                    (
                      valor: TipoCapacitacao.treinamento,
                      rotulo: TipoCapacitacao.treinamento.rotulo,
                    ),
                  ],
                  validador: validarTipoCapacitacao,
                  aoMudar: (tipo) => setState(() => _tipo = tipo),
                ),
                const SizedBox(height: TokensDimensoes.space16),
                CampoSelecao<AlvoExigencia>(
                  rotulo: 'Exigida para',
                  valor: alvo,
                  habilitado: habilitado,
                  dica: 'Selecione',
                  opcoes: [
                    for (final opcao in AlvoExigencia.values)
                      (valor: opcao, rotulo: opcao.rotulo),
                  ],
                  validador: validarAlvoExigencia,
                  aoMudar: (novo) => setState(() {
                    if (novo != _alvo) _alvoId = null;
                    _alvo = novo;
                  }),
                ),
                if (alvo != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  switch (alvo) {
                    AlvoExigencia.tarefa => TarefaPicker(
                      key: const ValueKey(AlvoExigencia.tarefa),
                      tarefaId: _alvoId,
                      habilitado: habilitado,
                      validador: (tarefa) => validarAlvoId(alvo, tarefa?.id),
                      aoMudar: (tarefa) => setState(() => _alvoId = tarefa?.id),
                    ),
                    AlvoExigencia.epi => EpiPicker(
                      key: const ValueKey(AlvoExigencia.epi),
                      epiId: _alvoId,
                      habilitado: habilitado,
                      validador: (epi) => validarAlvoId(alvo, epi?.id),
                      aoMudar: (epi) => setState(() => _alvoId = epi?.id),
                    ),
                  },
                ],
                if (_falha != null) ...[
                  const SizedBox(height: TokensDimensoes.space16),
                  Aviso(
                    tom: TomAviso.perigo,
                    anunciar: true,
                    titulo: 'Não foi possível definir a exigência',
                    mensagem: _falha,
                  ),
                ],
                const SizedBox(height: TokensDimensoes.space24),
                BotaoDeEnvio(
                  enviando: _enviando,
                  rotulo: 'Definir exigência',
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
