// Formulário de registro de inspeção de área de risco (RF09, US09, #323), exclusivo do Gestor de
// Segurança: data da inspeção (padrão hoje, não posterior a hoje) e checklist dinâmico de itens
// com conformidade e observações. Inspeção sem itens é recusada localmente.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../shared/formularios/data.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/guarda_de_descarte.dart';
import '../data/area_risco.dart';
import '../data/areas_risco_api.dart';
import '../data/inspecao.dart';
import '../domain/validacao_inspecao.dart';

/// Abre o formulário de registro de inspeção em tela cheia para [area].
Future<Inspecao?> abrirFormularioInspecao(
  BuildContext context, {
  required AreaRisco area,
}) {
  return Navigator.of(context, rootNavigator: true).push<Inspecao>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FormularioInspecaoPage(area: area),
    ),
  );
}

final descreverFalhaDeInspecao = criarDescritorDeFalha(
  porStatus: {
    403: fixa('Seu perfil não tem permissão para registrar inspeções.'),
    404: usarMensagemDaApi(
      'Área de risco não encontrada. Volte e recarregue a lista.',
    ),
  },
  padrao:
      'O servidor não confirmou o registro. Verifique a conexão e tente novamente.',
);

String mensagemAoRegistrarInspecao(Inspecao salva) {
  final data = salva.dataInspecao == null
      ? 'data não informada'
      : formatarData(salva.dataInspecao!);
  return 'Inspeção de $data registrada no histórico da área.';
}

class FormularioInspecaoPage extends ConsumerStatefulWidget {
  const FormularioInspecaoPage({super.key, required this.area});

  final AreaRisco area;

  @override
  ConsumerState<FormularioInspecaoPage> createState() =>
      _FormularioInspecaoPageState();
}

class _FormularioInspecaoPageState
    extends ConsumerState<FormularioInspecaoPage> {
  late final _data = TextEditingController(text: formatarData(hoje()));
  List<RascunhoItemInspecao> _itens = const [RascunhoItemInspecao(chave: 1)];
  int _proximaChave = 2;
  ErrosInspecao _erros = const ErrosInspecao();
  bool _enviando = false;
  bool _alterado = false;
  String? _falha;

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  void _adicionarItem() {
    setState(() {
      _alterado = true;
      _itens = [..._itens, RascunhoItemInspecao(chave: _proximaChave++)];
      if (_erros.itensGeral != null) {
        _erros = ErrosInspecao(
          dataInspecao: _erros.dataInspecao,
          itens: _erros.itens,
        );
      }
    });
  }

  void _alterarItem(
    int chave,
    RascunhoItemInspecao Function(RascunhoItemInspecao) atualizar,
  ) {
    setState(() {
      _alterado = true;
      _itens = [
        for (final item in _itens)
          item.chave == chave ? atualizar(item) : item,
      ];
      if (_erros.itens.containsKey(chave)) {
        final restantes = Map<int, ErrosItemInspecao>.of(_erros.itens)
          ..remove(chave);
        _erros = ErrosInspecao(
          dataInspecao: _erros.dataInspecao,
          itensGeral: _erros.itensGeral,
          itens: restantes,
        );
      }
    });
  }

  void _removerItem(int chave) {
    setState(() {
      _alterado = true;
      _itens = [
        for (final item in _itens)
          if (item.chave != chave) item,
      ];
      if (_erros.itens.containsKey(chave)) {
        final restantes = Map<int, ErrosItemInspecao>.of(_erros.itens)
          ..remove(chave);
        _erros = ErrosInspecao(
          dataInspecao: _erros.dataInspecao,
          itensGeral: _erros.itensGeral,
          itens: restantes,
        );
      }
    });
  }

  Future<void> _enviar() async {
    final validacao = validarInspecao(
      dataInspecao: _data.text,
      itens: _itens,
    );
    if (validacao.dados == null) {
      setState(() {
        _falha = null;
        _erros = validacao.erros;
      });
      return;
    }

    setState(() {
      _enviando = true;
      _falha = null;
      _erros = const ErrosInspecao();
    });

    final areaId = widget.area.id!;
    try {
      final salva = await ref
          .read(areaRiscoRepositoryProvider)
          .registrarInspecao(areaId, validacao.dados!);
      if (!mounted) return;
      ref.invalidate(inspecoesAreaProvider(areaId));
      Navigator.of(context).pop<Inspecao>(salva);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = descreverFalhaDeInspecao(erro);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.area;
    final identificacao = area.codigo ?? area.nome;
    final naoConformidades = _itens
        .where((item) => item.conformidade == false)
        .length;

    return GuardaDeDescarte(
      alterado: _alterado,
      enviando: _enviando,
      child: Scaffold(
        appBar: AppBar(title: Text('Registrar inspeção: $identificacao')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
            children: [
              Text(
                'A inspeção entra no histórico da área e não é alterada depois. Informe ao menos um item verificado.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.cores.textoSecundario,
                ),
              ),
              const SizedBox(height: TokensDimensoes.space24),
              CampoTexto(
                rotulo: 'Data da inspeção',
                controlador: _data,
                habilitado: !_enviando,
                dica: 'dd/mm/aaaa',
                ajuda:
                    'Dia em que a inspeção foi realizada; não pode ser posterior a hoje.',
                teclado: TextInputType.number,
                formatadores: const [MascaraData()],
                erroDoServidor: _erros.dataInspecao,
                aoMudar: (_) {
                  if (!_alterado || _erros.dataInspecao != null) {
                    setState(() {
                      _alterado = true;
                      _erros = ErrosInspecao(
                        itensGeral: _erros.itensGeral,
                        itens: _erros.itens,
                      );
                    });
                  }
                },
              ),
              const SizedBox(height: TokensDimensoes.space16),
              Semantics(
                liveRegion: true,
                child: Text(
                  '${_itens.length} ${_itens.length == 1 ? 'item no checklist' : 'itens no checklist'} · '
                  '${naoConformidades == 0 ? 'nenhuma não conformidade' : naoConformidades == 1 ? '1 não conformidade' : '$naoConformidades não conformidades'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: TokensDimensoes.space12),
              if (_erros.itensGeral != null) ...[
                Aviso(
                  tom: TomAviso.perigo,
                  anunciar: true,
                  titulo: 'Checklist sem itens',
                  mensagem: _erros.itensGeral,
                ),
                const SizedBox(height: TokensDimensoes.space12),
              ],
              for (var i = 0; i < _itens.length; i++) ...[
                _CartaoItemChecklist(
                  key: ValueKey(_itens[i].chave),
                  numero: i + 1,
                  item: _itens[i],
                  erros: _erros.itens[_itens[i].chave],
                  habilitado: !_enviando,
                  aoMudarDescricao: (texto) => _alterarItem(
                    _itens[i].chave,
                    (atual) => atual.copiarCom(descricao: texto),
                  ),
                  aoMudarConformidade: (conforme) => _alterarItem(
                    _itens[i].chave,
                    (atual) => atual.copiarCom(conformidade: conforme),
                  ),
                  aoMudarObservacoes: (texto) => _alterarItem(
                    _itens[i].chave,
                    (atual) => atual.copiarCom(observacoes: texto),
                  ),
                  aoRemover: () => _removerItem(_itens[i].chave),
                ),
                const SizedBox(height: TokensDimensoes.space12),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _enviando ? null : _adicionarItem,
                  icon: const Icon(Icons.add),
                  label: const Text('Adicionar item verificado'),
                ),
              ),
              if (_erros.temErro) ...[
                const SizedBox(height: TokensDimensoes.space16),
                const Aviso(
                  tom: TomAviso.perigo,
                  anunciar: true,
                  titulo: 'Confira os campos destacados',
                  mensagem:
                      'Os dados preenchidos foram mantidos. Corrija os campos indicados e envie novamente.',
                ),
              ],
              if (_falha != null) ...[
                const SizedBox(height: TokensDimensoes.space16),
                Aviso(
                  tom: TomAviso.perigo,
                  anunciar: true,
                  titulo: 'Não foi possível registrar a inspeção',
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
                label: const Text('Registrar inspeção'),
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
    );
  }
}

class _CartaoItemChecklist extends StatelessWidget {
  const _CartaoItemChecklist({
    super.key,
    required this.numero,
    required this.item,
    required this.habilitado,
    required this.aoMudarDescricao,
    required this.aoMudarConformidade,
    required this.aoMudarObservacoes,
    required this.aoRemover,
    this.erros,
  });

  final int numero;
  final RascunhoItemInspecao item;
  final ErrosItemInspecao? erros;
  final bool habilitado;
  final ValueChanged<String> aoMudarDescricao;
  final ValueChanged<bool> aoMudarConformidade;
  final ValueChanged<String> aoMudarObservacoes;
  final VoidCallback aoRemover;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(TokensDimensoes.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Item verificado $numero',
                    style: textos.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: habilitado ? aoRemover : null,
                  icon: const Icon(Icons.close),
                  label: Text('Remover item $numero'),
                ),
              ],
            ),
            const SizedBox(height: TokensDimensoes.space8),
            CampoTexto(
              rotulo: 'Norma ou referência avaliada',
              valorInicial: item.descricao,
              habilitado: habilitado,
              dica: 'Ex.: NR-26, sinalização de segurança',
              erroDoServidor: erros?.descricao,
              aoMudar: aoMudarDescricao,
            ),
            const SizedBox(height: TokensDimensoes.space12),
            Text('Resultado', style: textos.labelLarge),
            const SizedBox(height: TokensDimensoes.space8),
            Wrap(
              spacing: TokensDimensoes.space8,
              runSpacing: TokensDimensoes.space4,
              children: [
                ChoiceChip(
                  label: const Text('Conformidade'),
                  selected: item.conformidade == true,
                  onSelected: habilitado
                      ? (_) => aoMudarConformidade(true)
                      : null,
                ),
                ChoiceChip(
                  label: const Text('Não conformidade'),
                  selected: item.conformidade == false,
                  onSelected: habilitado
                      ? (_) => aoMudarConformidade(false)
                      : null,
                ),
              ],
            ),
            if (erros?.conformidade != null) ...[
              const SizedBox(height: TokensDimensoes.space4),
              Text(
                erros!.conformidade!,
                style: textos.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: TokensDimensoes.space12),
            CampoTexto(
              rotulo: 'Observações (opcional)',
              valorInicial: item.observacoes,
              habilitado: habilitado,
              linhas: 2,
              dica: 'Condições verificadas e descrição da não conformidade',
              aoMudar: aoMudarObservacoes,
            ),
          ],
        ),
      ),
    );
  }
}
