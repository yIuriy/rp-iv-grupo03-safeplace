package br.edu.safeplace.backend.adapters.in.agendamento;

import static org.assertj.core.api.Assertions.assertThat;

import java.sql.Date;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIf;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import br.edu.safeplace.backend.suporte.PostgresDeTeste;

/**
 * A rotina agendada dos alertas de prazo contra o PostgreSQL (UC07, regra 2; US07, critério 5; issues #196 e
 * #346). O agendamento fica desligado na suíte ({@code safeplace.agendamento.ativo=false} no Surefire), então
 * o teste chama {@link AlertaPrazoAcaoAgendador#verificarPrazos()} diretamente, como o cron faria, com a data
 * real de hoje.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.NONE)
@EnabledIf("bancoDisponivel")
@DisplayName("Rotina de alertas de prazo das ações no PostgreSQL (UC07 / Issue #346)")
class AlertaPrazoAcaoAgendadorIntegracaoTest {

    private static final String CPF_COLABORADOR = "34600000021";
    private static final String NOME_COLABORADOR = "Operador Alertas 346";
    private static final String CODIGO_AREA = "AR-ALERTA346";
    private static final String NOME_SETOR = "Caldeiraria 346";
    private static final DateTimeFormatter DATA = DateTimeFormatter.ofPattern("dd/MM/yyyy");

    static boolean bancoDisponivel() {
        return PostgresDeTeste.disponivel();
    }

    @DynamicPropertySource
    static void configurarDatasource(DynamicPropertyRegistry registry) {
        PostgresDeTeste.registrar(registry);
    }

    @Autowired
    private AlertaPrazoAcaoAgendador agendador;

    @Autowired
    private JdbcTemplate jdbc;

    private final LocalDate hoje = LocalDate.now();

    private Integer colaboradorId;
    private Integer setorId;
    private Integer ocorrenciaId;

    @BeforeEach
    void prepararDados() {
        limparDados();

        colaboradorId = jdbc.queryForObject("""
                INSERT INTO usuarios (cpf, nome, data_nascimento, email, senha, perfil, ativo)
                VALUES (?, ?, ?, NULL, NULL, 'COLABORADOR', TRUE)
                RETURNING id
                """, Integer.class, CPF_COLABORADOR, NOME_COLABORADOR, Date.valueOf(LocalDate.of(1989, 7, 12)));
        setorId = jdbc.queryForObject("""
                INSERT INTO setores (nome, descricao, localizacao, status)
                VALUES (?, 'Setor dos testes de alerta', 'Bloco C', 'ALTO')
                RETURNING id
                """, Integer.class, NOME_SETOR);
        Integer areaId = jdbc.queryForObject("""
                INSERT INTO areas_risco (codigo, nome, nivel_perigo, setor_id)
                VALUES (?, 'Caldeiras', 'ALTO', ?)
                RETURNING id
                """, Integer.class, CODIGO_AREA, setorId);
        ocorrenciaId = jdbc.queryForObject("""
                INSERT INTO ocorrencias (data_ocorrencia, descricao, status_ocorrencia, area_risco_id, colaborador_id)
                VALUES (?, 'Vazamento de vapor', 'ABERTA', ?, ?)
                RETURNING id_ocorrencia
                """, Integer.class, Timestamp.valueOf(LocalDateTime.now().minusDays(3)), areaId, colaboradorId);
        // Ocorrencia é abstrata (herança JOINED): sem a linha em incidentes o Hibernate não a carrega.
        jdbc.update("INSERT INTO incidentes (id_ocorrencia, situacao_risco, potencial_dano) VALUES (?, 'Vapor', 'Queimadura')",
                ocorrenciaId);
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

    @Test
    @DisplayName("Emite o alerta das ações abertas que atingiram a antecedência, inclusive as já vencidas, e só delas")
    void emiteAlertasDasAcoesDevidas() {
        LocalDate prazoProximo = hoje.plusDays(2);
        LocalDate prazoVencido = hoje.minusDays(1);
        Integer proxima = inserirAcao(prazoProximo, "ABERTA", colaboradorId, null, true, 3);
        Integer vencida = inserirAcao(prazoVencido, "ABERTA", null, setorId, true, 2);
        inserirAcao(hoje.plusDays(5), "ABERTA", colaboradorId, null, true, 1);  // ainda fora da antecedência
        inserirAcao(hoje, "ABERTA", colaboradorId, null, false, null);          // alerta desligado
        inserirAcao(hoje, "CONCLUIDA", null, setorId, true, 0);                 // execução já confirmada

        agendador.verificarPrazos();

        List<Map<String, Object>> avisos = avisosGravados();
        assertThat(avisos).hasSize(2);

        Map<String, Object> avisoProxima = avisos.get(0);
        assertThat(avisoProxima)
                .containsEntry("acao_id", proxima)
                .containsEntry("ocorrencia_id", ocorrenciaId)
                .containsEntry("motivo", "PRAZO")
                .containsEntry("responsavel_tipo", "COLABORADOR")
                .containsEntry("responsavel_id", colaboradorId)
                .containsEntry("responsavel_nome", NOME_COLABORADOR)
                .containsEntry("prazo", Date.valueOf(prazoProximo))
                .containsEntry("data_aviso", Date.valueOf(hoje))
                .containsEntry("mensagem", "Ação #" + proxima + " da ocorrência #" + ocorrenciaId + " com prazo em "
                        + DATA.format(prazoProximo) + ". Responsável: " + NOME_COLABORADOR + " (colaborador).");
        assertThat(avisoProxima.get("criada_em")).isNotNull();

        Map<String, Object> avisoVencida = avisos.get(1);
        assertThat(avisoVencida)
                .containsEntry("acao_id", vencida)
                .containsEntry("motivo", "PRAZO")
                .containsEntry("responsavel_tipo", "SETOR")
                .containsEntry("responsavel_id", setorId)
                .containsEntry("responsavel_nome", NOME_SETOR)
                .containsEntry("prazo", Date.valueOf(prazoVencido))
                .containsEntry("mensagem", "Ação #" + vencida + " da ocorrência #" + ocorrenciaId
                        + " em atraso: o prazo venceu em " + DATA.format(prazoVencido)
                        + " e a execução não foi confirmada. Responsável: setor " + NOME_SETOR + ".");
    }

    @Test
    @DisplayName("Rodar a rotina de novo não duplica o alerta do mesmo prazo; a prorrogação o rearma")
    void naoDuplicaERearmaAposProrrogacao() {
        Integer acao = inserirAcao(hoje.plusDays(1), "ABERTA", colaboradorId, null, true, 2);

        agendador.verificarPrazos();
        agendador.verificarPrazos();
        assertThat(avisosGravados()).hasSize(1);

        // Prorrogação para um prazo ainda dentro da antecedência: novo prazo, novo alerta.
        LocalDate novoPrazo = hoje.plusDays(2);
        jdbc.update("UPDATE planos_de_acao SET prazo = ? WHERE id = ?", Date.valueOf(novoPrazo), acao);
        agendador.verificarPrazos();

        List<Map<String, Object>> avisos = avisosGravados();
        assertThat(avisos).hasSize(2);
        assertThat(avisos).extracting(aviso -> aviso.get("prazo"))
                .containsExactly(Date.valueOf(hoje.plusDays(1)), Date.valueOf(novoPrazo));
    }

    @Test
    @DisplayName("Sem nenhuma ação devida, a rotina não grava nada")
    void semAcoesDevidasNaoGrava() {
        inserirAcao(hoje.plusDays(30), "ABERTA", colaboradorId, null, true, 5);

        agendador.verificarPrazos();

        assertThat(avisosGravados()).isEmpty();
    }

    private Integer inserirAcao(LocalDate prazo, String status, Integer colaborador, Integer setor, boolean alertaAtivo,
            Integer antecedencia) {
        return jdbc.queryForObject("""
                INSERT INTO planos_de_acao (ocorrencia_id, medidas_corretivas, prazo, status, colaborador_id, setor_id,
                                            alerta_ativo, antecedencia_alerta_dias)
                VALUES (?, 'Substituir a válvula de alívio', ?, ?, ?, ?, ?, ?)
                RETURNING id
                """, Integer.class, ocorrenciaId, Date.valueOf(prazo), status, colaborador, setor, alertaAtivo,
                antecedencia);
    }

    private List<Map<String, Object>> avisosGravados() {
        return jdbc.queryForList("SELECT * FROM notificacoes_acao ORDER BY acao_id, prazo");
    }
}
