// Arquivos gerados pela API e guardados no aparelho (#326): os relatórios em CSV ou PDF são salvos
// na pasta do app e entregues à folha de compartilhamento do sistema, onde a pessoa abre o arquivo
// num leitor de PDF ou planilha, envia por e-mail ou salva no Drive.
//
// A pasta é a de documentos do próprio app, e não a de downloads pública: os relatórios trazem nomes
// de colaboradores, e só sai do app o que a pessoa escolher compartilhar.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Porta para salvar e compartilhar arquivos. Interface para os testes não tocarem no disco nem no
/// canal nativo.
abstract interface class ArquivosDoAparelho {
  /// Grava os [bytes] com o [nome] (substituindo um anterior de mesmo nome) e devolve o caminho.
  Future<String> salvar(String nome, Uint8List bytes);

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
