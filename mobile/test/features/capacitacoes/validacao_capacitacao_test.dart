// Validação local dos cadastros de capacitação, portada de `validacaoCapacitacao.ts`. A data de
// referência é fixa para as regras de "hoje" não dependerem do relógio.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';
import 'package:safeplace/features/capacitacoes/domain/validacao_capacitacao.dart';

void main() {
  final referencia = DateTime(2026, 11, 29, 15, 30);

  group('certificação', () {
    RascunhoCertificacao rascunho({
      int? colaboradorId = 10,
      String nome = 'NR-35 Trabalho em Altura',
      String emissao = '10/01/2026',
      String vencimento = '10/01/2028',
    }) => RascunhoCertificacao(
      colaboradorId: colaboradorId,
      nome: nome,
      dataEmissao: emissao,
      dataVencimento: vencimento,
    );

    test('válida monta o corpo com datas ISO', () {
      final resultado = validarCertificacao(
        rascunho(nome: '  NR-35 Trabalho em Altura '),
        referencia: referencia,
      );
      expect(resultado.erros, isEmpty);
      expect(resultado.dados!.corpo, {
        'nome': 'NR-35 Trabalho em Altura',
        'dataEmissao': '2026-01-10',
        'dataVencimento': '2028-01-10',
        'colaboradorId': 10,
      });
    });

    test('vencimento anterior à emissão é recusado', () {
      final resultado = validarCertificacao(
        rascunho(emissao: '10/01/2026', vencimento: '05/01/2026'),
        referencia: referencia,
      );
      expect(resultado.dados, isNull);
      expect(
        resultado.erros[CampoCertificacao.dataVencimento],
        'A data de vencimento deve ser posterior à de emissão.',
      );
    });

    test('vencimento igual à emissão também é recusado', () {
      expect(
        validarDataVencimento(
          '10/01/2026',
          dataEmissao: '10/01/2026',
          referencia: referencia,
        ),
        'A data de vencimento deve ser posterior à de emissão.',
      );
    });

    test('vencimento até hoje é recusado', () {
      expect(
        validarDataVencimento('29/11/2026', referencia: referencia),
        'A data de vencimento deve ser posterior a hoje.',
      );
      expect(
        validarDataVencimento('30/11/2026', referencia: referencia),
        isNull,
      );
    });

    test('emissão no futuro é recusada', () {
      expect(
        validarDataEmissao('30/11/2026', referencia: referencia),
        'A data de emissão não pode ser posterior a hoje.',
      );
      expect(validarDataEmissao('29/11/2026', referencia: referencia), isNull);
    });

    test('campos obrigatórios e data inexistente', () {
      final resultado = validarCertificacao(
        rascunho(
          colaboradorId: null,
          nome: ' ',
          emissao: '',
          vencimento: '31/02/2027',
        ),
        referencia: referencia,
      );
      expect(resultado.erros, {
        CampoCertificacao.colaborador: 'Selecione o colaborador titular.',
        CampoCertificacao.nome: 'Informe o nome da certificação.',
        CampoCertificacao.dataEmissao: 'Informe a data de emissão.',
        CampoCertificacao.dataVencimento: mensagemDataInvalida,
      });
    });
  });

  group('treinamento', () {
    test('válido omite opcionais vazios e ordena os colaboradores', () {
      final resultado = validarTreinamento(
        const RascunhoTreinamento(
          nome: ' NR-10 ',
          conteudo: '  ',
          instrutor: ' Carlos ',
          dataRealizacao: '29/11/2026',
          cargaHoraria: '',
          validadeMeses: '12',
          colaboradoresIds: [11, 10, 11],
        ),
        referencia: referencia,
      );
      expect(resultado.erros, isEmpty);
      expect(resultado.dados!.corpo, {
        'nome': 'NR-10',
        'instrutor': 'Carlos',
        'dataRealizacao': '2026-11-29',
        'validadeMeses': 12,
        'colaboradoresIds': [10, 11],
      });
    });

    test(
      'recusa realização no futuro, números inválidos e nenhum colaborador',
      () {
        final resultado = validarTreinamento(
          const RascunhoTreinamento(
            nome: '',
            dataRealizacao: '30/11/2026',
            cargaHoraria: '0',
            validadeMeses: '1.5',
          ),
          referencia: referencia,
        );
        expect(resultado.erros, {
          CampoTreinamento.nome: 'Informe o nome do treinamento.',
          CampoTreinamento.dataRealizacao:
              'A data de realização não pode ser posterior a hoje.',
          CampoTreinamento.cargaHoraria:
              'A carga horária deve ser um número inteiro positivo.',
          CampoTreinamento.validadeMeses:
              'A validade deve ser de ao menos 1 mês.',
          CampoTreinamento.colaboradores: 'Selecione ao menos um colaborador.',
        });
      },
    );
  });

  group('exigência', () {
    test('válida com alvo TAREFA', () {
      final resultado = validarExigencia(
        const RascunhoExigencia(
          nomeCapacitacao: ' NR-35 ',
          tipo: TipoCapacitacao.certificacao,
          alvo: AlvoExigencia.tarefa,
          alvoId: 1,
        ),
      );
      expect(resultado.dados!.corpo, {
        'nomeCapacitacao': 'NR-35',
        'tipoCapacitacao': 'CERTIFICACAO',
        'alvo': 'TAREFA',
        'alvoId': 1,
      });
    });

    test('o item que falta segue o alvo', () {
      expect(validarAlvoId(AlvoExigencia.tarefa, null), 'Selecione a tarefa.');
      expect(validarAlvoId(AlvoExigencia.epi, null), 'Selecione o EPI.');
      expect(validarAlvoId(null, null), isNull);
    });

    test('vazia recusa nome, tipo e alvo', () {
      final resultado = validarExigencia(const RascunhoExigencia());
      expect(resultado.erros.keys, {
        CampoExigencia.nomeCapacitacao,
        CampoExigencia.tipo,
        CampoExigencia.alvo,
      });
    });
  });
}
