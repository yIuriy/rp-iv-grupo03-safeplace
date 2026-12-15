// Chamadas de relatórios: parâmetros do download, nome de reserva e cache da pré-visualização.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/api_client_provider.dart';
import 'package:safeplace/core/sessao/armazenamento_sessao.dart';
import 'package:safeplace/core/sessao/controlador_sessao.dart';
import 'package:safeplace/features/relatorios/data/relatorio.dart';
import 'package:safeplace/features/relatorios/data/relatorios_api.dart';
import 'package:safeplace/features/relatorios/domain/validacao_periodo.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_relatorios.dart';

void main() {
  final periodo = periodoDoAno(2026);

  test('baixa com tipo, período e formato na consulta', () async {
    final api = ApiRelatoriosFalsa();
    final arquivo = await RelatoriosApi(api)
        .baixar(TipoRelatorio.areasRisco, periodo, FormatoRelatorio.csv);

    final requisicao = api.recebidas.single;
    expect(requisicao.caminho, '/relatorios/areas-risco/arquivo');
    expect(requisicao.consulta, {
      'inicio': '2026-01-01',
      'fim': '2026-12-31',
      'formato': 'CSV',
    });
    expect(arquivo.bytes, pdfFalso);
  });

  test('sem nome nem tipo do servidor, usa o padrão do backend', () async {
    final api = ApiRelatoriosFalsa(
      baixador: (_) => ArquivoBaixado(bytes: pdfFalso),
    );
    final arquivo = await RelatoriosApi(api)
        .baixar(TipoRelatorio.treinamentos, periodo, FormatoRelatorio.pdf);
    expect(arquivo.nome, 'relatorio-treinamentos-2026-01-01-a-2026-12-31.pdf');
    expect(arquivo.tipoConteudo, 'application/pdf');
  });

  test('falha do servidor chega à tela', () async {
    final api = ApiRelatoriosFalsa(
      baixador: (_) => throw falhaHttp(400, {'message': 'Período inválido'}),
    );
    await expectLater(
      RelatoriosApi(api)
          .baixar(TipoRelatorio.acidentes, periodo, FormatoRelatorio.pdf),
      throwsA(isA<FalhaApi>().having((f) => f.status, 'status', 400)),
    );
  });

  test(
    'pré-visualização consulta o período e usa a cópia local sem conexão',
    () async {
      final api = ApiRelatoriosFalsa();
      final cache = ArmazenamentoCacheEmMemoria();
      ProviderContainer conteiner() => ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          armazenamentoCacheProvider.overrideWithValue(cache),
          armazenamentoSessaoProvider.overrideWithValue(
            ArmazenamentoSessaoEmMemoria(sessaoGestor),
          ),
        ],
      );
      final pedido = (tipo: TipoRelatorio.acidentes, periodo: periodo);

      final online = conteiner();
      addTearDown(online.dispose);
      await online.read(controladorSessaoProvider.future);
      final lido = await online.read(relatorioProvider(pedido).future);
      expect(lido.somenteLeitura, isFalse);
      expect(lido.dados.secoes, hasLength(2));
      expect(api.recebidas.single.caminho, '/relatorios/acidentes');
      expect(api.recebidas.single.consulta, {
        'inicio': '2026-01-01',
        'fim': '2026-12-31',
      });

      api.responder = (r) => throw const FalhaApi();
      final offline = conteiner();
      addTearDown(offline.dispose);
      await offline.read(controladorSessaoProvider.future);
      final copia = await offline.read(relatorioProvider(pedido).future);
      expect(copia.somenteLeitura, isTrue);
      expect(copia.dados.titulo, 'Relatório de acidentes e incidentes');
    },
  );
}
