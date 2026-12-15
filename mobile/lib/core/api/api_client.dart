import 'dart:typed_data';

/// Rota pública de login. O interceptador não trata o 401 dela como sessão expirada.
const caminhoDoLogin = '/auth/login';

/// Porta HTTP das features. Caminhos são relativos a `/api` (ex.: `client.get('/epis')`).
///
/// Cada método devolve o corpo JSON ainda sem tipo, para o `X.ler` da feature, e lança
/// [FalhaApi] em qualquer falha. As features não conhecem a biblioteca HTTP usada por baixo.
abstract interface class ApiClient {
  Future<Object?> get(String caminho, {Map<String, Object?>? consulta});
  Future<Object?> post(String caminho, {Object? corpo});
  Future<Object?> put(String caminho, {Object? corpo});
  Future<Object?> patch(String caminho, {Object? corpo});
  Future<Object?> delete(String caminho);

  /// GET de um arquivo (relatórios em CSV ou PDF, #326): devolve os bytes como vieram, com o nome
  /// do `Content-Disposition` e o `Content-Type`. Em falha, o corpo JSON de erro vai lido na
  /// [FalhaApi], como nos outros métodos.
  Future<ArquivoBaixado> baixar(
    String caminho, {
    Map<String, Object?>? consulta,
  });
}

/// Arquivo recebido da API. [nome] e [tipoConteudo] ficam nulos quando o servidor não os informa.
class ArquivoBaixado {
  const ArquivoBaixado({required this.bytes, this.nome, this.tipoConteudo});

  final Uint8List bytes;
  final String? nome;
  final String? tipoConteudo;
}

/// Nome do arquivo no `Content-Disposition` (`attachment; filename="x.pdf"`). Prefere o
/// `filename*=UTF-8''...` quando vier, porque é o que carrega acentos. Sem nome, `null`.
String? nomeDoContentDisposition(String? cabecalho) {
  if (cabecalho == null) return null;
  final estendido = RegExp(
    r"filename\*\s*=\s*[^']*'[^']*'([^;]+)",
    caseSensitive: false,
  ).firstMatch(cabecalho);
  if (estendido != null) {
    try {
      return _semCaminho(Uri.decodeComponent(estendido[1]!.trim()));
    } on ArgumentError {
      // Codificação quebrada: tenta o filename simples.
    }
  }
  final simples = RegExp(
    r'filename\s*=\s*"?([^";]+)"?',
    caseSensitive: false,
  ).firstMatch(cabecalho);
  return simples == null ? null : _semCaminho(simples[1]!.trim());
}

/// O nome vem do servidor e vira arquivo no aparelho: nada de pastas nem `..` no caminho.
String? _semCaminho(String nome) {
  final base = nome.split(RegExp(r'[/\\]')).last.trim();
  return base.isEmpty || base == '.' || base == '..' ? null : base;
}

/// Falha de uma chamada à API. [status] nulo indica que o servidor não respondeu (rede, timeout).
class FalhaApi implements Exception {
  const FalhaApi({this.status, this.corpo, this.causa});

  final int? status;

  /// Corpo da resposta de erro, normalmente `{timestamp, status, error, message}`. Alguns 409 e
  /// 422 trazem campos extras (duplicidade de empréstimo, motivos de bloqueio).
  final Object? corpo;

  /// Erro original, para log.
  final Object? causa;

  bool get semResposta => status == null;

  @override
  String toString() =>
      'FalhaApi(status: $status, corpo: $corpo, causa: $causa)';
}
