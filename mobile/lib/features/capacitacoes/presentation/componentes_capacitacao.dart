// Peças visuais do módulo de capacitações, usadas na lista, nos alertas e no detalhe: textos e tom
// das situações, etiqueta de situação, mensagens de falha e cartão de colaborador. A situação
// aparece em texto e cor juntos, porque a cor sozinha não carrega a informação (RNF11).

import 'package:material_ui/material_ui.dart';

import '../../../core/api/erros.dart';
import '../../../shared/formularios/data.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../data/capacitacao.dart';

/// Mensagem das consultas do módulo quando o servidor responde com erro.
final descreverFalhaDeConsultaCapacitacao = criarDescritorDeFalha(
  porStatus: {
    400: usarMensagemDaApi(
      'A consulta foi recusada pelo servidor. Revise os dados e tente novamente.',
    ),
    403: fixa('Seu perfil não tem permissão para consultar capacitações.'),
    404: usarMensagemDaApi(
      'Colaborador não encontrado. Ele pode ter sido removido.',
    ),
  },
  padrao: 'Verifique sua conexão ou tente novamente em alguns instantes.',
);

/// Mensagem dos cadastros (certificação, treinamento e exigência), todos do Gestor de Segurança.
final descreverFalhaDeCadastroCapacitacao = criarDescritorDeFalha(
  porStatus: {
    400: usarMensagemDaApi(
      'O servidor recusou os dados. Revise os campos e tente novamente.',
    ),
    403: fixa(
      'Seu perfil não tem permissão para cadastrar capacitações. Apenas o Gestor de Segurança registra certificações, treinamentos e exigências.',
    ),
    404: usarMensagemDaApi(
      'Colaborador, tarefa ou EPI não encontrado. Volte e recarregue a lista.',
    ),
  },
  padrao: 'O servidor não confirmou o cadastro. Os dados preenchidos foram mantidos. Verifique a conexão e tente novamente.',
);

const textoSemCertificacoes = 'Sem certificações cadastradas';

/// Aviso das telas offline sobre os cadastros, como nos outros módulos.
const textoCadastrosOffline =
    'Cadastros e alterações voltam quando a conexão voltar.';

String plural(int quantidade, String singular, String plural) =>
    '$quantidade ${quantidade == 1 ? singular : plural}';

/// Data `dd/mm/aaaa`, ou o texto de reserva quando a resposta não trouxe a data.
String dataOuNaoInformada(DateTime? data, [String reserva = 'não informada']) =>
    data == null ? reserva : formatarData(data);

/// Rótulo das opções do filtro (UC02, cenário alternativo IV), com o prazo do alerta.
String rotuloDoFiltro(SituacaoCertificacao situacao, [int dias = 30]) =>
    switch (situacao) {
      SituacaoCertificacao.emDia => 'Em dia',
      SituacaoCertificacao.proximaDoVencimento =>
        'Próximas do vencimento (até $dias dias)',
      SituacaoCertificacao.vencida => 'Vencidas',
    };

TomAviso tomDaSituacao(SituacaoCertificacao? situacao) => switch (situacao) {
  SituacaoCertificacao.emDia => TomAviso.sucesso,
  SituacaoCertificacao.proximaDoVencimento => TomAviso.alerta,
  SituacaoCertificacao.vencida => TomAviso.perigo,
  null => TomAviso.info,
};

TomAviso tomDaSituacaoTreinamento(SituacaoTreinamento situacao) =>
    switch (situacao) {
      SituacaoTreinamento.realizado => TomAviso.sucesso,
      SituacaoTreinamento.pendente ||
      SituacaoTreinamento.proximoDoVencimento => TomAviso.alerta,
      SituacaoTreinamento.vencido => TomAviso.perigo,
    };

/// Situação exibida na lista e no detalhe: a mais crítica entre as certificações ou a ausência delas.
String rotuloDaSituacao(SituacaoCertificacao? situacao) =>
    situacao?.rotulo ?? textoSemCertificacoes;

/// Etiqueta colorida com o texto da situação. [assunto] entra no rótulo do leitor de tela
/// ("Situação das certificações: Vencida").
class EtiquetaSituacao extends StatelessWidget {
  const EtiquetaSituacao({
    super.key,
    required this.rotulo,
    required this.tom,
    this.assunto = 'Situação',
  });

  EtiquetaSituacao.certificacao(SituacaoCertificacao? situacao, {Key? key})
    : this(
        key: key,
        rotulo: rotuloDaSituacao(situacao),
        tom: tomDaSituacao(situacao),
        assunto: 'Situação das certificações',
      );

  EtiquetaSituacao.treinamento(SituacaoTreinamento situacao, {Key? key})
    : this(
        key: key,
        rotulo: situacao.rotulo,
        tom: tomDaSituacaoTreinamento(situacao),
        assunto: 'Situação do treinamento',
      );

  final String rotulo;
  final TomAviso tom;
  final String assunto;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final (frente, fundo) = switch (tom) {
      TomAviso.sucesso => (cores.sucesso, cores.sucessoFundo),
      TomAviso.alerta => (cores.alerta, cores.alertaFundo),
      TomAviso.perigo => (cores.perigo, cores.perigoFundo),
      TomAviso.info => (cores.info, cores.infoFundo),
    };
    return Semantics(
      label: '$assunto: $rotulo',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(TokensDimensoes.radius16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TokensDimensoes.space8,
            vertical: TokensDimensoes.space4,
          ),
          child: Text(
            rotulo,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: frente),
          ),
        ),
      ),
    );
  }
}

/// Cartão de um registro: título, etiqueta opcional e linhas de apoio. [aoTocar] nulo deixa o
/// cartão só para leitura.
class CartaoCapacitacao extends StatelessWidget {
  const CartaoCapacitacao({
    super.key,
    required this.titulo,
    this.etiqueta,
    this.linhas = const [],
    this.destaque,
    this.aoTocar,
    this.rotuloAcao,
  });

  final String titulo;
  final Widget? etiqueta;
  final List<String> linhas;

  /// Linha final em cor de perigo, como "Necessita de renovação".
  final String? destaque;
  final VoidCallback? aoTocar;

  /// Diz ao leitor de tela o que o toque faz ("Consultar capacitações de João").
  final String? rotuloAcao;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cores = context.cores;
    final secundario = textos.bodyMedium?.copyWith(
      color: cores.textoSecundario,
    );
    final destaque = this.destaque;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: aoTocar != null,
        hint: rotuloAcao,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.all(TokensDimensoes.space16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: textos.titleMedium),
                      if (etiqueta case final etiqueta?) ...[
                        const SizedBox(height: TokensDimensoes.space8),
                        etiqueta,
                      ],
                      if (linhas.isNotEmpty)
                        const SizedBox(height: TokensDimensoes.space8),
                      for (final linha in linhas)
                        Text(linha, style: secundario),
                      if (destaque != null)
                        Text(
                          destaque,
                          style: textos.bodyMedium?.copyWith(
                            color: cores.perigo,
                          ),
                        ),
                    ],
                  ),
                ),
                if (aoTocar != null)
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      color: cores.textoSecundario,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Título de seção com a contagem, para o leitor de tela anunciar como cabeçalho.
class TituloDeSecao extends StatelessWidget {
  const TituloDeSecao({
    super.key,
    required this.titulo,
    this.quantidade,
    this.descricao,
  });

  final String titulo;
  final int? quantidade;
  final String? descricao;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final descricao = this.descricao;
    return Padding(
      padding: const EdgeInsets.only(bottom: TokensDimensoes.space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              quantidade == null ? titulo : '$titulo ($quantidade)',
              style: textos.titleLarge,
            ),
          ),
          if (descricao != null)
            Text(
              descricao,
              style: textos.bodyMedium?.copyWith(
                color: context.cores.textoSecundario,
              ),
            ),
        ],
      ),
    );
  }
}

/// Lista com marcadores dentro de um aviso: cada item numa linha própria, para o leitor de tela
/// ler um de cada vez.
String itensComMarcador(Iterable<String> itens) =>
    itens.map((item) => '• $item').join('\n');

/// Botão de envio com o indicador de progresso e o "Cancelar" abaixo, como nos outros formulários.
class BotaoDeEnvio extends StatelessWidget {
  const BotaoDeEnvio({
    super.key,
    required this.enviando,
    required this.rotulo,
    required this.aoEnviar,
  });

  final bool enviando;
  final String rotulo;
  final VoidCallback aoEnviar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: enviando ? null : aoEnviar,
          icon: enviando
              ? const SizedBox.square(
                  dimension: TokensDimensoes.sizeIcon,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: Text(rotulo),
        ),
        const SizedBox(height: TokensDimensoes.space8),
        TextButton(
          onPressed: enviando ? null : () => Navigator.of(context).maybePop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
