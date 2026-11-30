// Tela de relatórios: pré-visualização, período vazio, período inválido recusado localmente,
// download salvo e compartilhado, falha do servidor, acesso dos dois perfis e modo offline.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/sessao/sessao.dart';
import 'package:safeplace/features/relatorios/presentation/relatorios_page.dart'
    show textoDownloadOffline, textoFalhaAoSalvar, tituloDownloadOffline;
import 'package:safeplace/shared/arquivos/arquivos_do_aparelho.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart' show ArmazenamentoCacheEmMemoria;
import 'apoio_relatorios.dart';

void main() {
  late ApiRelatoriosFalsa api;
  late ArquivosEmMemoria arquivos;

  setUp(() {
    api = ApiRelatoriosFalsa();
    arquivos = ArquivosEmMemoria();
  });

  Future<void> abrir(
    WidgetTester tester, {
    Sessao sessao = sessaoGestor,
    ArmazenamentoCache? cache,
  }) => abrirApp(
    tester,
    sessao: sessao,
    api: api,
    rota: '/relatorios',
    cache: cache,
    sobreposicoes: [arquivosDoAparelhoProvider.overrideWithValue(arquivos)],
  );

  /// A tela é uma lista: rola até o [alvo] ser montado e aparecer.
  Future<void> rolarAte(WidgetTester tester, Finder alvo) async {
    await tester.scrollUntilVisible(
      alvo,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  List<Requisicao> previas() =>
      api.recebidas.where((r) => r.metodo == 'GET').toList();

  testWidgets('abre sem consultar e pré-visualiza o ano corrente', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('Escolha o relatório e o período'), findsOneWidget);
    expect(api.recebidas, isEmpty);

    await tocar(tester, find.text('Pré-visualizar'));

    final ano = DateTime.now().year;
    expect(previas().single.caminho, '/relatorios/acidentes');
    expect(previas().single.consulta, {
      'inicio': '$ano-01-01',
      'fim': '$ano-12-31',
    });
    expect(find.text('Relatório de acidentes e incidentes'), findsOneWidget);
    expect(
      find.textContaining('Período de 01/01/2026 a 31/12/2026'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Total de ocorrências: 5'), findsOneWidget);
    expect(find.text('Gravidade'), findsOneWidget);
    expect(find.text('Alta'), findsOneWidget);
  });

  testWidgets('período sem dados mostra relatório vazio, sem erro', (
    tester,
  ) async {
    api.responder = (_) => relatorioVazioJson;
    await abrir(tester);
    await tocar(tester, find.text('Pré-visualizar'));

    expect(find.text('Nenhum registro neste período.'), findsOneWidget);
    expect(find.text('Nenhuma ocorrência no período.'), findsOneWidget);
    expect(
      find.text('Não foi possível carregar a pré-visualização.'),
      findsNothing,
    );
  });

  testWidgets('início depois do fim é recusado sem chamar a API', (
    tester,
  ) async {
    await abrir(tester);
    await tocar(tester, find.text('Personalizado'));
    await tester.enterText(campo('Data inicial'), '10/05/2026');
    await tester.enterText(campo('Data final'), '01/05/2026');

    await tocar(tester, find.text('Pré-visualizar'));
    expect(
      noCampo(
        'Data final',
        'A data inicial do período não pode ser posterior à data final.',
      ),
      findsOneWidget,
    );

    await tocar(tester, find.text('Baixar PDF'));
    expect(api.recebidas, isEmpty);
    expect(arquivos.salvos, isEmpty);
  });

  testWidgets('mês escolhido vira do primeiro ao último dia', (tester) async {
    await abrir(tester);
    await tocar(tester, find.text('Mensal'));
    await tester.enterText(campo('Mês'), '022028');
    await tocar(tester, find.text('Pré-visualizar'));

    expect(previas().single.consulta, {
      'inicio': '2028-02-01',
      'fim': '2028-02-29',
    });
  });

  testWidgets('troca o relatório pelo seletor', (tester) async {
    await abrir(tester);
    await tocar(tester, find.text('Acidentes e incidentes'));
    await tocar(tester, find.text('Áreas de maior risco').last);
    await tocar(tester, find.text('Pré-visualizar'));
    expect(previas().single.caminho, '/relatorios/areas-risco');
  });

  testWidgets('baixar PDF salva e abre o arquivo no leitor do sistema', (
    tester,
  ) async {
    await abrir(tester);
    await tocar(tester, find.text('Baixar PDF'));

    final download = api.recebidas.single;
    expect(download.caminho, '/relatorios/acidentes/arquivo');
    expect(download.consulta?['formato'], 'PDF');
    const caminho =
        '/documentos/relatorios/relatorio-acidentes-2026-01-01-a-2026-12-31.pdf';
    expect(arquivos.salvos[caminho], pdfFalso);
    expect(arquivos.abertos.single, (
      caminho: caminho,
      tipoConteudo: 'application/pdf',
    ));
    expect(arquivos.compartilhados, isEmpty);
    expect(
      find.text(
        'Relatório baixado: relatorio-acidentes-2026-01-01-a-2026-12-31.pdf.',
      ),
      findsOneWidget,
    );
    expect(find.text('O arquivo não abriu.'), findsNothing);

    // Abrir e compartilhar de novo usam o arquivo salvo, sem baixar outra vez.
    await tocar(tester, find.text('Abrir'));
    expect(arquivos.abertos, hasLength(2));
    await tocar(tester, find.text('Compartilhar'));
    expect(arquivos.compartilhados.single.caminho, caminho);
    expect(api.recebidas, hasLength(1));
  });

  testWidgets('CSV vai com o tipo sem o charset', (tester) async {
    api.baixador = (_) => ArquivoBaixado(
      bytes: pdfFalso,
      nome: 'relatorio.csv',
      tipoConteudo: 'text/csv;charset=UTF-8',
    );
    await abrir(tester);
    await tocar(tester, find.text('Baixar CSV'));

    expect(api.recebidas.single.consulta?['formato'], 'CSV');
    expect(arquivos.abertos.single.tipoConteudo, 'text/csv');
  });

  testWidgets('sem aplicativo para o formato, avisa e oferece compartilhar', (
    tester,
  ) async {
    arquivos.resultadoAoAbrir = ResultadoAbertura.semAplicativo;
    await abrir(tester);
    await tocar(tester, find.text('Baixar CSV'));

    expect(find.text('O arquivo não abriu.'), findsOneWidget);
    expect(
      find.textContaining(
        'Nenhum aplicativo deste aparelho abre arquivos CSV.',
      ),
      findsOneWidget,
    );
    await rolarAte(tester, find.text('Compartilhar'));
    await tocar(tester, find.text('Compartilhar'));
    expect(arquivos.compartilhados, hasLength(1));
  });

  testWidgets('falha do servidor mostra a mensagem do backend', (tester) async {
    api.baixador = (_) => throw falhaComMensagem(
      400,
      'O período do relatório pode ter no máximo um ano.',
    );
    await abrir(tester);
    await tocar(tester, find.text('Baixar PDF'));

    expect(find.text('O arquivo não foi gerado.'), findsOneWidget);
    expect(
      find.text('O período do relatório pode ter no máximo um ano.'),
      findsOneWidget,
    );
    expect(arquivos.salvos, isEmpty);
    expect(arquivos.abertos, isEmpty);
  });

  testWidgets('falha ao gravar no aparelho diz que o problema é o aparelho', (
    tester,
  ) async {
    arquivos.falhaAoSalvar = const FileSystemException('disco cheio');
    await abrir(tester);
    await tocar(tester, find.text('Baixar PDF'));

    expect(find.text(textoFalhaAoSalvar), findsOneWidget);
    expect(find.textContaining('Não foi possível gerar'), findsNothing);
    expect(arquivos.abertos, isEmpty);
  });

  testWidgets('Supervisor também emite relatórios', (tester) async {
    await abrir(tester, sessao: sessaoSupervisor);
    expect(find.text('Relatórios'), findsWidgets);
    await tocar(tester, find.text('Baixar PDF'));
    expect(arquivos.abertos, hasLength(1));
  });

  testWidgets('offline mostra a cópia local e desabilita o download', (
    tester,
  ) async {
    final cache = ArmazenamentoCacheEmMemoria();
    await abrir(tester, cache: cache);
    await tocar(tester, find.text('Pré-visualizar'));

    // Mesmo pedido, agora com o servidor fora do ar.
    api.responder = servidorFora;
    await abrir(tester, cache: cache);
    await tocar(tester, find.text('Pré-visualizar'));

    expect(botao<FilledButton>(tester, 'Baixar PDF').onPressed, isNull);
    expect(botao<FilledButton>(tester, 'Baixar CSV').onPressed, isNull);
    expect(find.text(tituloDownloadOffline), findsOneWidget);
    expect(find.text(textoDownloadOffline), findsOneWidget);
    await rolarAte(tester, find.text('Modo offline: exibindo dados locais'));
    await rolarAte(tester, find.text('Relatório de acidentes e incidentes'));
  });

  testWidgets(
    'offline antes de pré-visualizar: o download sem resposta desabilita os botões com aviso',
    (tester) async {
      api.baixador = (_) => throw const FalhaApi();
      await abrir(tester);
      await tocar(tester, find.text('Baixar PDF'));

      expect(find.text(tituloDownloadOffline), findsOneWidget);
      expect(find.text('O arquivo não foi gerado.'), findsNothing);
      expect(botao<FilledButton>(tester, 'Baixar PDF').onPressed, isNull);
      expect(botao<FilledButton>(tester, 'Baixar CSV').onPressed, isNull);

      // A conexão volta: "Tentar de novo" libera os botões.
      api.baixador = (_) => ArquivoBaixado(bytes: pdfFalso, nome: 'r.pdf');
      await tocar(tester, find.text('Tentar de novo'));
      expect(find.text(tituloDownloadOffline), findsNothing);
      await tocar(tester, find.text('Baixar PDF'));
      expect(arquivos.abertos, hasLength(1));
    },
  );

  testWidgets(
    'pré-visualização sem resposta e sem cópia local também desabilita',
    (tester) async {
      api.responder = servidorFora;
      await abrir(tester);
      await tocar(tester, find.text('Pré-visualizar'));

      expect(find.text(tituloDownloadOffline), findsOneWidget);
      expect(botao<FilledButton>(tester, 'Baixar PDF').onPressed, isNull);
      await rolarAte(
        tester,
        find.text('Não foi possível carregar a pré-visualização.'),
      );
    },
  );
}
