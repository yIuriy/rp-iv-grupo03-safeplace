import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/dio_api_client.dart';

import '../apoio.dart';

void main() {
  late String? token;
  late int expiracoes;

  DioApiClient cliente(AdaptadorFalso adaptador) => DioApiClient(
    tokenAtual: () => token,
    aoExpirar: () => expiracoes++,
    baseUrl: 'http://api.teste/api',
    adaptador: adaptador,
  );

  Matcher falhaCom(int? status) =>
      throwsA(isA<FalhaApi>().having((f) => f.status, 'status', status));

  setUp(() {
    token = 'abc';
    expiracoes = 0;
  });

  test('devolve o corpo JSON e envia a consulta', () async {
    final adaptador = AdaptadorFalso((_) => (200, [1, 2]));
    final dados = await cliente(adaptador)
        .get('/epis', consulta: {'nivelPerigo': 'ALTO'});
    expect(dados, [1, 2]);
    expect(adaptador.recebidas.single.queryParameters, {'nivelPerigo': 'ALTO'});
  });

  test('anexa o Bearer da sessão atual', () async {
    final adaptador = AdaptadorFalso((_) => (200, []));
    await cliente(adaptador).get('/epis');
    expect(adaptador.recebidas.single.headers['Authorization'], 'Bearer abc');
  });

  test('sem sessão, não envia Authorization', () async {
    token = null;
    final adaptador = AdaptadorFalso((_) => (200, []));
    await cliente(adaptador).get('/epis');
    expect(
      adaptador.recebidas.single.headers.containsKey('Authorization'),
      isFalse,
    );
  });

  test('falha HTTP vira FalhaApi com status e corpo', () async {
    final api = cliente(
      AdaptadorFalso((_) => (409, {'message': 'CPF já cadastrado'})),
    );
    await expectLater(
      api.post('/usuarios/colaboradores'),
      throwsA(
        isA<FalhaApi>().having((f) => f.status, 'status', 409).having(
          (f) => f.corpo,
          'corpo',
          {'message': 'CPF já cadastrado'},
        ),
      ),
    );
  });

  test('falha de rede vira FalhaApi sem resposta', () async {
    final api = cliente(
      AdaptadorFalso((_) => throw const SocketException('recusada')),
    );
    await expectLater(api.get('/epis'), falhaCom(null));
  });

  test('401 fora do login expira a sessão e repassa a falha', () async {
    final api = cliente(AdaptadorFalso((_) => (401, {'status': 401})));
    await expectLater(api.get('/epis'), falhaCom(401));
    expect(expiracoes, 1);
  });

  test('401 do login é senha errada, não sessão expirada', () async {
    final api = cliente(AdaptadorFalso((_) => (401, {'status': 401})));
    await expectLater(api.post(caminhoDoLogin), falhaCom(401));
    expect(expiracoes, 0);
  });

  test('403 não expira a sessão', () async {
    final api = cliente(AdaptadorFalso((_) => (403, {'status': 403})));
    await expectLater(api.get('/usuarios'), falhaCom(403));
    expect(expiracoes, 0);
  });

  group('baixar', () {
    test('devolve os bytes, o nome do Content-Disposition e o tipo', () async {
      final pdf = Uint8List.fromList(utf8.encode('%PDF-1.7'));
      final adaptador = AdaptadorFalso(
        (_) => (
          200,
          RespostaBinaria(
            pdf,
            cabecalhos: {
              'content-type': 'application/pdf',
              'content-disposition': 'attachment; filename="relatorio-acidentes-2026-01-01-a-2026-12-31.pdf"',
            },
          ),
        ),
      );

      final arquivo = await cliente(
        adaptador,
      ).baixar('/relatorios/acidentes/arquivo', consulta: {'formato': 'PDF'});

      expect(arquivo.bytes, pdf);
      expect(arquivo.nome, 'relatorio-acidentes-2026-01-01-a-2026-12-31.pdf');
      expect(arquivo.tipoConteudo, 'application/pdf');
      expect(adaptador.recebidas.single.queryParameters, {'formato': 'PDF'});
      expect(adaptador.recebidas.single.headers['Authorization'], 'Bearer abc');
    });

    test('sem cabeçalhos, nome e tipo ficam nulos', () async {
      final adaptador = AdaptadorFalso(
        (_) => (200, RespostaBinaria(Uint8List.fromList([1, 2, 3]))),
      );
      final arquivo = await cliente(adaptador).baixar('/arquivo');
      expect(arquivo.bytes, [1, 2, 3]);
      expect(arquivo.nome, isNull);
      expect(arquivo.tipoConteudo, isNull);
    });

    test('erro em bytes volta a ser o JSON do backend', () async {
      final corpo = utf8.encode(
        jsonEncode({
          'status': 400,
          'message': 'O período do relatório pode ter no máximo um ano.',
        }),
      );
      final api = cliente(
        AdaptadorFalso(
          (_) => (400, RespostaBinaria(Uint8List.fromList(corpo))),
        ),
      );
      await expectLater(
        api.baixar('/relatorios/acidentes/arquivo'),
        throwsA(
          isA<FalhaApi>()
              .having((f) => f.status, 'status', 400)
              .having(
                (f) => (f.corpo as Map)['message'],
                'message',
                'O período do relatório pode ter no máximo um ano.',
              ),
        ),
      );
    });

    test('401 no download também encerra a sessão', () async {
      final api = cliente(
        AdaptadorFalso((_) => (401, RespostaBinaria(Uint8List(0)))),
      );
      await expectLater(
        api.baixar('/relatorios/acidentes/arquivo'),
        falhaCom(401),
      );
      expect(expiracoes, 1);
    });
  });

  group('nomeDoContentDisposition', () {
    test('lê o filename simples, com ou sem aspas', () {
      expect(nomeDoContentDisposition('attachment; filename="a.pdf"'), 'a.pdf');
      expect(nomeDoContentDisposition('attachment; filename=b.csv'), 'b.csv');
    });

    test('prefere o filename* codificado em UTF-8', () {
      expect(
        nomeDoContentDisposition(
          "attachment; filename=\"relat_rio.pdf\"; filename*=UTF-8''relat%C3%B3rio.pdf",
        ),
        'relatório.pdf',
      );
    });

    test('descarta pastas no nome e ausência vira nulo', () {
      expect(
        nomeDoContentDisposition('attachment; filename="../../segredo.pdf"'),
        'segredo.pdf',
      );
      expect(nomeDoContentDisposition('attachment; filename=".."'), isNull);
      expect(nomeDoContentDisposition('attachment'), isNull);
      expect(nomeDoContentDisposition(null), isNull);
    });
  });

  test('corpo de erro que não é JSON fica como texto', () {
    expect(corpoDeErroEmBytes(utf8.encode('falhou')), 'falhou');
    expect(corpoDeErroEmBytes(<int>[]), isNull);
    expect(corpoDeErroEmBytes({'message': 'x'}), {'message': 'x'});
  });
}
