// Cadastros do Gestor de Segurança: certificação (vencimento anterior à emissão recusado),
// treinamento com vários colaboradores e exigência com o seletor que segue o alvo (tarefas para
// TAREFA, EPIs para EPI).

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';

import '../../apoio.dart';
import 'apoio_capacitacoes.dart';

void main() {
  late ApiUsuariosFalsa api;

  Object? responder(Requisicao r) => switch ((r.metodo, r.caminho)) {
    ('POST', '/capacitacoes/certificacoes') => {
      'id': 30,
      'nome': (r.corpo! as Map)['nome'],
      'status': 'EM_DIA',
      'dataEmissao': (r.corpo! as Map)['dataEmissao'],
      'dataVencimento': (r.corpo! as Map)['dataVencimento'],
    },
    ('POST', '/capacitacoes/treinamentos') => {
      'id': 31,
      'nome': (r.corpo! as Map)['nome'],
      'dataRealizacao': (r.corpo! as Map)['dataRealizacao'],
      'status': 'REALIZADO',
    },
    ('POST', '/capacitacoes/exigencias') => {'id': 32, ...(r.corpo! as Map)},
    _ => responderCapacitacoes(r),
  };

  setUp(() => api = ApiUsuariosFalsa(responder));

  Iterable<Requisicao> posts() =>
      api.recebidas.where((r) => r.metodo == 'POST');

  Future<void> abrirRegistro(WidgetTester tester, String opcao) async {
    await abrirApp(
      tester,
      sessao: sessaoGestor,
      api: api,
      rota: '/capacitacoes',
    );
    await tocar(tester, find.text('Novo registro'));
    await tocar(tester, find.text(opcao));
  }

  /// Abre o seletor de rótulo [rotulo] e toca na opção [nome].
  Future<void> escolher(WidgetTester tester, String rotulo, String nome) async {
    await tocar(tester, find.bySemanticsLabel(rotulo));
    await tester.tap(
      find.descendant(of: find.byType(ListTile), matching: find.text(nome)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> escolherNaLista<T>(
    WidgetTester tester,
    String rotulo,
    String opcao,
  ) async {
    await tocar(
      tester,
      find.widgetWithText(DropdownButtonFormField<T>, rotulo),
    );
    await tocar(tester, find.text(opcao).last);
  }

  group('certificação', () {
    testWidgets('vencimento anterior à emissão é recusado antes do envio', (
      tester,
    ) async {
      await abrirRegistro(tester, 'Certificação');

      await tocar(tester, find.text('Cadastrar certificação'));
      expect(find.text('Selecione o colaborador titular.'), findsOneWidget);
      expect(
        noCampo('Certificação', 'Informe o nome da certificação.'),
        findsOneWidget,
      );
      expect(
        noCampo('Data de emissão', 'Informe a data de emissão.'),
        findsOneWidget,
      );
      expect(
        noCampo('Data de vencimento', 'Informe a data de vencimento.'),
        findsOneWidget,
      );

      await escolher(tester, 'Colaborador titular', 'João da Silva');
      await tester.enterText(
        campo('Certificação'),
        ' NR-35 Trabalho em Altura ',
      );
      await tester.enterText(campo('Data de emissão'), diaRelativo(-10));
      await tester.enterText(campo('Data de vencimento'), diaRelativo(-20));
      await tocar(tester, find.text('Cadastrar certificação'));

      expect(
        noCampo(
          'Data de vencimento',
          'A data de vencimento deve ser posterior à de emissão.',
        ),
        findsOneWidget,
      );
      expect(posts(), isEmpty);

      await tester.enterText(campo('Data de vencimento'), diaRelativo(365));
      final antes = api.chamadas('GET', '/capacitacoes/colaboradores').length;
      await tocar(tester, find.text('Cadastrar certificação'));

      expect(posts().single.corpo, {
        'nome': 'NR-35 Trabalho em Altura',
        'dataEmissao': isoRelativo(-10),
        'dataVencimento': isoRelativo(365),
        'colaboradorId': 10,
      });
      expect(
        find.text('Certificação "NR-35 Trabalho em Altura" cadastrada.'),
        findsOneWidget,
      );
      // A lista é consultada de novo depois do cadastro.
      expect(
        api.chamadas('GET', '/capacitacoes/colaboradores').length,
        greaterThan(antes),
      );
    });

    testWidgets('400 do servidor mostra a mensagem e mantém o formulário', (
      tester,
    ) async {
      api.responder = (r) => r.metodo == 'POST'
          ? throw falhaComMensagem(
              400,
              'Data de emissão não pode ser posterior à data de vencimento.',
            )
          : responder(r);
      await abrirRegistro(tester, 'Certificação');

      await escolher(tester, 'Colaborador titular', 'Ana Souza');
      await tester.enterText(campo('Certificação'), 'NR-10');
      await tester.enterText(campo('Data de emissão'), diaRelativo(-1));
      await tester.enterText(campo('Data de vencimento'), diaRelativo(30));
      await tocar(tester, find.text('Cadastrar certificação'));

      expect(
        find.text('Não foi possível cadastrar a certificação'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Data de emissão não pode ser posterior à data de vencimento.',
        ),
        findsOneWidget,
      );
      expect(find.text('Registrar certificação'), findsOneWidget);
    });

    testWidgets('no detalhe, o colaborador já vem escolhido', (tester) async {
      await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/capacitacoes/10',
      );

      await tocar(tester, find.text('Registrar certificação'));
      // O seletor exclui a semântica interna, então a escolha aparece no valor.
      final seletor = tester.getSemantics(
        find.bySemanticsLabel('Colaborador titular'),
      );
      expect(seletor.value, 'João da Silva');

      await tester.enterText(campo('Certificação'), 'NR-33');
      await tester.enterText(campo('Data de emissão'), diaRelativo(0));
      await tester.enterText(campo('Data de vencimento'), diaRelativo(1));
      await tocar(tester, find.text('Cadastrar certificação'));
      expect((posts().single.corpo! as Map)['colaboradorId'], 10);
    });
  });

  testWidgets('treinamento registra vários colaboradores de uma vez', (
    tester,
  ) async {
    await abrirRegistro(tester, 'Treinamento');

    await tocar(tester, find.text('Cadastrar treinamento'));
    expect(
      noCampo('Treinamento', 'Informe o nome do treinamento.'),
      findsOneWidget,
    );
    expect(find.text('Selecione ao menos um colaborador.'), findsOneWidget);

    await tester.enterText(campo('Treinamento'), 'Solda segura');
    await tester.enterText(campo('Instrutor (opcional)'), ' Carlos Mendes ');
    await tester.enterText(campo('Data de realização'), diaRelativo(0));
    await tester.enterText(campo('Carga horária em horas (opcional)'), '8');

    await tocar(tester, find.bySemanticsLabel('Colaboradores que realizaram'));
    // Colaborador inativo não é oferecido.
    expect(find.text('Bruno Lima'), findsNothing);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'João da Silva'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Ana Souza'));
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Concluir (2)'));
    expect(find.text('2 selecionados'), findsOneWidget);

    await tocar(tester, find.text('Cadastrar treinamento'));
    expect(posts().single.corpo, {
      'nome': 'Solda segura',
      'instrutor': 'Carlos Mendes',
      'dataRealizacao': isoRelativo(0),
      'cargaHoraria': 8,
      'colaboradoresIds': [10, 11],
    });
    expect(find.text('Treinamento "Solda segura" cadastrado.'), findsOneWidget);
  });

  testWidgets('treinamento recusa realização no futuro', (tester) async {
    await abrirRegistro(tester, 'Treinamento');

    await tester.enterText(campo('Data de realização'), diaRelativo(1));
    await tocar(tester, find.text('Cadastrar treinamento'));
    expect(
      noCampo(
        'Data de realização',
        'A data de realização não pode ser posterior a hoje.',
      ),
      findsOneWidget,
    );
    expect(posts(), isEmpty);
  });

  group('exigência', () {
    testWidgets('alvo TAREFA lista tarefas e alvo EPI lista EPIs', (
      tester,
    ) async {
      await abrirRegistro(tester, 'Exigência');

      await tester.enterText(
        campo('Certificação ou treinamento exigido'),
        'NR-35 Trabalho em Altura',
      );
      await escolherNaLista<TipoCapacitacao>(tester, 'Tipo', 'Certificação');
      await escolherNaLista<AlvoExigencia>(tester, 'Exigida para', 'Tarefa');

      await tocar(tester, find.bySemanticsLabel('Tarefa'));
      expect(
        find.text('Solda em altura na estrutura metálica'),
        findsOneWidget,
      );
      expect(find.text('Limpeza do almoxarifado'), findsOneWidget);
      expect(find.text('Cinto paraquedista'), findsNothing);
      await tester.tap(find.text('Solda em altura na estrutura metálica'));
      await tester.pumpAndSettle();

      // Trocar o alvo limpa a tarefa escolhida e troca a lista.
      await escolherNaLista<AlvoExigencia>(tester, 'Exigida para', 'EPI');
      await tocar(
        tester,
        find.widgetWithText(FilledButton, 'Definir exigência'),
      );
      expect(find.text('Selecione o EPI.'), findsOneWidget);
      expect(posts(), isEmpty);

      await tocar(tester, find.bySemanticsLabel('EPI'));
      expect(find.text('Cinto paraquedista'), findsOneWidget);
      expect(find.text('Luva de vaqueta'), findsOneWidget);
      expect(find.text('Solda em altura na estrutura metálica'), findsNothing);
      await tester.tap(find.text('Cinto paraquedista'));
      await tester.pumpAndSettle();

      await tocar(
        tester,
        find.widgetWithText(FilledButton, 'Definir exigência'),
      );
      expect(posts().single.corpo, {
        'nomeCapacitacao': 'NR-35 Trabalho em Altura',
        'tipoCapacitacao': 'CERTIFICACAO',
        'alvo': 'EPI',
        'alvoId': 5,
      });
      expect(
        find.text('Exigência "NR-35 Trabalho em Altura" definida.'),
        findsOneWidget,
      );
    });

    testWidgets('exigência para tarefa envia o id da tarefa', (tester) async {
      await abrirRegistro(tester, 'Exigência');

      await tocar(
        tester,
        find.widgetWithText(FilledButton, 'Definir exigência'),
      );
      expect(
        find.text(
          'Indique se a exigência é de certificação ou de treinamento.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Indique se a exigência vale para uma tarefa ou para um EPI.',
        ),
        findsOneWidget,
      );

      await tester.enterText(
        campo('Certificação ou treinamento exigido'),
        'Solda segura',
      );
      await escolherNaLista<TipoCapacitacao>(tester, 'Tipo', 'Treinamento');
      await escolherNaLista<AlvoExigencia>(tester, 'Exigida para', 'Tarefa');
      await escolher(tester, 'Tarefa', 'Limpeza do almoxarifado');
      await tocar(
        tester,
        find.widgetWithText(FilledButton, 'Definir exigência'),
      );

      expect(posts().single.corpo, {
        'nomeCapacitacao': 'Solda segura',
        'tipoCapacitacao': 'TREINAMENTO',
        'alvo': 'TAREFA',
        'alvoId': 2,
      });
    });
  });
}
