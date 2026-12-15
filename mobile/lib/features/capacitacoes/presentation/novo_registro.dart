// Escolha do cadastro do Gestor de Segurança (#325): certificação, treinamento ou exigência. Cada
// opção abre o formulário em tela cheia e, ao salvar, avisa o resultado na barra inferior.

import 'package:material_ui/material_ui.dart';

import '../../../shared/tema/tokens.g.dart';
import 'formulario_certificacao_page.dart';
import 'formulario_exigencia_page.dart';
import 'formulario_treinamento_page.dart';

enum NovoRegistro { certificacao, treinamento, exigencia }

/// Abre a lista das três opções e o formulário escolhido.
Future<void> escolherNovoRegistro(BuildContext context) async {
  final escolha = await showModalBottomSheet<NovoRegistro>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (contexto) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TokensDimensoes.layoutMobilePadding,
          ),
          child: Text(
            'Novo registro',
            style: Theme.of(contexto).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        ListTile(
          leading: const Icon(Icons.verified_outlined),
          title: const Text('Certificação'),
          subtitle: const Text('Emissão e vencimento de um colaborador'),
          onTap: () => Navigator.of(contexto).pop(NovoRegistro.certificacao),
        ),
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: const Text('Treinamento'),
          subtitle: const Text('Realizado por um ou mais colaboradores'),
          onTap: () => Navigator.of(contexto).pop(NovoRegistro.treinamento),
        ),
        ListTile(
          leading: const Icon(Icons.rule),
          title: const Text('Exigência'),
          subtitle: const Text('Capacitação exigida por uma tarefa ou um EPI'),
          onTap: () => Navigator.of(contexto).pop(NovoRegistro.exigencia),
        ),
        const SizedBox(height: TokensDimensoes.space16),
      ],
    ),
  );
  if (escolha == null || !context.mounted) return;
  await abrirNovoRegistro(context, escolha);
}

/// Abre o formulário de [registro] e, ao salvar, avisa o resultado. [colaboradorId] já deixa o
/// colaborador escolhido na certificação e no treinamento.
Future<void> abrirNovoRegistro(
  BuildContext context,
  NovoRegistro registro, {
  int? colaboradorId,
}) async {
  // Cada formulário devolve o registro salvo, ou nulo se a pessoa desistiu.
  final Future<String?> resultado = switch (registro) {
    NovoRegistro.certificacao => abrirFormularioCertificacao(
      context,
      colaboradorId: colaboradorId,
    ).then((salva) => salva == null ? null : mensagemDeCertificacao(salva)),
    NovoRegistro.treinamento => abrirFormularioTreinamento(
      context,
      colaboradorId: colaboradorId,
    ).then((salvo) => salvo == null ? null : mensagemDeTreinamento(salvo)),
    NovoRegistro.exigencia => abrirFormularioExigencia(
      context,
    ).then((salva) => salva == null ? null : mensagemDeExigencia(salva)),
  };
  final mensagem = await resultado;
  if (mensagem == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagem)));
}
