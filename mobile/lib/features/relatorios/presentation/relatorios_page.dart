// Tela `/relatorios`, menu "Relatórios" (RF18, #326): Gestor de Segurança e Supervisor escolhem o
// relatório e o período (mês, ano ou um intervalo de até um ano), pré-visualizam o conteúdo e baixam
// o arquivo em PDF ou CSV. O arquivo fica salvo no aparelho e abre logo em seguida no aplicativo que
// lê o formato; "Compartilhar" envia por e-mail, Drive ou outro destino. O período é conferido aqui
// antes do envio e de novo no backend.
//
// Sem conexão (RNF08), a pré-visualização mostra a cópia local da conta e o download fica
// desabilitado com aviso: o arquivo é gerado pelo servidor e a emissão vai para a trilha de
// auditoria. A tela sabe que está sem conexão pela cópia local, pela pré-visualização ou pelo
// download que ficaram sem resposta do servidor; "Tentar de novo" libera os botões.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart' show ArquivoBaixado, FalhaApi;
import '../../../core/api/erros.dart';
import '../../../shared/arquivos/arquivos_do_aparelho.dart';
import '../../../shared/formularios/data.dart';
import '../../../shared/offline/cache_offline.dart';
import '../../../shared/offline/conteudo_com_cache.dart';
import '../../../shared/tema/cores_safeplace.dart';
import '../../../shared/tema/tokens.g.dart';
import '../../../shared/widgets/aviso.dart';
import '../../../shared/widgets/campos.dart';
import '../../../shared/widgets/estados.dart';
import '../data/relatorio.dart';
import '../data/relatorios_api.dart';
import '../domain/validacao_periodo.dart';
import 'previa_relatorio.dart';

/// Mensagens das falhas de pré-visualização e de download. 400 traz o motivo do backend (período
/// inválido, tipo ou formato desconhecido).
final descreverFalhaDeRelatorio = criarDescritorDeFalha(
  porStatus: {
    403: fixa('Seu perfil não tem permissão para emitir relatórios.'),
  },
  padrao: 'Não foi possível gerar o relatório. Tente novamente em alguns instantes.',
);

const tituloDownloadOffline = 'Download indisponível sem conexão';

const textoDownloadOffline =
    'O arquivo é gerado pelo servidor e a emissão fica registrada na auditoria, então o download volta quando a conexão voltar.';

const textoFalhaAoSalvar =
    'O relatório foi gerado, mas não foi possível salvá-lo no aparelho. Verifique o espaço livre e tente novamente.';

/// Aviso quando o arquivo foi salvo mas não abriu.
String textoSemAbrir(ArquivoSalvo salvo, ResultadoAbertura resultado) =>
    resultado == ResultadoAbertura.semAplicativo
    ? 'Nenhum aplicativo deste aparelho abre arquivos ${salvo.formato}. Use Compartilhar para enviar ao Drive, por e-mail ou para outro aparelho.'
    : 'Não foi possível abrir o arquivo. Tente de novo ou use Compartilhar.';

/// `text/csv;charset=UTF-8` vira `text/csv`, que é o que o sistema usa para achar o aplicativo.
String tipoSemParametros(String tipoConteudo) =>
    tipoConteudo.split(';').first.trim();

/// Falha em que o servidor não respondeu (rede, timeout).
bool semResposta(Object? erro) => erro is FalhaApi && erro.semResposta;

/// Arquivo já salvo no aparelho, para abrir ou compartilhar de novo sem baixar outra vez.
typedef ArquivoSalvo = ({
  String nome,
  String caminho,
  String tipoConteudo,
  String formato,
});

class RelatoriosPage extends ConsumerStatefulWidget {
  const RelatoriosPage({super.key, this.agora});

  /// Data de referência dos valores iniciais do período; nos testes, fixa.
  final DateTime? agora;

  @override
  ConsumerState<RelatoriosPage> createState() => _RelatoriosPageState();
}

class _RelatoriosPageState extends ConsumerState<RelatoriosPage> {
  final _form = GlobalKey<FormState>();
  late final DateTime _hoje = hoje(widget.agora);
  late final _mes = TextEditingController(text: formatarMes(_hoje));
  late final _ano = TextEditingController(text: '${_hoje.year}');
  late final _inicio = TextEditingController(
    text: formatarData(DateTime(_hoje.year, _hoje.month)),
  );
  late final _fim = TextEditingController(text: formatarData(_hoje));

  var _tipo = TipoRelatorio.acidentes;

  // Abre no ano corrente: o mês corrente costuma estar vazio no começo do mês (como o web).
  var _recorte = Recorte.anual;
  PedidoRelatorio? _pedido;
  FormatoRelatorio? _baixando;
  String? _falhaDownload;
  ArquivoSalvo? _salvo;

  /// Aviso de que o arquivo salvo não abriu (sem aplicativo para o formato ou falha do sistema).
  String? _avisoAbertura;

  /// Um download ficou sem resposta do servidor: os botões ficam desabilitados até "Tentar de novo".
  var _semConexao = false;

  @override
  void dispose() {
    _mes.dispose();
    _ano.dispose();
    _inicio.dispose();
    _fim.dispose();
    super.dispose();
  }

  /// Período do formulário, ou `null` com a mensagem no campo a corrigir.
  Periodo? _lerPeriodo() {
    if (!_form.currentState!.validate()) return null;
    return validarPeriodo(
      RascunhoPeriodo(
        recorte: _recorte,
        mes: _mes.text,
        ano: _ano.text,
        inicio: _inicio.text,
        fim: _fim.text,
      ),
    ).periodo;
  }

  void _previsualizar() {
    final periodo = _lerPeriodo();
    if (periodo == null) return;
    final pedido = (tipo: _tipo, periodo: periodo);
    // O mesmo pedido de novo busca dados atuais, em vez de ficar na resposta anterior.
    if (pedido == _pedido) ref.invalidate(relatorioProvider(pedido));
    setState(() => _pedido = pedido);
  }

  /// Libera os downloads e, se houver pré-visualização, consulta o servidor de novo.
  void _tentarDeNovo() {
    final pedido = _pedido;
    if (pedido != null) ref.invalidate(relatorioProvider(pedido));
    setState(() => _semConexao = false);
  }

  Future<void> _baixar(FormatoRelatorio formato) async {
    final periodo = _lerPeriodo();
    if (periodo == null) return;
    final tipo = _tipo;
    setState(() {
      _baixando = formato;
      _falhaDownload = null;
      _avisoAbertura = null;
      _salvo = null;
    });
    final ArquivoBaixado arquivo;
    try {
      arquivo = await ref
          .read(relatorioRepositoryProvider)
          .baixar(tipo, periodo, formato);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _baixando = null;
        // Sem resposta do servidor, a tela passa ao estado sem conexão em vez de mostrar erro.
        if (semResposta(erro)) {
          _semConexao = true;
        } else {
          _falhaDownload = descreverFalhaDeRelatorio(erro);
        }
      });
      return;
    }
    final nome = arquivo.nome ?? nomePadraoDoArquivo(tipo, periodo, formato);
    final String caminho;
    try {
      caminho = await ref
          .read(arquivosDoAparelhoProvider)
          .salvar(nome, arquivo.bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _baixando = null;
        _falhaDownload = textoFalhaAoSalvar;
      });
      return;
    }
    final ArquivoSalvo salvo = (
      nome: nome,
      caminho: caminho,
      tipoConteudo: tipoSemParametros(
        arquivo.tipoConteudo ?? formato.tipoConteudo,
      ),
      formato: formato.codigo,
    );
    if (!mounted) return;
    setState(() {
      _baixando = null;
      _salvo = salvo;
    });
    await _abrir(salvo);
  }

  /// Abre no aplicativo do sistema que lê o formato; sem ele, avisa e sugere compartilhar.
  Future<void> _abrir(ArquivoSalvo salvo) async {
    setState(() => _avisoAbertura = null);
    ResultadoAbertura resultado;
    try {
      resultado = await ref
          .read(arquivosDoAparelhoProvider)
          .abrir(salvo.caminho, tipoConteudo: salvo.tipoConteudo);
    } catch (_) {
      resultado = ResultadoAbertura.falha;
    }
    if (!mounted || resultado == ResultadoAbertura.aberto) return;
    setState(() => _avisoAbertura = textoSemAbrir(salvo, resultado));
  }

  Future<void> _compartilhar(ArquivoSalvo salvo) async {
    try {
      await ref
          .read(arquivosDoAparelhoProvider)
          .compartilhar(
            salvo.caminho,
            tipoConteudo: salvo.tipoConteudo,
            assunto: salvo.nome,
          );
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _avisoAbertura = 'A folha de compartilhamento não abriu. Tente compartilhar de novo.',
      );
    }
  }

  // Cada recorte tem os próprios campos (com chave), então o erro de um não passa para o outro.
  void _mudarRecorte(Recorte recorte) => setState(() => _recorte = recorte);

  @override
  Widget build(BuildContext context) {
    final pedido = _pedido;
    final consulta = pedido == null
        ? null
        : ref.watch(relatorioProvider(pedido));
    final previaOffline =
        (consulta?.value?.somenteLeitura ?? false) ||
        (consulta is AsyncError<Consultado<Relatorio>> &&
            semResposta(consulta.error));
    final offline = _semConexao || previaOffline;
    final secundario = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.cores.textoSecundario);
    final ocupado = _baixando != null;
    return RefreshIndicator(
      onRefresh: () async {
        if (pedido == null) return;
        await ref
            .refresh(relatorioProvider(pedido).future)
            .then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.all(TokensDimensoes.layoutMobilePadding),
        children: [
          Text(
            'Emita relatórios estatísticos de acidentes, treinamentos e áreas de risco por mês, por ano ou por um período de até um ano, em PDF ou CSV.',
            style: secundario,
          ),
          const SizedBox(height: TokensDimensoes.space16),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CampoSelecao<TipoRelatorio>(
                  rotulo: 'Relatório',
                  valor: _tipo,
                  ajuda: _tipo.descricao,
                  habilitado: !ocupado,
                  opcoes: [
                    for (final tipo in TipoRelatorio.values)
                      (valor: tipo, rotulo: tipo.rotulo),
                  ],
                  aoMudar: (tipo) {
                    if (tipo != null) setState(() => _tipo = tipo);
                  },
                ),
                const SizedBox(height: TokensDimensoes.space16),
                _EscolhaDoRecorte(
                  recorte: _recorte,
                  habilitado: !ocupado,
                  aoMudar: _mudarRecorte,
                ),
                const SizedBox(height: TokensDimensoes.space12),
                ..._camposDoPeriodo(ocupado),
              ],
            ),
          ),
          const SizedBox(height: TokensDimensoes.space16),
          OutlinedButton.icon(
            onPressed: ocupado ? null : _previsualizar,
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Pré-visualizar'),
          ),
          const SizedBox(height: TokensDimensoes.space8),
          Row(
            children: [
              for (final formato in FormatoRelatorio.values) ...[
                if (formato != FormatoRelatorio.values.first)
                  const SizedBox(width: TokensDimensoes.space8),
                Expanded(
                  child: _BotaoDeDownload(
                    formato: formato,
                    baixando: _baixando == formato,
                    aoBaixar: ocupado || offline
                        ? null
                        : () => _baixar(formato),
                  ),
                ),
              ],
            ],
          ),
          if (offline) ...[
            const SizedBox(height: TokensDimensoes.space16),
            Aviso(
              tom: TomAviso.alerta,
              anunciar: true,
              titulo: tituloDownloadOffline,
              mensagem: textoDownloadOffline,
              rotuloAcao: 'Tentar de novo',
              aoAgir: _tentarDeNovo,
            ),
          ],
          if (_falhaDownload != null) ...[
            const SizedBox(height: TokensDimensoes.space16),
            Aviso(
              tom: TomAviso.perigo,
              anunciar: true,
              titulo: 'O arquivo não foi gerado.',
              mensagem: _falhaDownload,
            ),
          ],
          if (_salvo case final salvo?) ...[
            const SizedBox(height: TokensDimensoes.space16),
            Aviso(
              tom: TomAviso.sucesso,
              anunciar: true,
              titulo: 'Relatório baixado: ${salvo.nome}.',
              mensagem: 'O arquivo ficou salvo no aparelho.',
            ),
            if (_avisoAbertura != null) ...[
              const SizedBox(height: TokensDimensoes.space8),
              Aviso(
                tom: TomAviso.alerta,
                anunciar: true,
                titulo: 'O arquivo não abriu.',
                mensagem: _avisoAbertura,
              ),
            ],
            const SizedBox(height: TokensDimensoes.space8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _abrir(salvo),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Abrir'),
                  ),
                ),
                const SizedBox(width: TokensDimensoes.space8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _compartilhar(salvo),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Compartilhar'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: TokensDimensoes.space24),
          if (consulta == null)
            const EstadoVazio(
              icone: Icons.bar_chart_outlined,
              titulo: 'Escolha o relatório e o período',
              descricao: 'Use Pré-visualizar para conferir o conteúdo na tela antes de baixar o arquivo.',
            )
          else
            ConteudoComCache<Relatorio>(
              valor: consulta,
              carregando: 'Gerando a pré-visualização...',
              falha: 'Não foi possível carregar a pré-visualização.',
              descreverFalha: descreverFalhaDeRelatorio,
              aoTentarDeNovo: () => ref.invalidate(relatorioProvider(pedido!)),
              construir: (relatorio, _) =>
                  PreviaRelatorio(relatorio: relatorio),
            ),
        ],
      ),
    );
  }

  List<Widget> _camposDoPeriodo(bool ocupado) => switch (_recorte) {
    Recorte.mensal => [
      CampoTexto(
        key: const ValueKey('mes'),
        rotulo: 'Mês',
        controlador: _mes,
        habilitado: !ocupado,
        dica: 'mm/aaaa',
        teclado: TextInputType.number,
        formatadores: const [MascaraMes()],
        validador: validarMes,
      ),
    ],
    Recorte.anual => [
      CampoTexto(
        key: const ValueKey('ano'),
        rotulo: 'Ano',
        controlador: _ano,
        habilitado: !ocupado,
        dica: 'aaaa',
        teclado: TextInputType.number,
        tamanhoMaximo: 4,
        validador: validarAno,
      ),
    ],
    Recorte.personalizado => [
      CampoTexto(
        key: const ValueKey('inicio'),
        rotulo: 'Data inicial',
        controlador: _inicio,
        habilitado: !ocupado,
        dica: 'dd/mm/aaaa',
        teclado: TextInputType.number,
        formatadores: const [MascaraData()],
        validador: validarInicio,
      ),
      const SizedBox(height: TokensDimensoes.space16),
      CampoTexto(
        key: const ValueKey('fim'),
        rotulo: 'Data final',
        controlador: _fim,
        habilitado: !ocupado,
        dica: 'dd/mm/aaaa',
        ajuda: 'Igual ou posterior à inicial, em até um ano.',
        teclado: TextInputType.number,
        formatadores: const [MascaraData()],
        validador: (valor) => validarFim(valor, inicio: _inicio.text),
      ),
    ],
  };
}

/// Mensal, anual ou personalizado, um de cada vez.
class _EscolhaDoRecorte extends StatelessWidget {
  const _EscolhaDoRecorte({
    required this.recorte,
    required this.habilitado,
    required this.aoMudar,
  });

  final Recorte recorte;
  final bool habilitado;
  final ValueChanged<Recorte> aoMudar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Período',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(
              'Período',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: TokensDimensoes.space4),
          Wrap(
            spacing: TokensDimensoes.space8,
            runSpacing: TokensDimensoes.space4,
            children: [
              for (final opcao in Recorte.values)
                ChoiceChip(
                  label: Text(opcao.rotulo),
                  selected: recorte == opcao,
                  onSelected: habilitado ? (_) => aoMudar(opcao) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BotaoDeDownload extends StatelessWidget {
  const _BotaoDeDownload({
    required this.formato,
    required this.baixando,
    required this.aoBaixar,
  });

  final FormatoRelatorio formato;
  final bool baixando;
  final VoidCallback? aoBaixar;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: aoBaixar,
      icon: baixando
          ? const SizedBox.square(
              dimension: TokensDimensoes.sizeIcon,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.download_outlined),
      label: Text(
        baixando ? 'Baixando ${formato.codigo}...' : 'Baixar ${formato.codigo}',
      ),
    );
  }
}
