// Suíte de integração real (#349) no emulador Android contra o backend do `docker-compose.yml`:
//
// ```bash
// flutter test integration_test/integracao_real_test.dart \
//   --dart-define=API_URL=http://10.0.2.2:8080/api \
//   -d <id-do-emulador>
// ```
//
// Reaproveita os cenários de `test/fumaca/cenarios_de_fumaca.dart` para Gestor de Segurança e
// Supervisor com as contas de demonstração da migração V17, semeando uma massa única por execução
// pela própria API real.

import 'package:integration_test/integration_test.dart';
import 'package:safeplace/core/api/api_client.dart';
import 'package:safeplace/core/api/dio_api_client.dart';
import 'package:safeplace/core/config.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/data/areas_risco_api.dart';
import 'package:safeplace/features/areas_risco/domain/area_risco_repository.dart';
import 'package:safeplace/features/autenticacao/data/autenticacao_api.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacao.dart';
import 'package:safeplace/features/capacitacoes/data/capacitacoes_api.dart';
import 'package:safeplace/features/capacitacoes/domain/capacitacao_repository.dart';
import 'package:safeplace/features/emprestimos/data/emprestimos_api.dart';
import 'package:safeplace/features/emprestimos/domain/emprestimo_repository.dart';
import 'package:safeplace/features/epis/data/epi.dart';
import 'package:safeplace/features/epis/data/epis_api.dart';
import 'package:safeplace/features/epis/domain/epi_repository.dart';
import 'package:safeplace/features/ocorrencias/data/ocorrencia.dart';
import 'package:safeplace/features/ocorrencias/data/ocorrencias_api.dart';
import 'package:safeplace/features/ocorrencias/domain/ocorrencia_repository.dart';
import 'package:safeplace/features/tarefas/data/tarefas_api.dart';
import 'package:safeplace/features/tarefas/domain/tarefa_repository.dart';
import 'package:safeplace/features/usuarios/data/usuarios_api.dart';
import 'package:safeplace/features/usuarios/domain/cadastro_de_usuarios.dart';
import 'package:safeplace/shared/formularios/data.dart';

import '../test/fumaca/cenarios_de_fumaca.dart';
import '../test/fumaca/servidor_de_fumaca.dart'
    show emailGestor, emailSupervisor, senhaDemonstracao;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registrarCenariosDeFumaca(
    baseUrl: urlDaApi,
    prepararDados: () => _prepararDadosReais(urlDaApi),
    nomeGrupo: 'integração real',
  );
}

Future<DioApiClient> _clienteAutenticado(
  String baseUrl,
  String email,
  String senha,
) async {
  String? token;
  final cliente = DioApiClient(
    baseUrl: baseUrl,
    tokenAtual: () => token,
    aoExpirar: () {},
  );
  final autenticador = AutenticacaoApi(cliente);
  final limite = DateTime.now().add(const Duration(seconds: 60));

  while (true) {
    try {
      final sessao = await autenticador.autenticar(email, senha);
      token = sessao.token;
      return cliente;
    } on FalhaApi catch (erro) {
      if (!erro.semResposta || DateTime.now().isAfter(limite)) rethrow;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
}

/// Gera CPF válido (11 dígitos) aceito pelo `CpfValidador` do backend.
String _gerarCpfValido(int semente) {
  final baseTexto = (100000000 + (semente.abs() % 899999999))
      .toString()
      .substring(0, 9);
  final base = [for (final c in baseTexto.split('')) int.parse(c)];
  if (base.every((d) => d == base.first)) {
    base[8] = (base[8] + 1) % 10;
  }

  int digito(List<int> digitos, int pesoInicial) {
    var soma = 0;
    for (var i = 0; i < digitos.length; i++) {
      soma += digitos[i] * (pesoInicial - i);
    }
    final resto = soma % 11;
    return resto < 2 ? 0 : 11 - resto;
  }

  final d1 = digito(base, 10);
  final d2 = digito([...base, d1], 11);
  return [...base, d1, d2].join();
}

/// Semeia a massa mínima necessária na API real para exercitar todos os módulos nos dois perfis.
Future<DadosDeFumaca> _prepararDadosReais(String baseUrl) async {
  final clienteGestor = await _clienteAutenticado(
    baseUrl,
    emailGestor,
    senhaDemonstracao,
  );
  final clienteSupervisor = await _clienteAutenticado(
    baseUrl,
    emailSupervisor,
    senhaDemonstracao,
  );

  final agora = DateTime.now();
  final semente = agora.millisecondsSinceEpoch;
  final sufixo = semente
      .toRadixString(36)
      .substring(semente.toRadixString(36).length - 5);
  final cpfAna = _gerarCpfValido(semente + 11);
  final cpfJoao = _gerarCpfValido(semente + 29);
  final caUnico = '${10000 + (semente % 89999)}';

  final usuariosApi = UsuariosApi(clienteGestor);
  final areasApi = AreasRiscoApi(clienteGestor);
  final episApi = EpisApi(clienteGestor);
  final emprestimosApi = EmprestimosApi(clienteGestor);
  final ocorrenciasSupervisorApi = OcorrenciasApi(clienteSupervisor);
  final tarefasApi = TarefasApi(clienteGestor);
  final capacitacoesApi = CapacitacoesApi(clienteGestor);

  final colabAna = await usuariosApi.cadastrarColaborador(
    DadosPessoa(
      nome: 'Ana Fumaça $sufixo',
      cpf: cpfAna,
      dataNascimento: DateTime(1992, 4, 12),
    ),
  );
  final colabJoao = await usuariosApi.cadastrarColaborador(
    DadosPessoa(
      nome: 'João Fumaça $sufixo',
      cpf: cpfJoao,
      dataNascimento: DateTime(1989, 8, 20),
    ),
  );

  final setor = await areasApi.cadastrarSetor(
    DadosSetor(
      nome: 'Setor Fumaça $sufixo',
      localizacao: 'Galpão $sufixo',
      status: NivelPerigo.alto,
    ),
  );

  final epi = await episApi.cadastrar(
    DadosCadastroEpi(
      nome: 'Cinto Fumaça $sufixo',
      numeroCa: caUnico,
      quantidade: 10,
      estoqueMinimo: 2,
      dataValidadeCa: agora.add(const Duration(days: 365)),
      classificacao: ClassificacaoEpi.protecaoContraQuedas,
      vidaUtilDias: 180,
      localizacao: setor.nome,
    ),
  );

  final area = await areasApi.cadastrarArea(
    DadosCadastroAreaRisco(
      codigo: 'AR-${sufixo.toUpperCase()}',
      nome: 'Caldeiraria $sufixo',
      nivelPerigo: NivelPerigo.alto,
      setorId: setor.id,
      agentesRisco: const ['Calor', 'Ruído'],
      limites: 'Limite térmico operacional',
      episObrigatoriosIds: [epi.id!],
    ),
  );

  // Dois empréstimos ativos: o Gestor devolve um e o Supervisor devolve o outro.
  final devolucaoPrevista = agora.add(const Duration(days: 30));
  await emprestimosApi.registrarEntrega(
    DadosEntrega(
      epiId: epi.id!,
      colaboradorId: colabAna.id!,
      dataDevolucaoPrevista: devolucaoPrevista,
    ),
  );
  await emprestimosApi.registrarEntrega(
    DadosEntrega(
      epiId: epi.id!,
      colaboradorId: colabJoao.id!,
      dataDevolucaoPrevista: devolucaoPrevista,
    ),
  );

  // Registrada pelo Supervisor para aparecer para ambos os perfis e gerar notificação ao Gestor.
  final ocorrencia = await ocorrenciasSupervisorApi.registrar(
    DadosOcorrencia(
      tipo: TipoOcorrencia.acidente,
      dataOcorrencia: '${dataIso(agora)}T09:00:00',
      descricao: 'Corte na prensa $sufixo',
      areaId: area.id!,
      colaboradorId: colabJoao.id!,
      causaRaiz: CausaRaiz.fatorHumano,
      gravidade: NivelPerigo.alto,
      tipoLesao: 'Corte',
      dano: 'Ferimento leve',
      destino: 'Ambulatório',
    ),
  );

  final tarefa = await tarefasApi.cadastrar(
    DadosTarefa(
      descricao: 'Solda em altura $sufixo',
      areaRiscoId: area.id,
      setoresIds: [setor.id!],
      nivelPerigo: NivelPerigo.alto,
    ),
  );
  await tarefasApi.vincularEpis(tarefa.id!, [epi.id!]);

  final exigenciaBloqueio = 'NR-33 Espaço Confinado $sufixo';
  await capacitacoesApi.definirExigencia(
    DadosExigencia(
      nomeCapacitacao: exigenciaBloqueio,
      tipo: TipoCapacitacao.certificacao,
      alvo: AlvoExigencia.tarefa,
      alvoId: tarefa.id!,
    ),
  );

  final certificacaoJoao = 'NR-35 Trabalho em Altura $sufixo';
  await capacitacoesApi.cadastrarCertificacao(
    DadosCertificacao(
      colaboradorId: colabJoao.id!,
      nome: certificacaoJoao,
      dataEmissao: dataIso(agora.subtract(const Duration(days: 30))),
      dataVencimento: dataIso(agora.add(const Duration(days: 330))),
    ),
  );

  return DadosDeFumaca(
    textoNotificacao: area.nome,
    ocorrenciaDescricao: ocorrencia.descricao,
    ocorrenciaRota: '/ocorrencias/${ocorrencia.id}',
    ocorrenciaDetalheEsperado: ocorrencia.protocoloCat ?? area.nome,
    epiNome: epi.nome,
    epiRota: '/epis/${epi.id}',
    colaboradorBuscaTermo: 'ana fumaça $sufixo',
    colaboradorBuscadoNome: colabAna.nome,
    colaboradorAusenteNaBusca: colabJoao.nome,
    areaNome: area.nome,
    areaRota: '/areas-risco/${area.id}',
    tarefaDescricao: tarefa.descricao,
    tarefaRota: '/tarefas/${tarefa.id}',
    colaboradorCapacitacaoNome: colabJoao.nome,
    colaboradorCapacitacaoRota: '/capacitacoes/${colabJoao.id}',
    capacitacaoEsperada: certificacaoJoao,
    cpfDuplicado: cpfJoao,
    colaboradorBloqueadoNome: colabJoao.nome,
    motivosBloqueio: [exigenciaBloqueio],
  );
}
