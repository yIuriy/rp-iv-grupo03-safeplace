// Chamadas de `/api/relatorios` (RF18, #326). A pré-visualização é leitura com cache offline
// somente leitura por conta (RNF08); o download vai sempre ao servidor.
//
// ```dart
// ref.watch(relatorioProvider((tipo: TipoRelatorio.acidentes, periodo: periodoDoAno(2026))))
// await ref.read(relatorioRepositoryProvider).baixar(tipo, periodo, FormatoRelatorio.pdf)
// ```
//
// Gestor de Segurança e Supervisor emitem os três relatórios (matriz do `SecurityConfig`).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_client_provider.dart';
import '../../../shared/offline/cache_offline.dart';
import '../domain/relatorio_repository.dart';
import '../domain/validacao_periodo.dart';
import 'relatorio.dart';

/// Relatório e período pedidos na tela. Record, para servir de chave do provider.
typedef PedidoRelatorio = ({TipoRelatorio tipo, Periodo periodo});

/// Nome do arquivo quando o servidor não manda o `Content-Disposition`, no mesmo padrão do backend.
String nomePadraoDoArquivo(
  TipoRelatorio tipo,
  Periodo periodo,
  FormatoRelatorio formato,
) =>
    'relatorio-${tipo.caminho}-${periodo.inicio}-a-${periodo.fim}.${formato.extensao}';

class RelatoriosApi implements RelatorioRepository {
  const RelatoriosApi(this._client);

  final ApiClient _client;

  @override
  Future<ArquivoBaixado> baixar(
    TipoRelatorio tipo,
    Periodo periodo,
    FormatoRelatorio formato,
  ) async {
    final arquivo = await _client.baixar(
      '/relatorios/${tipo.caminho}/arquivo',
      consulta: {
        'inicio': periodo.inicio,
        'fim': periodo.fim,
        'formato': formato.codigo,
      },
    );
    return ArquivoBaixado(
      bytes: arquivo.bytes,
      nome: arquivo.nome ?? nomePadraoDoArquivo(tipo, periodo, formato),
      tipoConteudo: arquivo.tipoConteudo ?? formato.tipoConteudo,
    );
  }
}

final relatorioRepositoryProvider = Provider<RelatorioRepository>(
  (ref) => RelatoriosApi(ref.read(apiClientProvider)),
);

/// Pré-visualização em JSON (`GET /relatorios/{tipo}?inicio=&fim=`).
final relatorioProvider = FutureProvider.autoDispose
    .family<Consultado<Relatorio>, PedidoRelatorio>(
      (ref, pedido) => consultarComCache(
        ref,
        chave:
            'relatorios/${pedido.tipo.caminho}?inicio=${pedido.periodo.inicio}&fim=${pedido.periodo.fim}',
        buscar: (api) => api.get(
          '/relatorios/${pedido.tipo.caminho}',
          consulta: {
            'inicio': pedido.periodo.inicio,
            'fim': pedido.periodo.fim,
          },
        ),
        ler: Relatorio.ler,
      ),
      retry: (_, _) => null,
    );
