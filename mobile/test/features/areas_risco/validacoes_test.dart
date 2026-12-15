// Testes unitários das validações locais do módulo de áreas de risco (#323):
// área de risco (incluindo justificativa obrigatória na edição), setor físico e inspeção
// (incluindo recusa local de inspeção sem itens).

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/domain/validacao_area_risco.dart';
import 'package:safeplace/features/areas_risco/domain/validacao_inspecao.dart';
import 'package:safeplace/features/areas_risco/domain/validacao_setor.dart';

void main() {
  group('Validação de área de risco', () {
    test('separa agentes por vírgula ignorando espaços e vazios', () {
      expect(separarAgentesRisco(' Ruído , , Poeira,  Calor '), [
        'Ruído',
        'Poeira',
        'Calor',
      ]);
      expect(separarAgentesRisco(' , , '), isEmpty);
    });

    test('monta cadastro válido com campos limpos e EPIs ordenados sem duplicata', () {
      final dados = montarCadastroArea(
        codigo: ' SET-01 ',
        nome: ' Caldeiraria ',
        descricao: '   ',
        nivelPerigo: NivelPerigo.alto,
        setorId: 2,
        agentesTexto: 'Ruído, Calor',
        limites: ' Entre pilares A e B ',
        episObrigatoriosIds: [5, 2, 5],
      );

      expect(dados, isNotNull);
      expect(dados!.codigo, 'SET-01');
      expect(dados.nome, 'Caldeiraria');
      expect(dados.descricao, isNull);
      expect(dados.nivelPerigo, NivelPerigo.alto);
      expect(dados.setorId, 2);
      expect(dados.agentesRisco, ['Ruído', 'Calor']);
      expect(dados.limites, 'Entre pilares A e B');
      expect(dados.episObrigatoriosIds, [2, 5]);
    });

    test('recusa cadastro quando falta campo obrigatório ou EPI', () {
      expect(validarCodigoArea('  '), isNotNull);
      expect(validarNomeArea(''), isNotNull);
      expect(validarNivelPerigoArea(null), isNotNull);
      expect(validarLimitesArea(''), isNotNull);
      expect(validarAgentesRisco(', ,'), isNotNull);
      expect(validarEpisObrigatorios(const []), isNotNull);

      expect(
        montarCadastroArea(
          codigo: 'AR-01',
          nome: 'Prensa',
          nivelPerigo: NivelPerigo.medio,
          agentesTexto: 'Ruído',
          limites: 'Piso 1',
          episObrigatoriosIds: const [],
        ),
        isNull,
      );
    });

    test('recusa edição sem justificativa e aceita quando informada', () {
      expect(validarJustificativaEdicao('   '), isNotNull);
      expect(
        montarAtualizacaoArea(
          nome: 'Caldeiraria',
          nivelPerigo: NivelPerigo.critico,
          agentesTexto: 'Calor',
          limites: 'Galpão A',
          episObrigatoriosIds: const [1],
          justificativa: '   ',
        ),
        isNull,
      );

      final atualizacao = montarAtualizacaoArea(
        nome: 'Caldeiraria',
        descricao: 'Revisada',
        nivelPerigo: NivelPerigo.critico,
        setorId: 3,
        agentesTexto: 'Calor, Ruído',
        limites: 'Galpão A',
        episObrigatoriosIds: const [4, 1],
        justificativa: ' Revisão periódica do mapa ',
      );

      expect(atualizacao, isNotNull);
      expect(atualizacao!.justificativa, 'Revisão periódica do mapa');
      expect(atualizacao.episObrigatoriosIds, [1, 4]);
    });
  });

  group('Validação de setor físico', () {
    test('monta dados válidos e converte opcionais vazios para nulo', () {
      final setor = montarDadosSetor(
        nome: ' Produção ',
        status: NivelPerigo.alto,
        localizacao: '   ',
        descricao: '',
      );

      expect(setor, isNotNull);
      expect(setor!.nome, 'Produção');
      expect(setor.status, NivelPerigo.alto);
      expect(setor.localizacao, isNull);
      expect(setor.descricao, isNull);
    });

    test('aplica obrigatoriedade e limites máximos de nome e localização', () {
      expect(validarNomeSetor(''), 'Informe o nome do setor.');
      expect(
        validarNomeSetor('a' * (tamanhoMaximoNomeSetor + 1)),
        'Use no máximo $tamanhoMaximoNomeSetor caracteres.',
      );
      expect(validarStatusSetor(null), 'Selecione o grau de perigo do setor.');
      expect(
        validarLocalizacaoSetor('x' * (tamanhoMaximoLocalizacaoSetor + 1)),
        'Use no máximo $tamanhoMaximoLocalizacaoSetor caracteres.',
      );
      expect(
        montarDadosSetor(nome: 'Galpão', status: null),
        isNull,
      );
    });
  });

  group('Validação de inspeção', () {
    final hojeReferencia = DateTime(2026, 11, 28, 15, 30);

    test('recusa inspeção sem itens localmente', () {
      final resultado = validarInspecao(
        dataInspecao: '28/11/2026',
        itens: const [],
        referencia: hojeReferencia,
      );

      expect(resultado.dados, isNull);
      expect(resultado.erros.temErro, isTrue);
      expect(resultado.erros.itensGeral, mensagemInspecaoSemItens);
    });

    test('recusa data vazia, inexistente ou posterior a hoje', () {
      expect(
        validarDataInspecao('', referencia: hojeReferencia),
        'Informe a data em que a inspeção foi realizada.',
      );
      expect(
        validarDataInspecao('31/02/2026', referencia: hojeReferencia),
        'Informe uma data válida, no formato dd/mm/aaaa.',
      );
      expect(
        validarDataInspecao('29/11/2026', referencia: hojeReferencia),
        'A data da inspeção não pode ser posterior a hoje.',
      );
      expect(validarDataInspecao('28/11/2026', referencia: hojeReferencia), isNull);
      expect(validarDataInspecao('01/11/2026', referencia: hojeReferencia), isNull);
    });

    test('aponta erros por chave do item quando falta norma ou resultado', () {
      final resultado = validarInspecao(
        dataInspecao: '28/11/2026',
        itens: const [
          RascunhoItemInspecao(chave: 1, descricao: '   ', conformidade: null),
          RascunhoItemInspecao(
            chave: 2,
            descricao: 'NR-26',
            conformidade: true,
          ),
        ],
        referencia: hojeReferencia,
      );

      expect(resultado.dados, isNull);
      expect(resultado.erros.itens[1]?.descricao, isNotNull);
      expect(resultado.erros.itens[1]?.conformidade, isNotNull);
      expect(resultado.erros.itens[2], isNull);
    });

    test('monta inspeção válida em ISO com observações opcionais', () {
      final resultado = validarInspecao(
        dataInspecao: '28/11/2026',
        itens: const [
          RascunhoItemInspecao(
            chave: 1,
            descricao: ' NR-26: sinalização ',
            conformidade: false,
            observacoes: ' Faixa desgastada ',
          ),
          RascunhoItemInspecao(
            chave: 2,
            descricao: 'NR-12: proteção',
            conformidade: true,
            observacoes: '   ',
          ),
        ],
        referencia: hojeReferencia,
      );

      expect(resultado.erros.temErro, isFalse);
      expect(resultado.dados, isNotNull);
      expect(resultado.dados!.dataInspecao, '2026-11-28');
      expect(resultado.dados!.itens, hasLength(2));
      expect(resultado.dados!.itens[0].descricao, 'NR-26: sinalização');
      expect(resultado.dados!.itens[0].conformidade, isFalse);
      expect(resultado.dados!.itens[0].observacoes, 'Faixa desgastada');
      expect(resultado.dados!.itens[1].conformidade, isTrue);
      expect(resultado.dados!.itens[1].observacoes, isNull);
    });
  });
}
