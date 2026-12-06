/*
 * Issue #347: teste de API de ponta a ponta, com PostgreSQL, das movimentações de estoque de EPI
 * (UC01). Passa pelo controlador, pelo serviço e pelo banco: entrada e saída mudam o saldo gravado,
 * o histórico volta do mais recente para o mais antigo, saldo insuficiente não altera nada e o
 * Supervisor só consulta.
 */
package br.edu.safeplace.backend.adapters.in.web;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.LocalDate;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIf;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import com.jayway.jsonpath.JsonPath;

import br.edu.safeplace.backend.application.dto.input.CadastrarEpiInputDTO;
import br.edu.safeplace.backend.application.port.in.GerenciarEpiUseCase;
import br.edu.safeplace.backend.application.port.out.UsuarioRepository;
import br.edu.safeplace.backend.domain.epi.ClassificacaoEPI;
import br.edu.safeplace.backend.domain.usuario.GestorDeSeguranca;
import br.edu.safeplace.backend.suporte.PostgresDeTeste;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@AutoConfigureMockMvc
@EnabledIf("bancoDisponivel")
@DisplayName("API integrada de movimentações de estoque de EPI no PostgreSQL (UC01 / Issue #347)")
class EpiEstoqueApiIntegracaoTest {

    private static final String CPF_GESTOR = "38475610293";
    private static final String EMAIL_GESTOR = "gestor.estoque347@safeplace.test";
    private static final String NOME_EPI = "Protetor Auricular API347";

    private static final String JSON_EPI = """
            {
                "nome": "%s",
                "numeroCa": "34701",
                "quantidade": 20,
                "estoqueMinimo": 5,
                "dataValidadeCa": "%s",
                "vidaUtilDias": 365,
                "classificacao": "PROTECAO_AUDITIVA"
            }
            """;

    static boolean bancoDisponivel() {
        return PostgresDeTeste.disponivel();
    }

    @DynamicPropertySource
    static void configurarDatasource(DynamicPropertyRegistry registry) {
        PostgresDeTeste.registrar(registry);
    }

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UsuarioRepository usuarioRepository;

    @Autowired
    private GerenciarEpiUseCase gerenciarEpiUseCase;

    @Autowired
    private JdbcTemplate jdbc;

    private Integer gestorId;

    @BeforeEach
    void prepararGestor() {
        limparDados();
        gestorId = usuarioRepository.salvar(GestorDeSeguranca.novo("Gestor Estoque API", CPF_GESTOR,
                LocalDate.of(1980, 3, 15), EMAIL_GESTOR, "hash")).getId();
    }

    @AfterEach
    void limparAoFinal() {
        limparDados();
    }

    private void limparDados() {
        jdbc.update("DELETE FROM movimentacoes_estoque WHERE epi_id IN (SELECT id FROM epis WHERE nome LIKE '%API347%')");
        jdbc.update("DELETE FROM epis WHERE nome LIKE '%API347%'");
        // Decisão #124: o CA é reaproveitado entre cadastros; modelos órfãos não podem vazar para o próximo teste.
        jdbc.update("DELETE FROM lotes_epi l WHERE NOT EXISTS (SELECT 1 FROM epis e WHERE e.lote_id = l.id) "
                + "AND NOT EXISTS (SELECT 1 FROM movimentacoes_estoque m WHERE m.lote_id = l.id)");
        jdbc.update("DELETE FROM modelos_epi o WHERE NOT EXISTS (SELECT 1 FROM lotes_epi l WHERE l.modelo_id = o.id)");
        jdbc.update("DELETE FROM usuarios WHERE cpf = ?", CPF_GESTOR);
    }

    private Integer cadastrarEpiPelaApi() throws Exception {
        String corpo = JSON_EPI.formatted(NOME_EPI, LocalDate.now().plusYears(2));
        String resposta = mockMvc.perform(post("/api/epis").contentType(MediaType.APPLICATION_JSON).content(corpo))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.quantidade").value(20))
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(resposta, "$.id");
    }

    private ResultActions movimentar(Integer epiId, String tipo, int quantidade, String motivo) throws Exception {
        String corpo = """
                {"tipo": "%s", "quantidade": %d, "motivo": "%s"}
                """.formatted(tipo, quantidade, motivo);
        return mockMvc.perform(post("/api/epis/{id}/movimentacoes", epiId)
                .contentType(MediaType.APPLICATION_JSON)
                .content(corpo));
    }

    private int saldoNoBanco(Integer epiId) {
        Integer saldo = jdbc.queryForObject("SELECT quantidade FROM epis WHERE id = ?", Integer.class, epiId);
        return saldo == null ? -1 : saldo;
    }

    @Test
    @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
    @DisplayName("Entrada e saída mudam o saldo gravado e o histórico volta do mais recente ao mais antigo")
    void entradaESaidaAtualizamSaldoEHistorico() throws Exception {
        Integer epiId = cadastrarEpiPelaApi();

        movimentar(epiId, "ENTRADA", 10, "Reposição do fornecedor")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.epiId").value(epiId))
                .andExpect(jsonPath("$.tipo").value("ENTRADA"))
                .andExpect(jsonPath("$.responsavelId").value(gestorId))
                .andExpect(jsonPath("$.saldoAtual").value(30));

        movimentar(epiId, "SAIDA", 5, "Distribuição para a linha de montagem")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.tipo").value("SAIDA"))
                .andExpect(jsonPath("$.saldoAtual").value(25));

        assertThat(saldoNoBanco(epiId)).isEqualTo(25);

        mockMvc.perform(get("/api/epis/{id}", epiId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.quantidade").value(25));

        mockMvc.perform(get("/api/epis/{id}/movimentacoes", epiId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].tipo").value("SAIDA"))
                .andExpect(jsonPath("$[0].motivo").value("Distribuição para a linha de montagem"))
                .andExpect(jsonPath("$[0].saldoAtual").value(25))
                .andExpect(jsonPath("$[1].tipo").value("ENTRADA"))
                .andExpect(jsonPath("$[1].saldoAtual").value(30));

        Integer movimentacoesDoGestor = jdbc.queryForObject(
                "SELECT COUNT(*) FROM movimentacoes_estoque WHERE epi_id = ? AND responsavel_id = ?",
                Integer.class, epiId, gestorId);
        assertThat(movimentacoesDoGestor).isEqualTo(2);
    }

    @Test
    @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
    @DisplayName("Saída maior que o saldo é recusada e não grava movimentação nem muda o saldo")
    void saidaMaiorQueSaldoNaoAlteraNada() throws Exception {
        Integer epiId = cadastrarEpiPelaApi();
        Integer movimentacoesAntes = jdbc.queryForObject(
                "SELECT COUNT(*) FROM movimentacoes_estoque WHERE epi_id = ?", Integer.class, epiId);

        movimentar(epiId, "SAIDA", 21, "Pedido acima do estoque")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.message").isString());

        assertThat(saldoNoBanco(epiId)).isEqualTo(20);
        Integer movimentacoesDepois = jdbc.queryForObject(
                "SELECT COUNT(*) FROM movimentacoes_estoque WHERE epi_id = ?", Integer.class, epiId);
        assertThat(movimentacoesDepois).isEqualTo(movimentacoesAntes);
    }

    @Test
    @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
    @DisplayName("Quantidade zero é recusada pela validação da requisição")
    void quantidadeZeroERecusada() throws Exception {
        Integer epiId = cadastrarEpiPelaApi();

        movimentar(epiId, "ENTRADA", 0, "Sem quantidade")
                .andExpect(status().isBadRequest());

        assertThat(saldoNoBanco(epiId)).isEqualTo(20);
    }

    @Test
    @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
    @DisplayName("Movimentação de EPI inexistente devolve 404")
    void epiInexistenteDevolve404() throws Exception {
        movimentar(999_999, "ENTRADA", 1, "EPI que não existe")
                .andExpect(status().isNotFound());
    }

    @Test
    @WithMockUser(username = "supervisor.estoque347@safeplace.test", roles = "SUPERVISOR")
    @DisplayName("Supervisor consulta o histórico, mas não movimenta o estoque")
    void supervisorSoConsulta() throws Exception {
        Integer epiId = gerenciarEpiUseCase.cadastrar(new CadastrarEpiInputDTO(NOME_EPI, "34701", 20, 5,
                LocalDate.now().plusYears(2), 365, "Protetor", ClassificacaoEPI.PROTECAO_AUDITIVA)).id();

        movimentar(epiId, "SAIDA", 1, "Tentativa do supervisor")
                .andExpect(status().isForbidden());

        mockMvc.perform(get("/api/epis/{id}/movimentacoes", epiId))
                .andExpect(status().isOk());
        assertThat(saldoNoBanco(epiId)).isEqualTo(20);
    }
}
