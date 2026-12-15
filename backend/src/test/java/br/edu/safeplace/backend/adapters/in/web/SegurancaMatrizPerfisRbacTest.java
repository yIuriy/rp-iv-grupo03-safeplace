/*
 * Issue #347: completa a matriz de perfis (RNF03) do SecurityConfig nas rotas de relatórios,
 * empréstimos, setores, capacitações e EPIs, com um caso permitido e um negado por regra, e cobre por
 * HTTP os endpoints de consulta que ainda não tinham teste (EPI por id, empréstimo por id, EPIs
 * disponíveis para empréstimo e alocações de uma tarefa).
 */
package br.edu.safeplace.backend.adapters.in.web;

import br.edu.safeplace.backend.application.dto.output.AlocacaoTarefaOutputDTO;
import br.edu.safeplace.backend.application.dto.output.ArquivoRelatorioOutputDTO;
import br.edu.safeplace.backend.application.dto.output.EmprestimoOutputDTO;
import br.edu.safeplace.backend.application.dto.output.EpiOutputDTO;
import br.edu.safeplace.backend.application.dto.output.RelatorioOutputDTO;
import br.edu.safeplace.backend.application.dto.output.SetorOutputDTO;
import br.edu.safeplace.backend.application.port.in.capacitacao.AcompanharCapacitacoesUseCase;
import br.edu.safeplace.backend.application.port.in.AlocarColaboradorTarefaUseCase;
import br.edu.safeplace.backend.application.port.in.capacitacao.CadastrarCapacitacaoUseCase;
import br.edu.safeplace.backend.application.port.in.ClassificarTarefaUseCase;
import br.edu.safeplace.backend.application.port.in.capacitacao.ConsultarCapacitacaoUseCase;
import br.edu.safeplace.backend.application.port.in.ControlarEmprestimoUseCase;
import br.edu.safeplace.backend.application.port.in.ControlarManutencaoEpiUseCase;
import br.edu.safeplace.backend.application.port.in.EmitirRelatorioUseCase;
import br.edu.safeplace.backend.application.port.in.GerenciarEpiTarefaUseCase;
import br.edu.safeplace.backend.application.port.in.GerenciarEpiUseCase;
import br.edu.safeplace.backend.application.port.in.GerenciarSetorUseCase;
import br.edu.safeplace.backend.application.port.out.GerenciadorToken;
import br.edu.safeplace.backend.config.RestSegurancaExceptionHandler;
import br.edu.safeplace.backend.config.SecurityConfig;
import br.edu.safeplace.backend.domain.comum.NivelPerigo;
import br.edu.safeplace.backend.domain.emprestimo.ClassificacaoEmprestimo;
import br.edu.safeplace.backend.domain.emprestimo.exception.EmprestimoNaoEncontradoException;
import br.edu.safeplace.backend.domain.epi.StatusEpi;
import br.edu.safeplace.backend.domain.epi.exception.EpiNaoEncontradoException;
import br.edu.safeplace.backend.domain.tarefa.exception.TarefaNaoEncontradaException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({
        RelatorioController.class,
        EmprestimoController.class,
        SetorController.class,
        CapacitacaoController.class,
        CapacitacaoCadastroController.class,
        EpiController.class,
        TarefaController.class
})
@Import({SecurityConfig.class, RestSegurancaExceptionHandler.class})
@DisplayName("Matriz de perfis do SecurityConfig e endpoints de consulta sem teste HTTP (Issue #347)")
class SegurancaMatrizPerfisRbacTest {

    private static final String GESTOR = "GESTOR_SEGURANCA";
    private static final String SUPERVISOR = "SUPERVISOR";
    private static final String NAO_AUTORIZADO = "Não Autorizado";
    private static final String ACESSO_PROIBIDO = "Acesso Proibido";
    private static final String NAO_ENCONTRADO = "Não Encontrado";

    private static final String JSON_SETOR = """
            {
                "nome": "Galpão Principal",
                "descricao": "Montagem estrutural",
                "localizacao": "Bloco A",
                "status": "ALTO"
            }
            """;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private EmitirRelatorioUseCase emitirRelatorioUseCase;

    @MockitoBean
    private ControlarEmprestimoUseCase controlarEmprestimoUseCase;

    @MockitoBean
    private GerenciarSetorUseCase gerenciarSetorUseCase;

    @MockitoBean
    private AcompanharCapacitacoesUseCase acompanharCapacitacoesUseCase;

    @MockitoBean
    private CadastrarCapacitacaoUseCase cadastrarCapacitacaoUseCase;

    @MockitoBean
    private GerenciarEpiUseCase gerenciarEpiUseCase;

    @MockitoBean
    private ControlarManutencaoEpiUseCase controlarManutencaoEpiUseCase;

    @MockitoBean
    private ClassificarTarefaUseCase classificarTarefaUseCase;

    @MockitoBean
    private AlocarColaboradorTarefaUseCase alocarColaboradorTarefaUseCase;

    @MockitoBean
    private GerenciarEpiTarefaUseCase gerenciarEpiTarefaUseCase;

    @MockitoBean
    private ConsultarCapacitacaoUseCase consultarCapacitacaoUseCase;

    @MockitoBean
    private GerenciadorToken gerenciadorToken;

    private static EpiOutputDTO capacete() {
        return new EpiOutputDTO(1, "Capacete H-700", "CA-12345", 20, 5, StatusEpi.DISPONIVEL,
                LocalDate.of(2028, 6, 30), 365, false, null, null);
    }

    private static EmprestimoOutputDTO emprestimoAtrasado() {
        return new EmprestimoOutputDTO(7, 1, "Capacete H-700", 3, "João da Silva", 2,
                LocalDateTime.of(2026, 9, 21, 9, 0), LocalDate.of(2026, 9, 28), null, null, null,
                ClassificacaoEmprestimo.INDISPONIVEL, true, "Termo de cautela", null);
    }

    private static RelatorioOutputDTO relatorioDeAcidentes() {
        return new RelatorioOutputDTO("acidentes", "Relatório de acidentes",
                LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30),
                LocalDateTime.of(2026, 12, 1, 8, 0), true, List.of());
    }

    private ResultActions verificarErro(ResultActions resultado, String erro) throws Exception {
        return resultado
                .andExpect(jsonPath("$.error").value(erro))
                .andExpect(jsonPath("$.timestamp").exists())
                .andExpect(jsonPath("$.status").isNumber())
                .andExpect(jsonPath("$.message").isString());
    }

    @Nested
    @DisplayName("Relatórios: GET para os dois perfis, qualquer outro método negado (denyAll)")
    class Relatorios {

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor pré-visualiza um relatório")
        void supervisorPreVisualizaRelatorio() throws Exception {
            when(emitirRelatorioUseCase.gerar(eq("acidentes"), isNull(), isNull())).thenReturn(relatorioDeAcidentes());

            mockMvc.perform(get("/api/relatorios/acidentes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("acidentes"))
                    .andExpect(jsonPath("$.semRegistros").value(true));
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor baixa o arquivo de um relatório")
        void supervisorBaixaArquivo() throws Exception {
            byte[] csv = "data;descricao\n".getBytes();
            when(emitirRelatorioUseCase.exportar(eq("acidentes"), isNull(), isNull(), eq("CSV")))
                    .thenReturn(new ArquivoRelatorioOutputDTO("acidentes.csv", "text/csv", csv));

            mockMvc.perform(get("/api/relatorios/acidentes/arquivo").param("formato", "CSV"))
                    .andExpect(status().isOk())
                    .andExpect(header().string("Content-Disposition", "attachment; filename=\"acidentes.csv\""))
                    .andExpect(content().bytes(csv));
        }

        @Test
        @DisplayName("Sem token, a consulta de relatório devolve 401")
        void anonimoNaoConsultaRelatorio() throws Exception {
            verificarErro(mockMvc.perform(get("/api/relatorios/acidentes"))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }

        @ParameterizedTest(name = "{0} /api/relatorios/acidentes como Supervisor devolve 403")
        @ValueSource(strings = {"POST", "PUT", "PATCH", "DELETE"})
        @WithMockUser(roles = SUPERVISOR)
        void supervisorSoTemLeitura(String metodo) throws Exception {
            verificarErro(mockMvc.perform(request(HttpMethod.valueOf(metodo), "/api/relatorios/acidentes"))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }

        @ParameterizedTest(name = "{0} /api/relatorios/acidentes como Gestor devolve 403")
        @ValueSource(strings = {"POST", "PUT", "PATCH", "DELETE"})
        @WithMockUser(roles = GESTOR)
        void gestorTambemSoTemLeitura(String metodo) throws Exception {
            verificarErro(mockMvc.perform(request(HttpMethod.valueOf(metodo), "/api/relatorios/acidentes"))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }
    }

    @Nested
    @DisplayName("Empréstimos: liberados para Gestor e Supervisor, bloqueados sem token")
    class Emprestimos {

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("GET /api/emprestimos/{id} devolve o detalhe com o atraso")
        void supervisorConsultaEmprestimoPorId() throws Exception {
            when(controlarEmprestimoUseCase.buscarPorId(7)).thenReturn(emprestimoAtrasado());

            mockMvc.perform(get("/api/emprestimos/7"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.id").value(7))
                    .andExpect(jsonPath("$.epiNome").value("Capacete H-700"))
                    .andExpect(jsonPath("$.colaboradorNome").value("João da Silva"))
                    .andExpect(jsonPath("$.atrasado").value(true));
        }

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("GET /api/emprestimos/{id} de empréstimo inexistente devolve 404")
        void emprestimoInexistenteDevolve404() throws Exception {
            when(controlarEmprestimoUseCase.buscarPorId(99)).thenThrow(new EmprestimoNaoEncontradoException(99));

            verificarErro(mockMvc.perform(get("/api/emprestimos/99"))
                    .andExpect(status().isNotFound()), NAO_ENCONTRADO);
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor lista os EPIs disponíveis para o seletor da entrega")
        void supervisorListaEpisDisponiveis() throws Exception {
            when(controlarEmprestimoUseCase.listarEpisDisponiveis()).thenReturn(List.of(capacete()));

            mockMvc.perform(get("/api/emprestimos/epis-disponiveis"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].id").value(1))
                    .andExpect(jsonPath("$[0].nome").value("Capacete H-700"))
                    .andExpect(jsonPath("$[0].status").value("DISPONIVEL"));
        }

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("Gestor recebe lista vazia quando nenhum EPI está disponível")
        void gestorRecebeListaVaziaDeEpisDisponiveis() throws Exception {
            when(controlarEmprestimoUseCase.listarEpisDisponiveis()).thenReturn(List.of());

            mockMvc.perform(get("/api/emprestimos/epis-disponiveis"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(0));
        }

        @ParameterizedTest(name = "GET {0} sem token devolve 401")
        @ValueSource(strings = {"/api/emprestimos/7", "/api/emprestimos/epis-disponiveis"})
        void anonimoNaoConsultaEmprestimos(String rota) throws Exception {
            verificarErro(mockMvc.perform(get(rota))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }

        @Test
        @DisplayName("POST /api/emprestimos/{id}/devolucao sem token devolve 401")
        void anonimoNaoRegistraDevolucao() throws Exception {
            verificarErro(mockMvc.perform(post("/api/emprestimos/7/devolucao")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"estado\": \"APTO\"}"))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }
    }

    @Nested
    @DisplayName("Setores: leitura para os dois perfis, escrita só do Gestor")
    class Setores {

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("Gestor cadastra setor")
        void gestorCadastraSetor() throws Exception {
            when(gerenciarSetorUseCase.cadastrar(any(), any())).thenReturn(
                    new SetorOutputDTO(1, "Galpão Principal", "Montagem estrutural", "Bloco A", NivelPerigo.ALTO));

            mockMvc.perform(post("/api/setores").contentType(MediaType.APPLICATION_JSON).content(JSON_SETOR))
                    .andExpect(status().isCreated());
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor lista setores")
        void supervisorListaSetores() throws Exception {
            when(gerenciarSetorUseCase.listar()).thenReturn(List.of());

            mockMvc.perform(get("/api/setores")).andExpect(status().isOk());
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor não cadastra setor")
        void supervisorNaoCadastraSetor() throws Exception {
            verificarErro(mockMvc.perform(post("/api/setores")
                            .contentType(MediaType.APPLICATION_JSON).content(JSON_SETOR))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor não edita setor")
        void supervisorNaoEditaSetor() throws Exception {
            verificarErro(mockMvc.perform(put("/api/setores/1")
                            .contentType(MediaType.APPLICATION_JSON).content(JSON_SETOR))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }

        @Test
        @DisplayName("Sem token, a lista de setores devolve 401")
        void anonimoNaoListaSetores() throws Exception {
            verificarErro(mockMvc.perform(get("/api/setores"))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }
    }

    @Nested
    @DisplayName("Capacitações: o denyAll final nega PUT, PATCH e DELETE até para o Gestor")
    class CapacitacoesDenyAll {

        @ParameterizedTest(name = "{0} /api/capacitacoes/certificacoes como Gestor devolve 403")
        @ValueSource(strings = {"PUT", "PATCH", "DELETE"})
        @WithMockUser(roles = GESTOR)
        void gestorNaoAlteraCertificacoes(String metodo) throws Exception {
            verificarErro(mockMvc.perform(request(HttpMethod.valueOf(metodo), "/api/capacitacoes/certificacoes"))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }

        @ParameterizedTest(name = "{0} como Gestor devolve 403")
        @ValueSource(strings = {
                "/api/capacitacoes/treinamentos/1",
                "/api/capacitacoes/exigencias/1",
                "/api/capacitacoes/alertas"
        })
        @WithMockUser(roles = GESTOR)
        void gestorNaoApagaCapacitacoes(String rota) throws Exception {
            verificarErro(mockMvc.perform(request(HttpMethod.DELETE, rota))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("PATCH /api/capacitacoes/exigencias/1 como Supervisor devolve 403")
        void supervisorNaoAlteraExigencia() throws Exception {
            verificarErro(mockMvc.perform(request(HttpMethod.PATCH, "/api/capacitacoes/exigencias/1"))
                    .andExpect(status().isForbidden()), ACESSO_PROIBIDO);
        }
    }

    @Nested
    @DisplayName("EPIs: a consulta é de qualquer usuário autenticado, isto é, Gestor e Supervisor")
    class EpisConsulta {

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor consulta um EPI por id")
        void supervisorConsultaEpiPorId() throws Exception {
            when(gerenciarEpiUseCase.buscarPorId(1)).thenReturn(capacete());

            mockMvc.perform(get("/api/epis/1"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.id").value(1))
                    .andExpect(jsonPath("$.numeroCa").value("CA-12345"))
                    .andExpect(jsonPath("$.quantidade").value(20));
        }

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("Gestor consulta um EPI por id")
        void gestorConsultaEpiPorId() throws Exception {
            when(gerenciarEpiUseCase.buscarPorId(1)).thenReturn(capacete());

            mockMvc.perform(get("/api/epis/1"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.nome").value("Capacete H-700"));
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor lista EPIs")
        void supervisorListaEpis() throws Exception {
            when(gerenciarEpiUseCase.listar()).thenReturn(List.of(capacete()));

            mockMvc.perform(get("/api/epis"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].id").value(1));
        }

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("GET /api/epis/{id} de EPI inexistente devolve 404")
        void epiInexistenteDevolve404() throws Exception {
            when(gerenciarEpiUseCase.buscarPorId(999)).thenThrow(new EpiNaoEncontradoException(999));

            verificarErro(mockMvc.perform(get("/api/epis/999"))
                    .andExpect(status().isNotFound()), NAO_ENCONTRADO);
        }

        @ParameterizedTest(name = "GET {0} sem token devolve 401")
        @ValueSource(strings = {"/api/epis", "/api/epis/1"})
        void anonimoNaoConsultaEpis(String rota) throws Exception {
            verificarErro(mockMvc.perform(get(rota))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }
    }

    @Nested
    @DisplayName("GET /api/tarefas/{id}/alocacoes: histórico de alocações da tarefa")
    class AlocacoesDaTarefa {

        @Test
        @WithMockUser(roles = SUPERVISOR)
        @DisplayName("Supervisor consulta as alocações de uma tarefa")
        void supervisorConsultaAlocacoes() throws Exception {
            when(alocarColaboradorTarefaUseCase.listarPorTarefa(10)).thenReturn(List.of(
                    new AlocacaoTarefaOutputDTO(5, 10, "Solda em altura", 3, "João da Silva",
                            LocalDateTime.of(2026, 11, 20, 8, 30), 2, "Maria Supervisora", "Turno da manhã")));

            mockMvc.perform(get("/api/tarefas/10/alocacoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].tarefaId").value(10))
                    .andExpect(jsonPath("$[0].colaboradorNome").value("João da Silva"))
                    .andExpect(jsonPath("$[0].responsavelNome").value("Maria Supervisora"));
        }

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("Tarefa sem alocações devolve lista vazia")
        void tarefaSemAlocacoesDevolveListaVazia() throws Exception {
            when(alocarColaboradorTarefaUseCase.listarPorTarefa(11)).thenReturn(List.of());

            mockMvc.perform(get("/api/tarefas/11/alocacoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(0));
        }

        @Test
        @WithMockUser(roles = GESTOR)
        @DisplayName("Tarefa inexistente devolve 404")
        void tarefaInexistenteDevolve404() throws Exception {
            when(alocarColaboradorTarefaUseCase.listarPorTarefa(99)).thenThrow(new TarefaNaoEncontradaException(99));

            verificarErro(mockMvc.perform(get("/api/tarefas/99/alocacoes"))
                    .andExpect(status().isNotFound()), NAO_ENCONTRADO);
        }

        @Test
        @DisplayName("Sem token devolve 401")
        void anonimoNaoConsultaAlocacoes() throws Exception {
            verificarErro(mockMvc.perform(get("/api/tarefas/10/alocacoes"))
                    .andExpect(status().isUnauthorized()), NAO_AUTORIZADO);
        }
    }
}
