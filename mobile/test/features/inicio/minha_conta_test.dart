import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/inicio/data/minha_conta.dart';

void main() {
  group('MinhaConta.ler', () {
    test('lê nome, e-mail e CPF do retorno da API', () {
      final conta = MinhaConta.ler({
        'nome': 'Gestor Demo',
        'email': 'gestor.demo@safeplace.com',
        'cpf': '52998224725',
      });

      expect(conta.nome, 'Gestor Demo');
      expect(conta.email, 'gestor.demo@safeplace.com');
      expect(conta.cpf, '52998224725');
    });

    test('aceita CPF ausente e aplica textos padrão quando faltam campos', () {
      final conta = MinhaConta.ler(<String, Object?>{});

      expect(conta.nome, 'Nome não informado');
      expect(conta.email, 'E-mail não informado');
      expect(conta.cpf, isNull);
    });

    test('recusa resposta que não é um objeto JSON', () {
      expect(() => MinhaConta.ler(['lista']), throwsFormatException);
      expect(() => MinhaConta.ler(null), throwsFormatException);
    });
  });
}
