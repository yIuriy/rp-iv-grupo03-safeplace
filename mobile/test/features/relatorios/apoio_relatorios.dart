// Apoio dos testes de relatórios: respostas como o backend devolve, uma API falsa que também
// responde downloads e arquivos do aparelho em memória.

import 'dart:convert';
import 'dart:typed_data';

import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/shared/arquivos/arquivos_do_aparelho.dart';

import '../usuarios/apoio_usuarios.dart';

export '../usuarios/apoio_usuarios.dart';

const relatorioAcidentesJson = <String, Object?>{
  'tipo': 'acidentes',
  'titulo': 'Relatório de acidentes e incidentes',
  'inicio': '2026-01-01',
  'fim': '2026-12-31',
  'geradoEm': '2026-11-29T10:15:00',
  'semRegistros': false,
  'secoes': [
    {
      'titulo': 'Resumo do período',
      'indicadores': [
        {'rotulo': 'Total de ocorrências', 'valor': '5'},
        {'rotulo': 'Acidentes', 'valor': '3'},
      ],
      'tabela': null,
    },
    {
      'titulo': 'Acidentes por gravidade',
      'indicadores': <Object?>[],
      'tabela': {
        'colunas': ['Gravidade', 'Quantidade'],
        'linhas': [
          ['Alta', '2'],
          ['Baixa', '1'],
        ],
        'semDados': 'Nenhum acidente no período.',
      },
    },
  ],
};

const relatorioVazioJson = <String, Object?>{
  'tipo': 'acidentes',
  'titulo': 'Relatório de acidentes e incidentes',
  'inicio': '2026-02-01',
  'fim': '2026-02-28',
  'geradoEm': '2026-11-29T10:15:00',
  'semRegistros': true,
  'secoes': [
    {
      'titulo': 'Ocorrências por mês',
      'indicadores': <Object?>[],
      'tabela': {
        'colunas': ['Mês', 'Acidentes', 'Incidentes', 'Total'],
        'linhas': <Object?>[],
        'semDados': 'Nenhuma ocorrência no período.',
      },
    },
  ],
};

final pdfFalso = Uint8List.fromList(utf8.encode('%PDF-1.7 relatório'));

/// API falsa: [responder] atende os GETs de `/relatorios` e [baixador] os downloads, guardados em
/// [recebidas]. Outros GETs respondem 404.
class ApiRelatoriosFalsa implements ApiClient {
  ApiRelatoriosFalsa({
    Object? Function(Requisicao requisicao)? responder,
    ArquivoBaixado Function(Requisicao requisicao)? baixador,
  }) : responder = responder ?? ((_) => relatorioAcidentesJson),
       baixador =
           baixador ??
           ((r) => ArquivoBaixado(
             bytes: pdfFalso,
             nome: 'relatorio-acidentes-2026-01-01-a-2026-12-31.pdf',
             tipoConteudo: 'application/pdf',
           ));

  Object? Function(Requisicao requisicao) responder;
  ArquivoBaixado Function(Requisicao requisicao) baixador;
  final List<Requisicao> recebidas = [];

  @override
  Future<Object?> get(String caminho, {Map<String, Object?>? consulta}) async {
    // A casca do app também lê a conta (`/usuarios/me`); só os relatórios interessam aos testes.
    if (!caminho.startsWith('/relatorios')) throw const FalhaApi(status: 404);
    final requisicao = Requisicao('GET', caminho, consulta: consulta);
    recebidas.add(requisicao);
    return responder(requisicao);
  }

  @override
  Future<ArquivoBaixado> baixar(
    String caminho, {
    Map<String, Object?>? consulta,
  }) async {
    final requisicao = Requisicao('ARQUIVO', caminho, consulta: consulta);
    recebidas.add(requisicao);
    return baixador(requisicao);
  }

  @override
  Future<Object?> post(String caminho, {Object? corpo}) =>
      throw UnimplementedError();

  @override
  Future<Object?> put(String caminho, {Object? corpo}) =>
      throw UnimplementedError();

  @override
  Future<Object?> patch(String caminho, {Object? corpo}) =>
      throw UnimplementedError();

  @override
  Future<Object?> delete(String caminho) => throw UnimplementedError();
}

/// Disco, aplicativos do sistema e folha de compartilhamento em memória.
class ArquivosEmMemoria implements ArquivosDoAparelho {
  final Map<String, Uint8List> salvos = {};
  final List<({String caminho, String tipoConteudo})> abertos = [];
  final List<({String caminho, String tipoConteudo})> compartilhados = [];
  Object? falhaAoSalvar;

  /// Resposta do sistema ao pedido para abrir (sem aplicativo, falha).
  ResultadoAbertura resultadoAoAbrir = ResultadoAbertura.aberto;

  @override
  Future<String> salvar(String nome, Uint8List bytes) async {
    if (falhaAoSalvar case final falha?) throw falha;
    final caminho = '/documentos/relatorios/$nome';
    salvos[caminho] = bytes;
    return caminho;
  }

  @override
  Future<ResultadoAbertura> abrir(
    String caminho, {
    required String tipoConteudo,
  }) async {
    abertos.add((caminho: caminho, tipoConteudo: tipoConteudo));
    return resultadoAoAbrir;
  }

  @override
  Future<void> compartilhar(
    String caminho, {
    required String tipoConteudo,
    String? assunto,
  }) async =>
      compartilhados.add((caminho: caminho, tipoConteudo: tipoConteudo));
}
