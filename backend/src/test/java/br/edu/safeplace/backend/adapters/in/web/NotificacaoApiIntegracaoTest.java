/*
 * Teste de integração de API das notificações ao Gestor de Segurança (verificação #346): o caminho de sucesso de
 * GET /api/notificacoes (novos relatos, UC09 passo 12, #195) e de GET /api/notificacoes/acoes (avisos de prazo e de
 * reatribuição das ações do plano, UC07, #196), com PostgreSQL ativo. Cobre a lista vazia, o conteúdo gravado pelos
 * adaptadores reais e a ordenação do mais recente para o mais antigo, com o id desempatando o mesmo instante.
 * Os 401 e 403 dessas rotas ficam em SegurancaOcorrenciaPlanoRbacTest.
 */
package br.edu.safeplace.backend.adapters.in.web;

import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.sql.Date;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIf;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionTemplate;

import br.edu.safeplace.backend.application.port.in.EmitirAlertasPrazoUseCase;
import br.edu.safeplace.backend.application.port.out.NotificadorAcao;
import br.edu.safeplace.backend.application.port.out.NotificadorOcorrencia;
import br.edu.safeplace.backend.application.port.out.OcorrenciaRepository;
import br.edu.safeplace.backend.application.port.out.PlanoDeAcaoRepository;
import br.edu.safeplace.backend.application.port.out.SetorRepository;
import br.edu.safeplace.backend.domain.area_risco.Setor;
import br.edu.safeplace.backend.domain.ocorrencia.AvisoAcao;
import br.edu.safeplace.backend.domain.ocorrencia.MotivoAvisoAcao;
import br.edu.safeplace.backend.domain.ocorrencia.Ocorrencia;
import br.edu.safeplace.backend.domain.ocorrencia.PlanoDeAcao;
import br.edu.safeplace.backend.suporte.PostgresDeTeste;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@AutoConfigureMockMvc
@EnabledIf("bancoDisponivel")
@DisplayName("API Integrada de Notificações ao Gestor no PostgreSQL (UC07, UC09 / Issue #346)")
class NotificacaoApiIntegracaoTest {

    private static final String CPF_COLABORADOR = "34600000011";
    private static final String NOME_COLABORADOR = "Operador Notificações 346";
    private static final String CODIGO_AREA = "AR-NOTIF346";
    private static final String NOME_SETOR = "Manutenção 346";
    private static final String PROTOCOLO = "CAT-2026-11-0346";
    private static final DateTimeFormatter DATA = DateTimeFormatter.ofPattern("dd/MM/yyyy");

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
    private JdbcTemplate jdbc;

    @Autowired
    private TransactionTemplate transacao;

    @Autowired
    private NotificadorOcorrencia notificadorOcorrencia;

    @Autowired
    private NotificadorAcao notificadorAcao;

    @Autowired
    private EmitirAlertasPrazoUseCase emitirAlertasPrazo;

    @Autowired
    private OcorrenciaRepository ocorrenciaRepository;

    @Autowired
    private PlanoDeAcaoRepository planoRepository;

    @Autowired
    private SetorRepository setorRepository;

    private final LocalDate hoje = LocalDate.now();

    private Integer colaboradorId;
    private Integer setorId;
    private Integer acidenteId;
    private Integer incidenteId;

    @BeforeEach
    void prepararDados() {
        limparDados();

        colaboradorId = jdbc.queryForObject("""
                INSERT INTO usuarios (cpf, nome, data_nascimento, email, senha, perfil, ativo)
                VALUES (?, ?, ?, NULL, NULL, 'COLABORADOR', TRUE)
                RETURNING id
                """, Integer.class, CPF_COLABORADOR, NOME_COLABORADOR, Date.valueOf(LocalDate.of(1991, 3, 4)));
        setorId = jdbc.queryForObject("""
                INSERT INTO setores (nome, descricao, localizacao, status)
                VALUES (?, 'Setor dos testes de notificação', 'Bloco N', 'MEDIO')
                RETURNING id
                """, Integer.class, NOME_SETOR);
        Integer areaId = jdbc.queryForObject("""
                INSERT INTO areas_risco (codigo, nome, nivel_perigo, setor_id)
                VALUES (?, 'Prensas', 'ALTO', ?)
                RETURNING id
                """, Integer.class, CODIGO_AREA, setorId);

        acidenteId = inserirOcorrencia(areaId);
        jdbc.update("""
                INSERT INTO acidentes (id_ocorrencia, tipo, dano, numero_protocolo, gravidade)
                VALUES (?, 'Esmagamento', 'Lesão na mão', ?, 'ALTO')
                """, acidenteId, PROTOCOLO);
        incidenteId = inserirOcorrencia(areaId);
        jdbc.update("""
                INSERT INTO incidentes (id_ocorrencia, situacao_risco, potencial_dano)
                VALUES (?, 'Piso molhado', 'Queda')
                """, incidenteId);
    }

    @AfterEach
    void removerDados() {
        limparDados();
    }

    private void limparDados() {
        jdbc.execute("UPDATE ocorrencias SET plano_de_acao_id = NULL");
        jdbc.execute("UPDATE planos_de_acao SET ocorrencia_id = NULL");
        jdbc.execute("DELETE FROM acidentes");
        jdbc.execute("DELETE FROM incidentes");
        jdbc.execute("DELETE FROM prorrogacoes_prazo");
        jdbc.execute("DELETE FROM notificacoes_acao");
        jdbc.execute("DELETE FROM planos_de_acao");
        jdbc.execute("DELETE FROM notificacoes_ocorrencia");
        jdbc.execute("DELETE FROM ocorrencias");
        jdbc.update("DELETE FROM areas_risco WHERE codigo = ?", CODIGO_AREA);
        jdbc.update("DELETE FROM setores WHERE nome = ?", NOME_SETOR);
        jdbc.update("DELETE FROM usuarios WHERE cpf = ?", CPF_COLABORADOR);
    }

    @Nested
    @DisplayName("GET /api/notificacoes: novos relatos (UC09, passo 12)")
    class NovosRelatos {

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Sem notificações gravadas, devolve uma lista vazia")
        void listaVazia() throws Exception {
            mockMvc.perform(get("/api/notificacoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$").isArray())
                    .andExpect(jsonPath("$").isEmpty());
        }

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Devolve a notificação gravada pelo adaptador, com protocolo CAT e área")
        void conteudoDaNotificacao() throws Exception {
            notificarRelato(acidenteId);
            notificarRelato(incidenteId);

            mockMvc.perform(get("/api/notificacoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(2))
                    // O incidente foi notificado por último: vem primeiro.
                    .andExpect(jsonPath("$[0].id").isNumber())
                    .andExpect(jsonPath("$[0].ocorrenciaId").value(incidenteId))
                    .andExpect(jsonPath("$[0].tipoOcorrencia").value("INCIDENTE"))
                    .andExpect(jsonPath("$[0].numeroProtocoloCAT").isEmpty())
                    .andExpect(jsonPath("$[0].areaNome").value("Prensas"))
                    .andExpect(jsonPath("$[0].mensagem").value("Novo incidente registrado na área Prensas. Aguarda triagem."))
                    .andExpect(jsonPath("$[1].ocorrenciaId").value(acidenteId))
                    .andExpect(jsonPath("$[1].tipoOcorrencia").value("ACIDENTE"))
                    .andExpect(jsonPath("$[1].numeroProtocoloCAT").value(PROTOCOLO))
                    .andExpect(jsonPath("$[1].areaNome").value("Prensas"))
                    .andExpect(jsonPath("$[1].mensagem").value(
                            "Novo acidente registrado (protocolo " + PROTOCOLO + ") na área Prensas. Aguarda triagem."))
                    .andExpect(jsonPath("$[1].criadaEm").isNotEmpty());
        }

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Ordena da mais recente para a mais antiga; no mesmo instante, o maior id vem primeiro")
        void ordenacao() throws Exception {
            Integer antiga = inserirNotificacaoOcorrencia(incidenteId, LocalDateTime.of(2025, 3, 1, 10, 0, 15));
            Integer empate1 = inserirNotificacaoOcorrencia(incidenteId, LocalDateTime.of(2025, 3, 2, 8, 0, 15));
            Integer empate2 = inserirNotificacaoOcorrencia(acidenteId, LocalDateTime.of(2025, 3, 2, 8, 0, 15));
            Integer intermediaria = inserirNotificacaoOcorrencia(acidenteId, LocalDateTime.of(2025, 3, 1, 18, 30, 15));

            mockMvc.perform(get("/api/notificacoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[*].id").value(new ArrayList<>(List.of(empate2, empate1, intermediaria, antiga))))
                    .andExpect(jsonPath("$[0].criadaEm").value(startsWith("2025-03-02T08:00:15")))
                    .andExpect(jsonPath("$[3].criadaEm").value(startsWith("2025-03-01T10:00:15")));
        }
    }

    @Nested
    @DisplayName("GET /api/notificacoes/acoes: avisos de prazo e de reatribuição (UC07)")
    class AvisosDasAcoes {

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Sem avisos gravados, devolve uma lista vazia")
        void listaVazia() throws Exception {
            mockMvc.perform(get("/api/notificacoes/acoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$").isArray())
                    .andExpect(jsonPath("$").isEmpty());
        }

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Devolve o alerta de prazo e o aviso de reatribuição gravados, com o responsável identificado")
        void conteudoDosAvisos() throws Exception {
            LocalDate prazo = hoje.plusDays(2);
            Integer acaoId = inserirAcao(prazo, colaboradorId, null, true, 3);

            // Alerta de prazo emitido pela verificação periódica (mesmo caminho da rotina agendada).
            emitirAlertasPrazo.emitir(hoje);
            // Reatribuição da mesma ação a um setor, entregue pelo adaptador real.
            PlanoDeAcao acao = planoRepository.buscarPorId(acaoId).orElseThrow();
            Setor setor = setorRepository.buscarPorId(setorId).orElseThrow();
            notificadorAcao.notificar(new AvisoAcao(acao, acao.getOcorrencia(), MotivoAvisoAcao.REATRIBUICAO,
                    null, setor, prazo, hoje));

            mockMvc.perform(get("/api/notificacoes/acoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(2))
                    .andExpect(jsonPath("$[0].id").isNumber())
                    .andExpect(jsonPath("$[0].idAcao").value(acaoId))
                    .andExpect(jsonPath("$[0].idOcorrencia").value(acidenteId))
                    .andExpect(jsonPath("$[0].motivo").value("REATRIBUICAO"))
                    .andExpect(jsonPath("$[0].responsavelTipo").value("SETOR"))
                    .andExpect(jsonPath("$[0].responsavelId").value(setorId))
                    .andExpect(jsonPath("$[0].responsavelNome").value(NOME_SETOR))
                    .andExpect(jsonPath("$[0].prazo").value(prazo.toString()))
                    .andExpect(jsonPath("$[0].dataAviso").value(hoje.toString()))
                    .andExpect(jsonPath("$[0].mensagem").value("Ação #" + acaoId + " da ocorrência #" + acidenteId
                            + " reatribuída a setor " + NOME_SETOR + ". Prazo: " + DATA.format(prazo)
                            + ". Comunique o novo responsável."))
                    .andExpect(jsonPath("$[1].idAcao").value(acaoId))
                    .andExpect(jsonPath("$[1].motivo").value("PRAZO"))
                    .andExpect(jsonPath("$[1].responsavelTipo").value("COLABORADOR"))
                    .andExpect(jsonPath("$[1].responsavelId").value(colaboradorId))
                    .andExpect(jsonPath("$[1].responsavelNome").value(NOME_COLABORADOR))
                    .andExpect(jsonPath("$[1].prazo").value(prazo.toString()))
                    .andExpect(jsonPath("$[1].dataAviso").value(hoje.toString()))
                    .andExpect(jsonPath("$[1].mensagem").value("Ação #" + acaoId + " da ocorrência #" + acidenteId
                            + " com prazo em " + DATA.format(prazo) + ". Responsável: " + NOME_COLABORADOR
                            + " (colaborador)."))
                    .andExpect(jsonPath("$[1].criadaEm").isNotEmpty());
        }

        @Test
        @WithMockUser(roles = "GESTOR_SEGURANCA")
        @DisplayName("Ordena do mais recente para o mais antigo; no mesmo instante, o maior id vem primeiro")
        void ordenacao() throws Exception {
            Integer acaoId = inserirAcao(hoje.plusDays(10), null, setorId, false, null);
            Integer antigo = inserirAvisoAcao(acaoId, LocalDateTime.of(2025, 3, 1, 10, 0, 15));
            Integer empate1 = inserirAvisoAcao(acaoId, LocalDateTime.of(2025, 3, 2, 8, 0, 15));
            Integer empate2 = inserirAvisoAcao(acaoId, LocalDateTime.of(2025, 3, 2, 8, 0, 15));
            Integer intermediario = inserirAvisoAcao(acaoId, LocalDateTime.of(2025, 3, 1, 18, 30, 15));

            mockMvc.perform(get("/api/notificacoes/acoes"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[*].id").value(new ArrayList<>(List.of(empate2, empate1, intermediario, antigo))))
                    .andExpect(jsonPath("$[0].criadaEm").value(startsWith("2025-03-02T08:00:15")))
                    .andExpect(jsonPath("$[3].criadaEm").value(startsWith("2025-03-01T10:00:15")));
        }
    }

    /**
     * Notifica o novo relato como o OcorrenciaService faz: dentro da transação em que a ocorrência é lida, porque a
     * fábrica da notificação lê a área de risco, carregada sob demanda.
     */
    private void notificarRelato(Integer ocorrenciaId) {
        transacao.executeWithoutResult(status -> {
            Ocorrencia ocorrencia = ocorrenciaRepository.buscarPorId(ocorrenciaId).orElseThrow();
            notificadorOcorrencia.notificar(ocorrencia);
        });
    }

    private Integer inserirOcorrencia(Integer areaId) {
        return jdbc.queryForObject("""
                INSERT INTO ocorrencias (data_ocorrencia, descricao, status_ocorrencia, area_risco_id, colaborador_id)
                VALUES (?, 'Ocorrência das notificações 346', 'ABERTA', ?, ?)
                RETURNING id_ocorrencia
                """, Integer.class, Timestamp.valueOf(LocalDateTime.now().minusDays(1)), areaId, colaboradorId);
    }

    private Integer inserirAcao(LocalDate prazo, Integer colaborador, Integer setor, boolean alertaAtivo,
            Integer antecedencia) {
        return jdbc.queryForObject("""
                INSERT INTO planos_de_acao (ocorrencia_id, medidas_corretivas, prazo, status, colaborador_id, setor_id,
                                            alerta_ativo, antecedencia_alerta_dias)
                VALUES (?, 'Trocar a proteção da prensa', ?, 'ABERTA', ?, ?, ?, ?)
                RETURNING id
                """, Integer.class, acidenteId, Date.valueOf(prazo), colaborador, setor, alertaAtivo, antecedencia);
    }

    private Integer inserirNotificacaoOcorrencia(Integer ocorrenciaId, LocalDateTime criadaEm) {
        return jdbc.queryForObject("""
                INSERT INTO notificacoes_ocorrencia (ocorrencia_id, tipo_ocorrencia, area_nome, mensagem, criada_em)
                VALUES (?, 'INCIDENTE', 'Prensas', 'Novo incidente registrado.', ?)
                RETURNING id
                """, Integer.class, ocorrenciaId, Timestamp.valueOf(criadaEm));
    }

    private Integer inserirAvisoAcao(Integer acaoId, LocalDateTime criadaEm) {
        return jdbc.queryForObject("""
                INSERT INTO notificacoes_acao (acao_id, ocorrencia_id, motivo, responsavel_tipo, responsavel_id,
                                               responsavel_nome, prazo, data_aviso, mensagem, criada_em)
                VALUES (?, ?, 'REATRIBUICAO', 'SETOR', ?, ?, ?, ?, 'Ação reatribuída.', ?)
                RETURNING id
                """, Integer.class, acaoId, acidenteId, setorId, NOME_SETOR, Date.valueOf(hoje.plusDays(10)),
                Date.valueOf(hoje), Timestamp.valueOf(criadaEm));
    }
}
