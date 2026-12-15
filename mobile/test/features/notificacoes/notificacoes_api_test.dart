// Testes unitários de `NotificacoesApi` e `ProjecoesApi` (#322): rotas, parâmetros e mapeamento de erros.

import 'package:flutter_test/flutter_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/erros.dart';
import 'package:safeplace/features/notificacoes/data/notificacoes_api.dart';

import '../usuarios/apoio_usuarios.dart';

void main() {
  group('NotificacoesApi', () {
    test('consulta GET /notificacoes e GET /notificacoes/acoes', () async {
      final api = ApiUsuariosFalsa(
        (r) => switch ((r.metodo, r.caminho)) {
          ('GET', '/notificacoes') => [
            {
              'id': 1,
              'ocorrenciaId': 7,
              'tipoOcorrencia': 'ACIDENTE',
              'areaNome': 'Caldeira',
              'mensagem': 'Novo acidente na Caldeira.',
            },
          ],
          ('GET', '/notificacoes/acoes') => [
            {
              'id': 2,
              'idAcao': 4,
              'idOcorrencia': 7,
              'motivo': 'PRAZO',
              'responsavelTipo': 'COLABORADOR',
              'responsavelNome': 'João',
              'prazo': '2026-12-01',
              'dataAviso': '2026-11-29',
              'mensagem': 'Ação #4 com prazo próximo.',
            },
          ],
          _ => throw UnimplementedError('Inesperada: $r'),
        },
      );

      final cliente = NotificacoesApi(api);
      final ocorrencias = await cliente.listarNotificacoesOcorrencia();
      final acoes = await cliente.listarNotificacoesAcao();

      expect(ocorrencias.single.ocorrenciaId, 7);
      expect(acoes.single.idAcao, 4);
      expect(api.recebidas.map((r) => '${r.metodo} ${r.caminho}'), [
        'GET /notificacoes',
        'GET /notificacoes/acoes',
      ]);
    });
  });

  group('ProjecoesApi', () {
    test('chama POST /projecoes/analise, GET /projecoes, GET /projecoes/epi/{id} e GET /projecoes/alertas', () async {
      final api = ApiUsuariosFalsa(
        (r) => switch ((r.metodo, r.caminho)) {
          ('POST', '/projecoes/analise') => {
            'projecoes': [
              {
                'id': null,
                'epiId': 1,
                'nomeEpi': 'Capacete',
                'dataProjecao': '2026-11-29',
                'dataEstimadaDescarte': '2026-12-20',
              },
            ],
            'pendenciasFalhas': <Object?>[],
            'alertas': <Object?>[],
            'totalProcessados': 1,
            'totalSucesso': 1,
            'totalPendencias': 0,
          },
          ('GET', '/projecoes') => [
            {
              'id': 10,
              'epiId': 1,
              'nomeEpi': 'Capacete',
              'dataProjecao': '2026-11-29',
              'dataEstimadaDescarte': '2026-12-20',
              'justificativa': 'Histórico de 90 dias.',
            },
          ],
          ('GET', '/projecoes/epi/1') => [
            {
              'id': 10,
              'epiId': 1,
              'nomeEpi': 'Capacete',
              'dataProjecao': '2026-11-29',
              'dataEstimadaDescarte': '2026-12-20',
            },
          ],
          ('GET', '/projecoes/alertas') => [
            {
              'epiId': 1,
              'nomeEpi': 'Capacete',
              'tipoAlerta': 'DESCARTE_PROXIMO',
              'mensagem': 'Descarte em 21 dias.',
              'diasRestantes': 21,
              'prioridade': 'BAIXA',
            },
          ],
          _ => throw UnimplementedError('Inesperada: $r'),
        },
      );

      final cliente = ProjecoesApi(api);
      final resultado = await cliente.solicitarAnalise();
      final projecoes = await cliente.listarProjecoes();
      final porEpi = await cliente.listarProjecoesPorEpi(1);
      final alertasPadrao = await cliente.listarAlertas();
      final alertasComData = await cliente.listarAlertas(
        dataReferencia: '2026-12-01',
      );

      expect(resultado.totalSucesso, 1);
      expect(projecoes.single.id, 10);
      expect(porEpi.single.epiId, 1);
      expect(alertasPadrao.single.nomeEpi, 'Capacete');
      expect(alertasComData.single.prioridade?.rotulo, 'Baixa');

      final chamadasAlertas = api
          .chamadas('GET', '/projecoes/alertas')
          .toList();
      expect(chamadasAlertas[0].consulta, isNull);
      expect(chamadasAlertas[1].consulta, {'dataReferencia': '2026-12-01'});
    });

    test('mapeia erros do backend pelos descritores do módulo', () {
      final erro403 = falhaComMensagem(403, 'Acesso negado');
      final erro400 = falhaComMensagem(400, 'Setor não encontrado com id: 99');

      expect(
        descreverFalhaDeAnalise(erro403),
        'Somente o Gestor de Segurança pode solicitar a análise de projeção.',
      );
      expect(
        descreverFalhaDeAnalise(erro400),
        'Setor não encontrado com id: 99',
      );
      expect(
        descreverFalhaDeNotificacoes(erro403),
        'Somente o Gestor de Segurança pode consultar as notificações.',
      );
      expect(
        descreverFalhaDeProjecoes(erro403),
        'Somente o Gestor de Segurança pode consultar as projeções de EPIs.',
      );
      expect(descreverFalhaDeAnalise(const FalhaApi()), mensagemSemConexao);
      expect(
        descreverFalhaDeNotificacoes(const FalhaApi()),
        mensagemSemConexao,
      );
      expect(descreverFalhaDeProjecoes(const FalhaApi()), mensagemSemConexao);
    });

    test(
      'propaga erro 500 e falta de conexão nas consultas e análise',
      () async {
        final apiErro = ApiUsuariosFalsa(
          (_) => throw falhaComMensagem(500, 'Erro no servidor'),
        );
        final apiOffline = ApiUsuariosFalsa(servidorFora);

        await expectLater(
          () => NotificacoesApi(apiErro).listarNotificacoesOcorrencia(),
          throwsA(isA<FalhaApi>().having((e) => e.status, 'status', 500)),
        );
        await expectLater(
          () => ProjecoesApi(apiErro).solicitarAnalise(),
          throwsA(isA<FalhaApi>().having((e) => e.status, 'status', 500)),
        );
        await expectLater(
          () => NotificacoesApi(apiOffline).listarNotificacoesAcao(),
          throwsA(
            isA<FalhaApi>().having((e) => e.semResposta, 'semResposta', isTrue),
          ),
        );
        await expectLater(
          () => ProjecoesApi(apiOffline).listarAlertas(),
          throwsA(
            isA<FalhaApi>().having((e) => e.semResposta, 'semResposta', isTrue),
          ),
        );
      },
    );
  });
}
