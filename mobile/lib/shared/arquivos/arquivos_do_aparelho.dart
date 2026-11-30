// Arquivos gerados pela API e guardados no aparelho (#326): os relatórios em CSV ou PDF são salvos
// na pasta do app, abertos no aplicativo do sistema que lê o formato (leitor de PDF, planilha) e,
// quando a pessoa quer enviar, entregues à folha de compartilhamento (e-mail, Drive, Bluetooth).
//
// Abrir e compartilhar são pedidos diferentes ao sistema: abrir (ACTION_VIEW no Android) chega aos
// leitores; compartilhar (ACTION_SEND) só oferece destinos de envio. Por isso a porta tem os dois.
//
// A pasta é a de documentos do próprio app, e não a de downloads pública: os relatórios trazem nomes
// de colaboradores, e só sai do app o que a pessoa escolher abrir ou compartilhar.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Resultado do pedido para abrir um arquivo no aplicativo do sistema.
enum ResultadoAbertura {
  aberto,

  /// Nenhum aplicativo instalado lê o formato (comum com CSV num celular sem planilha).
  semAplicativo,

  /// Arquivo sumiu ou o sistema recusou abrir.
  falha,
}

/// Porta para salvar, abrir e compartilhar arquivos. Interface para os testes não tocarem no disco
/// nem nos canais nativos.
abstract interface class ArquivosDoAparelho {
  /// Grava os [bytes] com o [nome] (substituindo um anterior de mesmo nome) e devolve o caminho.
  Future<String> salvar(String nome, Uint8List bytes);

  /// Abre o arquivo já salvo no aplicativo do sistema que lê o [tipoConteudo].
  Future<ResultadoAbertura> abrir(
    String caminho, {
    required String tipoConteudo,
  });

  /// Abre a folha de compartilhamento com o arquivo já salvo.
  Future<void> compartilhar(
    String caminho, {
    required String tipoConteudo,
    String? assunto,
  });
}

class ArquivosDoAparelhoNativo implements ArquivosDoAparelho {
  const ArquivosDoAparelhoNativo({this.subpasta = 'relatorios'});

  final String subpasta;

  @override
  Future<String> salvar(String nome, Uint8List bytes) async {
    final documentos = await getApplicationDocumentsDirectory();
    final pasta = Directory(
      '${documentos.path}${Platform.pathSeparator}$subpasta',
    );
    await pasta.create(recursive: true);
    final arquivo = File('${pasta.path}${Platform.pathSeparator}$nome');
    await arquivo.writeAsBytes(bytes, flush: true);
    return arquivo.path;
  }

  @override
  Future<ResultadoAbertura> abrir(
    String caminho, {
    required String tipoConteudo,
  }) async {
    final resultado = await OpenFilex.open(caminho, type: tipoConteudo);
    return switch (resultado.type) {
      ResultType.done => ResultadoAbertura.aberto,
      ResultType.noAppToOpen => ResultadoAbertura.semAplicativo,
      _ => ResultadoAbertura.falha,
    };
  }

  @override
  Future<void> compartilhar(
    String caminho, {
    required String tipoConteudo,
    String? assunto,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(caminho, mimeType: tipoConteudo)],
        subject: assunto,
        title: assunto,
      ),
    );
  }
}

final arquivosDoAparelhoProvider = Provider<ArquivosDoAparelho>(
  (ref) => const ArquivosDoAparelhoNativo(),
);
