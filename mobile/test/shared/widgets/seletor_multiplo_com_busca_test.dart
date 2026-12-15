import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/shared/widgets/seletor_multiplo_com_busca.dart';

import '../apoio_tema.dart';

void main() {
  const pessoas = ['João da Silva', 'Joana Ribeiro', 'Ana Souza'];

  Widget seletor({
    required ValueChanged<List<String>> aoMudar,
    List<String> valor = const [],
    FormFieldValidator<List<String>>? validador,
  }) => SeletorMultiploComBusca<String>(
    rotulo: 'Colaboradores',
    opcoes: pessoas,
    valor: valor,
    descrever: (p) => p,
    identificar: (p) => p,
    aoMudar: aoMudar,
    validator: validador,
  );

  testWidgets('busca ignora acentos e marca vários na ordem da lista', (
    tester,
  ) async {
    List<String>? escolhidos;
    await montarComTema(tester, seletor(aoMudar: (l) => escolhidos = l));

    await tester.tap(find.text('Toque para escolher'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Ana Souza'));
    await tester.enterText(find.widgetWithText(TextField, 'Buscar'), 'joao');
    await tester.pumpAndSettle();
    expect(find.text('1 resultado · 1 selecionado'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'João da Silva'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Concluir (2)'));
    await tester.pumpAndSettle();

    expect(escolhidos, ['João da Silva', 'Ana Souza']);
    expect(find.text('João da Silva, Ana Souza'), findsOneWidget);
    expect(find.text('2 selecionados'), findsOneWidget);
  });

  testWidgets('fechar sem concluir mantém a escolha anterior', (tester) async {
    var chamadas = 0;
    await montarComTema(
      tester,
      seletor(aoMudar: (_) => chamadas++, valor: const ['Ana Souza']),
    );

    await tester.tap(find.text('Ana Souza'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Joana Ribeiro'));
    await tester.pumpAndSettle();
    // Fecha a lista pelo fundo, sem "Concluir".
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(chamadas, 0);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('1 selecionado'), findsOneWidget);
  });

  testWidgets('valida no envio do formulário', (tester) async {
    final formulario = GlobalKey<FormState>();
    await montarComTema(
      tester,
      Form(
        key: formulario,
        child: seletor(
          aoMudar: (_) {},
          validador: (l) =>
              (l ?? const []).isEmpty ? 'Selecione ao menos um.' : null,
        ),
      ),
    );

    expect(formulario.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Selecione ao menos um.'), findsOneWidget);
  });
}
