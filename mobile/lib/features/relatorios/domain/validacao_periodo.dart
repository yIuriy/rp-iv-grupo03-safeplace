// Período dos relatórios (RF18, #326), portado de `frontend/src/features/relatorios/periodo.ts` e
// alinhado ao `PeriodoRelatorioValidador` do backend, que valida tudo de novo: as duas datas são
// obrigatórias, o início não pode passar do fim e o período tem no máximo um ano. Além do mês e do
// ano do web, o app aceita um período livre (início e fim), por isso confere a ordem das datas.
//
// Na tela as datas são `dd/mm/aaaa` e o mês `mm/aaaa`; o período sai em `aaaa-mm-dd`, como a API
// espera.

import 'dart:math' show min;

import 'package:flutter/services.dart';

import '../../../shared/formularios/data.dart';

/// Primeiro e último dia do relatório, em `aaaa-mm-dd`. Record para servir de chave do provider.
typedef Periodo = ({String inicio, String fim});

/// Resultado da validação: o período pronto para enviar ou os erros por campo.
typedef ValidacaoPeriodo = ({
  Periodo? periodo,
  Map<CampoPeriodo, String> erros,
});

enum Recorte {
  mensal('Mensal'),
  anual('Anual'),
  personalizado('Personalizado');

  const Recorte(this.rotulo);

  final String rotulo;
}

enum CampoPeriodo { mes, ano, inicio, fim }

const anoMinimo = 2000;
const anoMaximo = 2100;

const mensagemMes = 'Informe o mês do relatório, no formato mm/aaaa.';
const mensagemAno = 'Informe um ano entre $anoMinimo e $anoMaximo.';
const mensagemDataInvalida = 'Informe uma data válida, no formato dd/mm/aaaa.';
const mensagemOrdem =
    'A data inicial do período não pode ser posterior à data final.';
const mensagemDuracao = 'O período do relatório pode ter no máximo um ano.';

String _dois(int valor) => valor.toString().padLeft(2, '0');

/// `mm/aaaa`, valor do campo de mês.
String formatarMes(DateTime data) => '${_dois(data.month)}/${data.year}';

/// Lê o `mm/aaaa` digitado: o primeiro dia do mês, ou `null` fora do formato ou do intervalo.
DateTime? lerMes(String texto) {
  final partes = RegExp(r'^(\d{2})/(\d{4})$').firstMatch(texto.trim());
  if (partes == null) return null;
  final mes = int.parse(partes[1]!);
  final ano = int.parse(partes[2]!);
  if (mes < 1 || mes > 12 || ano < anoMinimo || ano > anoMaximo) return null;
  return DateTime(ano, mes);
}

int? _lerAno(String texto) {
  final ano = int.tryParse(texto.trim());
  return ano == null || ano < anoMinimo || ano > anoMaximo ? null : ano;
}

/// Do dia 1 ao último dia do mês de [mes].
Periodo periodoDoMes(DateTime mes) => (
  inicio: dataIso(DateTime(mes.year, mes.month)),
  fim: dataIso(DateTime(mes.year, mes.month + 1, 0)),
);

/// De 1º de janeiro a 31 de dezembro.
Periodo periodoDoAno(int ano) => (inicio: '$ano-01-01', fim: '$ano-12-31');

/// Último dia aceito para um período que começa em [inicio]: um ano depois, menos um dia. Em 29/02
/// o ano seguinte não tem o dia, então vale o último do mês, como o `plusYears` do Java.
DateTime limiteDoPeriodo(DateTime inicio) {
  final ano = inicio.year + 1;
  final ultimoDia = DateTime(ano, inicio.month + 1, 0).day;
  final mesmoDia = DateTime(ano, inicio.month, min(inicio.day, ultimoDia));
  return mesmoDia.subtract(const Duration(days: 1));
}

String? validarMes(String? valor) =>
    lerMes(valor ?? '') == null ? mensagemMes : null;

String? validarAno(String? valor) =>
    _lerAno(valor ?? '') == null ? mensagemAno : null;

String? validarInicio(String? valor) {
  final digitado = (valor ?? '').trim();
  if (digitado.isEmpty) return 'Informe a data inicial do período.';
  return lerData(digitado) == null ? mensagemDataInvalida : null;
}

/// Obrigatória, válida, não anterior ao [inicio] e no máximo um ano depois dele. As comparações só
/// valem com o início legível; senão o erro fica no campo do início.
String? validarFim(String? valor, {String? inicio}) {
  final digitado = (valor ?? '').trim();
  if (digitado.isEmpty) return 'Informe a data final do período.';
  final fim = lerData(digitado);
  if (fim == null) return mensagemDataInvalida;
  final comeco = lerData((inicio ?? '').trim());
  if (comeco == null) return null;
  if (comeco.isAfter(fim)) return mensagemOrdem;
  return fim.isAfter(limiteDoPeriodo(comeco)) ? mensagemDuracao : null;
}

/// O que está no formulário, como foi digitado.
class RascunhoPeriodo {
  const RascunhoPeriodo({
    required this.recorte,
    this.mes = '',
    this.ano = '',
    this.inicio = '',
    this.fim = '',
  });

  final Recorte recorte;
  final String mes;
  final String ano;
  final String inicio;
  final String fim;
}

/// Confere só os campos do [RascunhoPeriodo.recorte] escolhido.
ValidacaoPeriodo validarPeriodo(RascunhoPeriodo r) {
  switch (r.recorte) {
    case Recorte.mensal:
      final erro = validarMes(r.mes);
      return erro != null
          ? (periodo: null, erros: {CampoPeriodo.mes: erro})
          : (periodo: periodoDoMes(lerMes(r.mes)!), erros: const {});
    case Recorte.anual:
      final erro = validarAno(r.ano);
      return erro != null
          ? (periodo: null, erros: {CampoPeriodo.ano: erro})
          : (periodo: periodoDoAno(_lerAno(r.ano)!), erros: const {});
    case Recorte.personalizado:
      final erros = {
        CampoPeriodo.inicio: ?validarInicio(r.inicio),
        CampoPeriodo.fim: ?validarFim(r.fim, inicio: r.inicio),
      };
      if (erros.isNotEmpty) return (periodo: null, erros: erros);
      return (
        periodo: (
          inicio: dataIso(lerData(r.inicio.trim())!),
          fim: dataIso(lerData(r.fim.trim())!),
        ),
        erros: erros,
      );
  }
}

/// Máscara progressiva `mm/aaaa` do campo de mês.
class MascaraMes extends TextInputFormatter {
  const MascaraMes();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue novo,
  ) {
    var digitos = novo.text.replaceAll(RegExp(r'\D'), '');
    if (digitos.length > 6) digitos = digitos.substring(0, 6);
    final mascarado = digitos.length > 2
        ? '${digitos.substring(0, 2)}/${digitos.substring(2)}'
        : digitos;
    return TextEditingValue(
      text: mascarado,
      selection: TextSelection.collapsed(offset: mascarado.length),
    );
  }
}
