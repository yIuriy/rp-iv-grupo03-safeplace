import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/sessao/sessao.dart';
import 'package:safeplace/features/autenticacao/data/autenticacao_api.dart';

import '../../apoio.dart';

class _ClienteFalso extends Mock implements ApiClient {}

void main() {
  late _ClienteFalso cliente;

  setUp(() => cliente = _ClienteFalso());

  test('envia e-mail e senha ao login e lê a sessão', () async {
    when(
      () => cliente.post(
        caminhoDoLogin,
        corpo: {'email': 'g@s.com', 'senha': '123'},
      ),
    ).thenAnswer(
      (_) async => {
        'token': 't',
        'tipo': 'Bearer',
        'email': 'g@s.com',
        'nome': 'G',
        'perfil': 'GESTOR_SEGURANCA',
      },
    );

    final sessao = await AutenticacaoApi(cliente).autenticar('g@s.com', '123');

    expect(sessao.token, 't');
    expect(sessao.ehGestor, isTrue);
  });

  test('lê a sessão do Supervisor', () async {
    when(
      () => cliente.post(
        caminhoDoLogin,
        corpo: {'email': 's@s.com', 'senha': '123'},
      ),
    ).thenAnswer(
      (_) async => {
        'token': 'tok-sup',
        'tipo': 'Bearer',
        'email': 's@s.com',
        'nome': 'Supervisor',
        'perfil': 'SUPERVISOR',
      },
    );

    final sessao = await AutenticacaoApi(cliente).autenticar('s@s.com', '123');

    expect(sessao.token, 'tok-sup');
    expect(sessao.perfil, Perfil.supervisor);
    expect(sessao.ehGestor, isFalse);
  });

  test('propaga falha HTTP do backend (401 e 500)', () async {
    when(() => cliente.post(caminhoDoLogin, corpo: any(named: 'corpo')))
        .thenThrow(falhaHttp(401, {'message': 'Credenciais inválidas'}));

    await expectLater(
      () => AutenticacaoApi(cliente).autenticar('g@s.com', 'errada'),
      throwsA(isA<FalhaApi>().having((e) => e.status, 'status', 401)),
    );

    when(() => cliente.post(caminhoDoLogin, corpo: any(named: 'corpo')))
        .thenThrow(falhaHttp(500, {'message': 'Erro interno'}));

    await expectLater(
      () => AutenticacaoApi(cliente).autenticar('g@s.com', '123'),
      throwsA(isA<FalhaApi>().having((e) => e.status, 'status', 500)),
    );
  });

  test('propaga FalhaApi sem resposta no modo offline', () async {
    when(() => cliente.post(caminhoDoLogin, corpo: any(named: 'corpo')))
        .thenThrow(const FalhaApi());

    await expectLater(
      () => AutenticacaoApi(cliente).autenticar('g@s.com', '123'),
      throwsA(
        isA<FalhaApi>().having((e) => e.semResposta, 'semResposta', isTrue),
      ),
    );
  });

  test('recusa corpo de resposta fora do contrato da sessão', () async {
    when(() => cliente.post(caminhoDoLogin, corpo: any(named: 'corpo')))
        .thenAnswer((_) async => {'email': 'g@s.com'});

    await expectLater(
      () => AutenticacaoApi(cliente).autenticar('g@s.com', '123'),
      throwsFormatException,
    );
  });
}
