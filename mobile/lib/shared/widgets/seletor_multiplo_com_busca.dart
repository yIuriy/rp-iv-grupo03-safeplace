import 'package:material_ui/material_ui.dart';

import '../tema/tokens.g.dart';
import 'estados.dart';
import 'seletor_com_busca.dart' show normalizarBusca;

/// Escolha de vários itens numa lista longa (#325), como os colaboradores que realizaram um
/// treinamento. É o par do `SeletorComBusca`: o campo mostra quantos e quais foram escolhidos e,
/// ao tocar, abre uma lista com busca (ignora maiúsculas e acentos) e uma caixa de marcação por
/// item. A escolha só vale ao tocar em "Concluir"; fechar a lista mantém a anterior.
///
/// Participa do `Form` como qualquer campo. [identificar] dá a chave estável de cada item, para a
/// marcação sobreviver quando a lista chega de novo da API com objetos novos.
class SeletorMultiploComBusca<T> extends FormField<List<T>> {
  SeletorMultiploComBusca({
    super.key,
    required String rotulo,
    required List<T> opcoes,
    required String Function(T) descrever,
    required Object Function(T) identificar,
    required ValueChanged<List<T>> aoMudar,
    String Function(T)? detalhar,
    String Function(T)? termosDeBusca,
    List<T> valor = const [],
    String? ajuda,
    String dica = 'Toque para escolher',
    String rotuloBusca = 'Buscar',
    super.validator,
    bool habilitado = true,
    bool carregando = false,
    String? falha,
  }) : super(
         initialValue: valor,
         enabled: habilitado && !carregando && falha == null,
         builder: (estado) {
           final contexto = estado.context;
           final selecionados = estado.value ?? const [];
           final ativo = estado.widget.enabled;

           Future<void> abrir() async {
             final escolhidos = await showModalBottomSheet<List<T>>(
               context: contexto,
               isScrollControlled: true,
               useSafeArea: true,
               showDragHandle: true,
               builder: (_) => _ListaMultiplaComBusca<T>(
                 titulo: rotulo,
                 rotuloBusca: rotuloBusca,
                 opcoes: opcoes,
                 descrever: descrever,
                 identificar: identificar,
                 detalhar: detalhar,
                 termosDeBusca: termosDeBusca,
                 marcados: {for (final item in selecionados) identificar(item)},
               ),
             );
             if (escolhidos != null) {
               estado.didChange(escolhidos);
               aoMudar(escolhidos);
             }
           }

           final quantidade = selecionados.length;
           final resumo = quantidade == 0
               ? null
               : quantidade == 1
               ? '1 selecionado'
               : '$quantidade selecionados';
           final texto = carregando
               ? 'Carregando...'
               : quantidade == 0
               ? dica
               : selecionados.map(descrever).join(', ');
           return Semantics(
             button: true,
             enabled: ativo,
             label: rotulo,
             value: resumo == null
                 ? 'Nenhum selecionado'
                 : '$resumo: ${selecionados.map(descrever).join(', ')}',
             excludeSemantics: true,
             child: InkWell(
               onTap: ativo ? abrir : null,
               borderRadius: BorderRadius.circular(TokensDimensoes.radius8),
               child: InputDecorator(
                 isEmpty: false,
                 decoration: InputDecoration(
                   labelText: rotulo,
                   helperText: ajuda ?? resumo,
                   errorText: falha ?? estado.errorText,
                   enabled: ativo,
                   fillColor: ativo ? null : TokensCores.controlDisabledBg,
                   suffixIcon: const Icon(Icons.arrow_drop_down),
                 ),
                 child: Text(
                   texto,
                   maxLines: 2,
                   overflow: TextOverflow.ellipsis,
                   style: TextStyle(
                     color: quantidade == 0 ? TokensCores.textSecondary : null,
                   ),
                 ),
               ),
             ),
           );
         },
       );
}

class _ListaMultiplaComBusca<T> extends StatefulWidget {
  const _ListaMultiplaComBusca({
    required this.titulo,
    required this.rotuloBusca,
    required this.opcoes,
    required this.descrever,
    required this.identificar,
    required this.detalhar,
    required this.termosDeBusca,
    required this.marcados,
  });

  final String titulo;
  final String rotuloBusca;
  final List<T> opcoes;
  final String Function(T) descrever;
  final Object Function(T) identificar;
  final String Function(T)? detalhar;
  final String Function(T)? termosDeBusca;
  final Set<Object> marcados;

  @override
  State<_ListaMultiplaComBusca<T>> createState() =>
      _ListaMultiplaComBuscaState<T>();
}

class _ListaMultiplaComBuscaState<T> extends State<_ListaMultiplaComBusca<T>> {
  String _termo = '';
  late final Set<Object> _marcados = {...widget.marcados};

  void _alternar(T opcao) => setState(() {
    final chave = widget.identificar(opcao);
    if (!_marcados.remove(chave)) _marcados.add(chave);
  });

  /// Devolve os marcados na ordem da lista de opções.
  void _concluir() => Navigator.of(context).pop<List<T>>([
    for (final opcao in widget.opcoes)
      if (_marcados.contains(widget.identificar(opcao))) opcao,
  ]);

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final termo = normalizarBusca(_termo);
    final filtradas = widget.opcoes.where((opcao) {
      if (termo.isEmpty) return true;
      final texto =
          '${widget.descrever(opcao)} ${widget.detalhar?.call(opcao) ?? ''} '
          '${widget.termosDeBusca?.call(opcao) ?? ''}';
      return normalizarBusca(texto).contains(termo);
    }).toList();
    final quantidade = _marcados.length;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TokensDimensoes.layoutMobilePadding,
              ),
              child: Text(widget.titulo, style: textos.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.all(
                TokensDimensoes.layoutMobilePadding,
              ),
              child: TextField(
                onChanged: (valor) => setState(() => _termo = valor),
                decoration: InputDecoration(
                  labelText: widget.rotuloBusca,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: TokensDimensoes.layoutMobilePadding,
                ),
                child: Text(
                  '${filtradas.length == 1 ? '1 resultado' : '${filtradas.length} resultados'} · '
                  '${quantidade == 1 ? '1 selecionado' : '$quantidade selecionados'}',
                  style: textos.bodySmall,
                ),
              ),
            ),
            Expanded(
              child: filtradas.isEmpty
                  ? const EstadoVazio(
                      titulo: 'Nada encontrado',
                      descricao: 'Confira o que foi digitado ou busque por outro termo.',
                    )
                  : ListView.builder(
                      itemCount: filtradas.length,
                      itemBuilder: (_, indice) {
                        final opcao = filtradas[indice];
                        return CheckboxListTile(
                          value: _marcados.contains(widget.identificar(opcao)),
                          onChanged: (_) => _alternar(opcao),
                          title: Text(widget.descrever(opcao)),
                          subtitle: widget.detalhar == null
                              ? null
                              : Text(widget.detalhar!(opcao)),
                          controlAffinity: ListTileControlAffinity.leading,
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(
                TokensDimensoes.layoutMobilePadding,
              ),
              child: FilledButton.icon(
                onPressed: _concluir,
                icon: const Icon(Icons.check),
                label: Text(
                  quantidade == 0 ? 'Concluir' : 'Concluir ($quantidade)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
