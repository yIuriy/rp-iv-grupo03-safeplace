// Servidor simulado da suíte de fumaça (#326). Fica no lugar da rede, atrás do `DioApiClient` real:
// o app inteiro roda como em produção (login, token no cabeçalho, 401 que encerra a sessão, cache
// offline, telas), só a resposta HTTP vem daqui. Assim a suíte é determinística, não suja o banco e
// roda tanto no `flutter test` quanto no aparelho (`integration_test/`).
//
// Os dados são os mesmos dos testes de cada módulo (`test/features/*/apoio_*.dart`). Contas, senha e
// perfis imitam as de demonstração da migração V17.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/sessao/sessao.dart';

import '../features/areas_risco/apoio_areas_risco.dart'
    show responderAreasRisco;
import '../features/capacitacoes/apoio_capacitacoes.dart'
    show responderCapacitacoes;
import '../features/emprestimos/apoio_emprestimos.dart'
    show devolucaoExemploJson, emprestimoExemploJson;
import '../features/ocorrencias/apoio_ocorrencias.dart'
    show responderOcorrencias;
import '../features/relatorios/apoio_relatorios.dart'
    show pdfFalso, relatorioAcidentesJson;
import '../features/tarefas/apoio_tarefas.dart'
    show cintoJson, luvaJson, responderTarefas;
import '../features/usuarios/apoio_usuarios.dart'
    show
        Requisicao,
        anaJson,
        brunoInativoJson,
        cpfJoao,
        gestorJson,
        joaoJson,
        responderPadrao,
        supervisorJson;

const senhaDemonstracao = 'Senha@123';
const emailGestor = 'gestor.demo@safeplace.com';
const emailSupervisor = 'supervisor.demo@safeplace.com';

const nomeDoArquivoDeFumaca = 'relatorio-acidentes-2026-01-01-a-2026-12-31.pdf';

/// Motivos que o backend devolve no 422 da alocação bloqueada.
const motivosDoBloqueio = [
  'Certificação NR-35 vencida em 01/10/2026.',
  'Treinamento de solda pendente.',
];

const mensagemDaNotificacao = 'Novo acidente registrado na Prensa hidráulica.';

const _notificacaoOcorrenciaJson = <String, Object?>{
  'id': 1,
  'ocorrenciaId': 7,
  'tipoOcorrencia': 'ACIDENTE',
  'numeroProtocoloCAT': 'CAT-2026-0007',
  'areaNome': 'Prensa hidráulica',
  'mensagem': mensagemDaNotificacao,
  'criadaEm': '2026-11-29T10:15:00',
};

const _notificacaoAcaoJson = <String, Object?>{
  'id': 2,
  'idAcao': 12,
  'idOcorrencia': 7,
  'motivo': 'PRAZO',
  'responsavelTipo': 'COLABORADOR',
  'responsavelId': 10,
  'responsavelNome': 'João da Silva',
  'prazo': '2026-12-01',
  'dataAviso': '2026-11-29',
  'mensagem': 'Ação #12 da ocorrência #7 com prazo em 01/12/2026.',
  'criadaEm': '2026-11-29T11:00:00',
};

const _alertaReposicaoJson = <String, Object?>{
  'epiId': 5,
  'nomeEpi': 'Cinto paraquedista',
  'tipoAlerta': 'ESTOQUE_CRITICO',
  'mensagem': 'Estoque abaixo do mínimo.',
  'dataLimiteEstimada': null,
  'diasRestantes': null,
  'prioridade': 'CRITICA',
};

const _projecaoJson = <String, Object?>{
  'id': 20,
  'epiId': 5,
  'nomeEpi': 'Cinto paraquedista',
  'dataProjecao': '2026-11-29',
  'dataEstimadaDescarte': '2026-12-18',
  'justificativa': 'Uso intensivo em setor de risco alto.',
  'validadeCa': '2027-03-10',
  'quantidadeDisponivel': 8,
  'estoqueMinimo': 2,
};

class _Conta {
  const _Conta(this.nome, this.perfil);

  final String nome;
  final Perfil perfil;
}

const _contas = {
  emailGestor: _Conta('Gestor Demonstração', Perfil.gestorSeguranca),
  emailSupervisor: _Conta('Supervisor Demonstração', Perfil.supervisor),
};

/// Resposta de erro no formato do `ApiExceptionHandler`.
class _Erro implements Exception {
  _Erro(this.status, this.message, [this.extras = const {}]);

  final int status;
  final String message;
  final Map<String, Object?> extras;

  Map<String, Object?> get corpo => {
    'timestamp': '2026-11-29T10:00:00',
    'status': status,
    'error': switch (status) {
      401 => 'Não Autorizado',
      404 => 'Não Encontrado',
      409 => 'Conflito de Dados',
      422 => 'Regra de Negócio',
      _ => 'Erro',
    },
    'message': message,
    ...extras,
  };
}

class ServidorDeFumaca implements HttpClientAdapter {
  /// Servidor fora do ar: toda requisição falha sem resposta, como em modo avião.
  bool foraDoAr = false;

  /// Requisições recebidas, com método e caminho (`GET /epis`).
  final List<String> recebidas = [];

  /// Requisições que o servidor não sabe responder (404 de rota). A suíte exige a lista vazia: uma
  /// tela que chamou algo inesperado apareceria com erro e o cenário passaria sem perceber.
  final List<String> semRota = [];

  final Map<String, Perfil> _tokens = {};
  final Set<String> _revogados = {};
  var _emitidos = 0;

  /// Faz o próximo uso do token da conta responder 401, como um JWT expirado ou revogado.
  void expirarSessoes() => _revogados.addAll(_tokens.keys);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recebidas.add('${options.method} ${options.path}');
    if (foraDoAr) {
      throw const SocketException('Servidor de fumaça fora do ar');
    }
    try {
      return _resposta(200, _atender(options));
    } on _Erro catch (erro) {
      return _resposta(erro.status, erro.corpo);
    } on FalhaApi catch (falha) {
      // Os respondedores dos módulos sinalizam erros como o ApiClient.
      return _resposta(falha.status ?? 500, falha.corpo);
    } on UnimplementedError {
      semRota.add(
        '${options.method} ${options.path} ${options.queryParameters}',
      );
      return _resposta(
        404,
        _Erro(404, 'Rota sem resposta: ${options.path}').corpo,
      );
    }
  }

  ResponseBody _resposta(int status, Object? corpo) {
    if (corpo is _Arquivo) {
      return ResponseBody.fromBytes(
        corpo.bytes,
        status,
        headers: {
          Headers.contentTypeHeader: [corpo.tipo],
          'content-disposition': ['attachment; filename="${corpo.nome}"'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(corpo),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  Object? _atender(RequestOptions o) {
    final caminho = o.path;
    if (o.method == 'POST' && caminho == caminhoDoLogin) return _login(o.data);

    final perfil = _perfilDoToken(o.headers['Authorization']);
    final r = Requisicao(
      o.method,
      caminho,
      consulta: o.queryParameters,
      corpo: o.data,
    );
    return switch ((r.metodo, caminho)) {
      ('GET', '/usuarios/me') =>
        perfil == Perfil.gestorSeguranca ? gestorJson : supervisorJson,
      ('POST', '/usuarios/colaboradores') => _cadastrarColaborador(r.corpo),
      ('GET', '/usuarios/colaboradores') => _colaboradores(r.consulta),
      ('GET', '/epis') => [cintoJson, luvaJson],
      ('GET', '/epis/5') => cintoJson,
      ('GET', '/epis/5/movimentacoes' || '/epis/5/manutencoes') => <Object?>[],
      ('GET', '/emprestimos') => [emprestimoExemploJson],
      ('POST', '/emprestimos/1/devolucao') => {
        ...devolucaoExemploJson,
        'estadoDevolucao': (r.corpo as Map?)?['estado'],
      },
      ('GET', '/ocorrencias/7/planos-acao') => <Object?>[],
      ('GET', '/notificacoes') => [_notificacaoOcorrenciaJson],
      ('GET', '/notificacoes/acoes') => [_notificacaoAcaoJson],
      ('GET', '/projecoes/alertas') => [_alertaReposicaoJson],
      ('GET', '/projecoes') => [_projecaoJson],
      ('GET', '/projecoes/epi/5') => [_projecaoJson],
      ('POST', '/projecoes/analise') => {
        'projecoes': [_projecaoJson],
        'pendenciasFalhas': <Object?>[],
        'alertas': [_alertaReposicaoJson],
        'totalProcessados': 1,
        'totalSucesso': 1,
        'totalPendencias': 0,
      },
      ('GET', '/emprestimos/epis-disponiveis') => [luvaJson],
      ('GET', '/tarefas/1/alocacoes') => <Object?>[],
      ('GET', '/tarefas/1/aptidao/10') => {
        'apto': true,
        'impedimentos': <Object?>[],
      },
      ('POST', '/tarefas/1/alocacoes') => throw _Erro(
        422,
        'Colaborador não atende às exigências da tarefa.',
        {'impedimentos': motivosDoBloqueio},
      ),
      ('GET', final c) when c.startsWith('/relatorios/') =>
        c.endsWith('/arquivo')
            ? _Arquivo(nomeDoArquivoDeFumaca, 'application/pdf', pdfFalso)
            : relatorioAcidentesJson,
      (_, final c) when c.startsWith('/ocorrencias') => responderOcorrencias(r),
      (_, final c)
          when c.startsWith('/areas-risco') || c.startsWith('/setores') =>
        responderAreasRisco(r),
      (_, final c) when c.startsWith('/capacitacoes') => responderCapacitacoes(
        r,
      ),
      (_, final c) when c.startsWith('/tarefas') => responderTarefas(r),
      _ => responderPadrao(r),
    };
  }

  /// Busca de colaboradores por parte do nome, como o backend.
  List<Object?> _colaboradores(Map<String, Object?>? consulta) {
    final nome = '${consulta?['nome'] ?? ''}'.toLowerCase();
    return [
      for (final c in [anaJson, brunoInativoJson, joaoJson])
        if ('${c['nome']}'.toLowerCase().contains(nome)) c,
    ];
  }

  Object? _login(Object? corpo) {
    final dados = corpo is Map ? corpo : const {};
    final conta = _contas[dados['email']];
    if (conta == null || dados['senha'] != senhaDemonstracao) {
      throw _Erro(401, 'Credenciais inválidas.');
    }
    final token = 'token-fumaca-${++_emitidos}';
    _tokens[token] = conta.perfil;
    return {
      'token': token,
      'email': dados['email'],
      'nome': conta.nome,
      'perfil': conta.perfil.codigo,
    };
  }

  Perfil _perfilDoToken(Object? cabecalho) {
    final token = '$cabecalho'.replaceFirst('Bearer ', '');
    final perfil = _tokens[token];
    if (perfil == null || _revogados.contains(token)) {
      throw _Erro(401, 'Token inválido ou expirado.');
    }
    return perfil;
  }

  /// 409 para o CPF que já existe (o do João), como o backend.
  Object? _cadastrarColaborador(Object? corpo) {
    final cpf = corpo is Map ? corpo['cpf'] : null;
    if (cpf == cpfJoao) {
      throw _Erro(409, 'CPF já cadastrado no sistema: $cpfJoao');
    }
    return {...?(corpo is Map<String, Object?> ? corpo : null), 'id': 99};
  }

  @override
  void close({bool force = false}) {}
}

class _Arquivo {
  const _Arquivo(this.nome, this.tipo, this.bytes);

  final String nome;
  final String tipo;
  final Uint8List bytes;
}
