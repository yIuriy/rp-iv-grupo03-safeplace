// Modelos de notificações internas ao Gestor de Segurança (#322):
// - `NotificacaoOcorrencia`: novos relatos aguardando triagem (`GET /api/notificacoes`, UC09);
// - `NotificacaoAcao`: alertas de prazo e reatribuições de ações do plano (`GET /api/notificacoes/acoes`, UC07).
// Leitura defensiva (Adapter): campos ausentes ou nulos não derrubam a tela.

import '../../../core/api/leitura.dart';

/// Aviso interno ao Gestor sobre um novo relato registrado (UC09, passo 12; DS09).
class NotificacaoOcorrencia {
  const NotificacaoOcorrencia({
    required this.id,
    required this.ocorrenciaId,
    required this.tipoOcorrencia,
    required this.numeroProtocoloCat,
    required this.areaNome,
    required this.mensagem,
    required this.criadaEm,
  });

  factory NotificacaoOcorrencia.ler(Object? dado) {
    final bruto = objeto(dado, 'Notificação de ocorrência inválida');
    final ocorrenciaId = numeroOuNulo(bruto['ocorrenciaId'])?.toInt();
    return NotificacaoOcorrencia(
      id: numeroOuNulo(bruto['id'])?.toInt(),
      ocorrenciaId: ocorrenciaId,
      tipoOcorrencia: texto(bruto['tipoOcorrencia'], 'INCIDENTE'),
      numeroProtocoloCat: textoOuNulo(bruto['numeroProtocoloCAT']),
      areaNome: textoOuNulo(bruto['areaNome']),
      mensagem: texto(
        bruto['mensagem'],
        ocorrenciaId == null
            ? 'Novo relato aguardando triagem.'
            : 'Relato #$ocorrenciaId aguardando triagem.',
      ),
      criadaEm: dataOuNula(bruto['criadaEm']),
    );
  }

  final int? id;
  final int? ocorrenciaId;
  final String tipoOcorrencia;
  final String? numeroProtocoloCat;
  final String? areaNome;
  final String mensagem;
  final DateTime? criadaEm;

  bool get ehAcidente => tipoOcorrencia.toUpperCase() == 'ACIDENTE';

  String get rotuloTipo => switch (tipoOcorrencia.toUpperCase()) {
    'ACIDENTE' => 'Acidente',
    'INCIDENTE' => 'Incidente',
    _ => _legivel(tipoOcorrencia, reserva: 'Ocorrência'),
  };

  String get tituloExibicao =>
      ocorrenciaId == null ? 'Nova ocorrência' : 'Ocorrência #$ocorrenciaId';

  String get areaExibicao => areaNome ?? 'Área não vinculada';
}

/// Motivo do aviso sobre uma ação do plano (UC07, regra 2 e cenário alternativo II).
enum MotivoAvisoAcao {
  prazo('PRAZO', 'Alerta de prazo'),
  reatribuicao('REATRIBUICAO', 'Reatribuição');

  const MotivoAvisoAcao(this.codigo, this.rotulo);

  final String codigo;
  final String rotulo;

  static MotivoAvisoAcao? de(String? valor) {
    if (valor == null) return null;
    final normalizado = valor.trim().toUpperCase();
    for (final item in values) {
      if (item.codigo == normalizado) return item;
    }
    return null;
  }
}

/// Aviso interno sobre prazo ou reatribuição de uma ação do plano (UC07, #196).
class NotificacaoAcao {
  const NotificacaoAcao({
    required this.id,
    required this.idAcao,
    required this.idOcorrencia,
    required this.motivo,
    required this.motivoGravado,
    required this.responsavelTipo,
    required this.responsavelId,
    required this.responsavelNome,
    required this.prazo,
    required this.dataAviso,
    required this.mensagem,
    required this.criadaEm,
  });

  factory NotificacaoAcao.ler(Object? dado) {
    final bruto = objeto(dado, 'Notificação de ação inválida');
    final idAcao = numeroOuNulo(bruto['idAcao'])?.toInt();
    final motivoTexto = textoOuNulo(bruto['motivo']);
    return NotificacaoAcao(
      id: numeroOuNulo(bruto['id'])?.toInt(),
      idAcao: idAcao,
      idOcorrencia: numeroOuNulo(bruto['idOcorrencia'])?.toInt(),
      motivo: MotivoAvisoAcao.de(motivoTexto),
      motivoGravado: motivoTexto ?? '',
      responsavelTipo: textoOuNulo(bruto['responsavelTipo']),
      responsavelId: numeroOuNulo(bruto['responsavelId'])?.toInt(),
      responsavelNome: textoOuNulo(bruto['responsavelNome']),
      prazo: dataOuNula(bruto['prazo']),
      dataAviso: dataOuNula(bruto['dataAviso']),
      mensagem: texto(
        bruto['mensagem'],
        idAcao == null
            ? 'Aviso sobre ação do plano.'
            : 'Aviso sobre a ação #$idAcao.',
      ),
      criadaEm: dataOuNula(bruto['criadaEm']),
    );
  }

  final int? id;
  final int? idAcao;
  final int? idOcorrencia;
  final MotivoAvisoAcao? motivo;
  final String motivoGravado;
  final String? responsavelTipo;
  final int? responsavelId;
  final String? responsavelNome;
  final DateTime? prazo;
  final DateTime? dataAviso;
  final String mensagem;
  final DateTime? criadaEm;

  String get rotuloMotivo =>
      motivo?.rotulo ?? _legivel(motivoGravado, reserva: 'Aviso da ação');

  String get tituloExibicao {
    final acao = idAcao == null ? 'Ação do plano' : 'Ação #$idAcao';
    if (idOcorrencia == null) return acao;
    return '$acao · Ocorrência #$idOcorrencia';
  }

  String get responsavelExibicao {
    final nome = responsavelNome;
    final tipo = responsavelTipo?.toUpperCase();
    if (nome != null) {
      if (tipo == 'SETOR') return 'Setor $nome';
      if (tipo == 'COLABORADOR') return '$nome (colaborador)';
      return nome;
    }
    if (responsavelId != null) {
      if (tipo == 'SETOR') return 'Setor #$responsavelId';
      if (tipo == 'COLABORADOR') return 'Colaborador #$responsavelId';
      return 'Responsável #$responsavelId';
    }
    return 'Não informado';
  }

  /// Prazo já vencido em relação à data em que o aviso foi emitido pelo servidor.
  bool get prazoVencido {
    final p = prazo;
    final d = dataAviso;
    if (p == null || d == null) return false;
    final diaPrazo = DateTime(p.year, p.month, p.day);
    final diaAviso = DateTime(d.year, d.month, d.day);
    return diaPrazo.isBefore(diaAviso);
  }
}

String _legivel(String bruto, {required String reserva}) {
  final limpo = bruto.trim().replaceAll('_', ' ').toLowerCase();
  if (limpo.isEmpty) return reserva;
  return '${limpo[0].toUpperCase()}${limpo.substring(1)}';
}
