// Contrato do download dos relatórios (RF18, #326). A pré-visualização, que é leitura com cache
// offline, fica no provider de `data/relatorios_api.dart`.

import '../../../core/api/api_client.dart' show ArquivoBaixado;
import '../data/relatorio.dart';
import 'validacao_periodo.dart';

export '../../../core/api/api_client.dart' show ArquivoBaixado;

abstract interface class RelatorioRepository {
  /// Gestor de Segurança e Supervisor. Vai sempre ao servidor: o arquivo é gerado na hora e a
  /// emissão fica na trilha de auditoria. O nome vem do `Content-Disposition` ou, sem ele, do tipo,
  /// do período e do formato. Lança a falha da API para a tela mostrar a mensagem do backend.
  Future<ArquivoBaixado> baixar(
    TipoRelatorio tipo,
    Periodo periodo,
    FormatoRelatorio formato,
  );
}
