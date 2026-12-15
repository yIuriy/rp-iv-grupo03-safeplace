/*
 * Teste de integração de API dos relatórios estatísticos (RF18, issue #299; verificação #346): pré-visualização
 * em JSON de cada tipo de relatório e download em CSV e PDF, com PostgreSQL ativo e dados conhecidos no período.
 * Cobre também o corpo de erro {timestamp,status,error,message} para tipo, formato e período inválidos e a
 * trilha de auditoria da emissão do arquivo (RNF05).
 */
package br.edu.safeplace.backend.adapters.in.web;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.notNullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.nio.charset.StandardCharsets;
import java.sql.Date;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.text.PDFTextStripper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIf;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import br.edu.safeplace.backend.suporte.PostgresDeTeste;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@AutoConfigureMockMvc
@EnabledIf("bancoDisponivel")
@DisplayName("API Integrada de Relatórios Estatísticos no PostgreSQL (RF18 / Issue #346)")
class RelatorioApiIntegracaoTest {

    private static final String EMAIL_GESTOR = "gestor.relatorio346@safeplace.test";
    private static final String CPF_GESTOR = "34600000001";
    private static final String CPF_COLABORADOR_1 = "34600000002";
    private static final String CPF_COLABORADOR_2 = "34600000003";
    private static final String NOME_COLABORADOR_1 = "Carlos Operador 346";
    private static final String NOME_COLABORADOR_2 = "Beatriz Soldadora 346";
    private static final String PREFIXO_AREA = "AR-REL346-";
    private static final String NOME_SETOR = "Setor Relatórios 346";

    /** Primeiro trimestre de 2026: o período com os dados conhecidos. */
    private static final String INICIO = "2026-01-01";
    private static final String FIM = "2026-03-31";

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
    private Clock clock;

    @BeforeEach
    void prepararDados() {
        limparDados();

        Integer gestorId = inserirUsuario(CPF_GESTOR, "Gestor Relatórios 346", EMAIL_GESTOR, "$2a$10$hashDeTeste",
                "GESTOR_SEGURANCA");
        Integer colaborador1 = inserirUsuario(CPF_COLABORADOR_1, NOME_COLABORADOR_1, null, null, "COLABORADOR");
        Integer colaborador2 = inserirUsuario(CPF_COLABORADOR_2, NOME_COLABORADOR_2, null, null, "COLABORADOR");

        Integer setorId = jdbc.queryForObject("""
                INSERT INTO setores (nome, descricao, localizacao, status)
                VALUES (?, 'Setor dos testes de relatório', 'Bloco R', 'ALTO')
                RETURNING id
                """, Integer.class, NOME_SETOR);
        Integer prensas = inserirArea(PREFIXO_AREA + "1", "Prensas", "ALTO", setorId);
        Integer almoxarifado = inserirArea(PREFIXO_AREA + "2", "Almoxarifado", "MEDIO", setorId);

        // Ocorrências do período: dois acidentes nas prensas (um deles arquivado) e um incidente no almoxarifado.
        inserirAcidente(LocalDateTime.of(2026, 1, 10, 9, 0), prensas, colaborador1, "ALTO", "ABERTA");
        inserirAcidente(LocalDateTime.of(2026, 2, 5, 14, 0), prensas, colaborador1, "CRITICO", "ARQUIVADA");
        inserirIncidente(LocalDateTime.of(2026, 2, 20, 8, 0), almoxarifado, colaborador2);
        // Fora do período: um minuto antes do início e o primeiro instante depois do fim.
        inserirAcidente(LocalDateTime.of(2025, 12, 31, 23, 59), almoxarifado, colaborador2, "BAIXO", "ABERTA");
        inserirIncidente(LocalDateTime.of(2026, 4, 1, 0, 0), prensas, colaborador1);

        // Inspeções: uma no período, com um item não conforme, e outra fora dele.
        inserirInspecao(prensas, LocalDate.of(2026, 3, 10), gestorId, true, false);
        inserirInspecao(almoxarifado, LocalDate.of(2025, 6, 1), gestorId, false);

        // Treinamentos: um no período, com dois participantes, e outro fora dele.
        Integer nr35 = inserirTreinamento("NR-35 Trabalho em altura", "Ana Lima", LocalDate.of(2026, 2, 10), 8);
        jdbc.update("INSERT INTO treinamentos_colaboradores (treinamento_id, colaborador_id) VALUES (?, ?), (?, ?)",
                nr35, colaborador1, nr35, colaborador2);
        inserirTreinamento("NR-10 Eletricidade", "Rui Costa", LocalDate.of(2025, 11, 10), 40);

        // Certificações no último dia do período (31/03/2026): uma vencida, uma a vencer em 15 dias e uma em dia.
        inserirCertificacao("NR-35", LocalDate.of(2025, 3, 1), LocalDate.of(2026, 3, 1), colaborador1);
        inserirCertificacao("NR-10", LocalDate.of(2025, 4, 15), LocalDate.of(2026, 4, 15), colaborador2);
        inserirCertificacao("NR-12", LocalDate.of(2025, 6, 30), LocalDate.of(2027, 6, 30), colaborador1);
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
        jdbc.execute("DELETE FROM itens_verificados");
        jdbc.execute("DELETE FROM inspecoes");
        jdbc.update("DELETE FROM areas_risco WHERE codigo LIKE ?", PREFIXO_AREA + "%");
        jdbc.update("DELETE FROM setores WHERE nome = ?", NOME_SETOR);
        jdbc.execute("DELETE FROM treinamentos_colaboradores");
        jdbc.execute("DELETE FROM treinamentos");
        jdbc.execute("DELETE FROM certificacoes");
        jdbc.update("DELETE FROM usuarios WHERE cpf IN (?, ?, ?)", CPF_GESTOR, CPF_COLABORADOR_1, CPF_COLABORADOR_2);
    }

    @Nested
    @DisplayName("GET /api/relatorios/{tipo}: pré-visualização em JSON")
    class PreVisualizacao {

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Acidentes: totais, série mensal sem buracos, gravidade e áreas, só com as ocorrências do período")
        void relatorioDeAcidentes() throws Exception {
            gerar("acidentes", INICIO, FIM)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("ACIDENTES"))
                    .andExpect(jsonPath("$.titulo").value("Relatório de acidentes e incidentes"))
                    .andExpect(jsonPath("$.inicio").value(INICIO))
                    .andExpect(jsonPath("$.fim").value(FIM))
                    .andExpect(jsonPath("$.geradoEm").value(notNullValue()))
                    .andExpect(jsonPath("$.semRegistros").value(false))
                    .andExpect(jsonPath("$.secoes[*].titulo").value(lista("Resumo", "Ocorrências por mês",
                            "Acidentes por gravidade", "Ocorrências por área de risco")))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].rotulo").value(lista("Total de ocorrências",
                            "Acidentes", "Incidentes", "Acidentes graves (gravidade alta ou crítica)",
                            "Ocorrências arquivadas")))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].valor").value(lista("3", "2", "1", "2", "1")))
                    .andExpect(jsonPath("$.secoes[0].tabela").doesNotExist())
                    .andExpect(jsonPath("$.secoes[1].tabela.colunas").value(lista("Mês", "Acidentes", "Incidentes", "Total")))
                    .andExpect(jsonPath("$.secoes[1].tabela.linhas").value(lista(
                            List.of("01/2026", "1", "0", "1"),
                            List.of("02/2026", "1", "1", "2"),
                            List.of("03/2026", "0", "0", "0"))))
                    .andExpect(jsonPath("$.secoes[2].tabela.linhas").value(lista(
                            List.of("Baixo", "0"), List.of("Médio", "0"), List.of("Alto", "1"), List.of("Crítico", "1"))))
                    .andExpect(jsonPath("$.secoes[3].tabela.linhas").value(lista(
                            List.of(PREFIXO_AREA + "1 · Prensas", "2", "0", "2"),
                            List.of(PREFIXO_AREA + "2 · Almoxarifado", "0", "1", "1"))));
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Treinamentos: realizados no período e certificações vencidas ou a vencer no último dia")
        void relatorioDeTreinamentos() throws Exception {
            gerar("treinamentos", INICIO, FIM)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("TREINAMENTOS"))
                    .andExpect(jsonPath("$.titulo").value("Relatório de treinamentos e certificações"))
                    .andExpect(jsonPath("$.semRegistros").value(false))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].rotulo").value(lista("Treinamentos realizados",
                            "Participações de colaboradores", "Carga horária total (h)",
                            "Certificações vencidas em 31/03/2026", "Certificações próximas do vencimento em 31/03/2026")))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].valor").value(lista("1", "2", "8", "1", "1")))
                    .andExpect(jsonPath("$.secoes[1].titulo").value("Treinamentos realizados no período"))
                    .andExpect(jsonPath("$.secoes[1].tabela.linhas").value(lista(
                            List.of("10/02/2026", "NR-35 Trabalho em altura", "Ana Lima", "8", "2"))))
                    .andExpect(jsonPath("$.secoes[2].titulo").value("Certificações vencidas ou a vencer em 31/03/2026"))
                    .andExpect(jsonPath("$.secoes[2].tabela.colunas").value(
                            lista("Colaborador", "Certificação", "Vencimento", "Situação")))
                    // Vencidas primeiro; a certificação em dia não aparece.
                    .andExpect(jsonPath("$.secoes[2].tabela.linhas").value(lista(
                            List.of(NOME_COLABORADOR_1, "NR-35", "01/03/2026", "Vencida"),
                            List.of(NOME_COLABORADOR_2, "NR-10", "15/04/2026", "Próxima do vencimento"))));
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Áreas de risco: ranking por ocorrências do período, com nível de perigo e inspeções")
        void relatorioDeAreasDeRisco() throws Exception {
            Integer areasCadastradas = jdbc.queryForObject("SELECT count(*) FROM areas_risco", Integer.class);
            Integer areasAltoOuCritico = jdbc.queryForObject(
                    "SELECT count(*) FROM areas_risco WHERE nivel_perigo IN ('ALTO', 'CRITICO')", Integer.class);

            gerar("areas-risco", INICIO, FIM)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("AREAS_RISCO"))
                    .andExpect(jsonPath("$.titulo").value("Relatório de áreas de maior risco"))
                    .andExpect(jsonPath("$.semRegistros").value(false))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].valor").value(lista(
                            String.valueOf(areasCadastradas), "2", String.valueOf(areasAltoOuCritico), "1", "1")))
                    .andExpect(jsonPath("$.secoes[1].titulo").value("Ranking das áreas de maior risco"))
                    .andExpect(jsonPath("$.secoes[1].tabela.linhas[0]").value(
                            lista("1", PREFIXO_AREA + "1 · Prensas", "Alto", "2", "0", "1", "1")))
                    .andExpect(jsonPath("$.secoes[1].tabela.linhas[1]").value(
                            lista("2", PREFIXO_AREA + "2 · Almoxarifado", "Médio", "0", "1", "0", "0")));
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Período sem registros: semRegistros verdadeiro e tabelas vazias com o texto de 'sem dados'")
        void periodoSemRegistros() throws Exception {
            gerar("acidentes", "2020-01-01", "2020-01-31")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.semRegistros").value(true))
                    .andExpect(jsonPath("$.secoes[0].indicadores[*].valor").value(lista("0", "0", "0", "0", "0")))
                    .andExpect(jsonPath("$.secoes[1].tabela.linhas").value(lista(List.of("01/2020", "0", "0", "0"))))
                    .andExpect(jsonPath("$.secoes[2].tabela.linhas").isEmpty())
                    .andExpect(jsonPath("$.secoes[2].tabela.semDados").value("Nenhum acidente no período."))
                    .andExpect(jsonPath("$.secoes[3].tabela.linhas").isEmpty());
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Sem datas, usa o mês corrente; o tipo aceita o nome da constante, sem diferenciar maiúsculas")
        void semDatasUsaMesCorrente() throws Exception {
            YearMonth mes = YearMonth.now(clock);

            mockMvc.perform(get("/api/relatorios/AREAS_RISCO"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("AREAS_RISCO"))
                    .andExpect(jsonPath("$.inicio").value(mes.atDay(1).toString()))
                    .andExpect(jsonPath("$.fim").value(mes.atEndOfMonth().toString()));
        }

        @Test
        @WithMockUser(username = "supervisor.relatorio346@safeplace.test", roles = "SUPERVISOR")
        @DisplayName("O Supervisor também emite relatórios (somente leitura)")
        void supervisorEmiteRelatorio() throws Exception {
            gerar("treinamentos", INICIO, FIM)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.tipo").value("TREINAMENTOS"));
        }

        @Test
        @DisplayName("Sem autenticação, a consulta é recusada com 401")
        void anonimoRecebe401() throws Exception {
            gerar("acidentes", INICIO, FIM)
                    .andExpect(status().isUnauthorized());
        }
    }

    @Nested
    @DisplayName("GET /api/relatorios/{tipo}/arquivo: download em CSV e PDF")
    class Download {

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("CSV: tipo de conteúdo, anexo com nome do arquivo, conteúdo coerente com a pré-visualização e auditoria")
        void downloadCsv() throws Exception {
            int emissoesAntes = emissoesAuditadas();

            byte[] arquivo = exportar("acidentes", "csv")
                    .andExpect(status().isOk())
                    .andExpect(content().contentType("text/csv;charset=UTF-8"))
                    .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION,
                            "attachment; filename=\"relatorio-acidentes-2026-01-01-a-2026-03-31.csv\""))
                    .andExpect(header().string(HttpHeaders.ACCESS_CONTROL_EXPOSE_HEADERS,
                            containsString(HttpHeaders.CONTENT_DISPOSITION)))
                    .andReturn().getResponse().getContentAsByteArray();

            String csv = new String(arquivo, StandardCharsets.UTF_8);
            assertThat(csv)
                    .startsWith("﻿Relatório de acidentes e incidentes\r\n")
                    .contains("Período: 01/01/2026 a 31/03/2026 · Gerado em ")
                    .contains("\r\nResumo\r\n")
                    .contains("Total de ocorrências;3\r\n")
                    .contains("Ocorrências arquivadas;1\r\n")
                    .contains("Mês;Acidentes;Incidentes;Total\r\n")
                    .contains("02/2026;1;1;2\r\n")
                    .contains("Crítico;1\r\n")
                    .contains(PREFIXO_AREA + "1 · Prensas;2;0;2\r\n")
                    .doesNotContain("Nenhum registro encontrado no período.");

            assertThat(emissoesAuditadas()).isEqualTo(emissoesAntes + 1);
            String justificativa = jdbc.queryForObject("""
                    SELECT justificativa FROM logs_auditoria
                    WHERE entidade = 'Relatorio' AND tipo_operacao = 'EMISSAO' AND responsavel = ?
                    ORDER BY id DESC LIMIT 1
                    """, String.class, EMAIL_GESTOR);
            assertThat(justificativa)
                    .isEqualTo("Relatório de acidentes e incidentes em CSV, período 01/01/2026 a 31/03/2026.");
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("PDF: documento válido, com título, período e as seções do relatório")
        void downloadPdf() throws Exception {
            byte[] arquivo = exportar("areas-risco", "pdf")
                    .andExpect(status().isOk())
                    .andExpect(content().contentType("application/pdf"))
                    .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION,
                            "attachment; filename=\"relatorio-areas-risco-2026-01-01-a-2026-03-31.pdf\""))
                    .andReturn().getResponse().getContentAsByteArray();

            assertThat(new String(arquivo, 0, 5, StandardCharsets.US_ASCII)).isEqualTo("%PDF-");
            try (PDDocument documento = Loader.loadPDF(arquivo)) {
                String texto = new PDFTextStripper().getText(documento);
                assertThat(documento.getNumberOfPages()).isPositive();
                assertThat(texto).contains("Relatório de áreas de maior risco", "Período: 01/01/2026 a 31/03/2026",
                        "Resumo", "Ranking das áreas de maior risco", PREFIXO_AREA + "1", "Prensas",
                        "Página 1 de " + documento.getNumberOfPages());
            }
        }

        @ParameterizedTest(name = "{0} em {1}")
        @CsvSource({
                "acidentes,    CSV, text/csv;charset=UTF-8, Relatório de acidentes e incidentes,         Ocorrências por mês",
                "acidentes,    PDF, application/pdf,        Relatório de acidentes e incidentes,         Ocorrências por mês",
                "treinamentos, CSV, text/csv;charset=UTF-8, Relatório de treinamentos e certificações,   Treinamentos realizados no período",
                "treinamentos, PDF, application/pdf,        Relatório de treinamentos e certificações,   Treinamentos realizados no período",
                "areas-risco,  CSV, text/csv;charset=UTF-8, Relatório de áreas de maior risco,           Ranking das áreas de maior risco",
                "areas-risco,  PDF, application/pdf,        Relatório de áreas de maior risco,           Ranking das áreas de maior risco"
        })
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Cada tipo em cada formato: status, tipo de conteúdo, nome do arquivo, conteúdo coerente e auditoria")
        void cadaTipoEmCadaFormato(String tipo, String formato, String tipoConteudo, String titulo, String secao)
                throws Exception {
            int emissoesAntes = emissoesAuditadas();

            byte[] arquivo = exportar(tipo, formato)
                    .andExpect(status().isOk())
                    .andExpect(content().contentType(tipoConteudo))
                    .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"relatorio-"
                            + tipo + "-2026-01-01-a-2026-03-31." + formato.toLowerCase() + "\""))
                    .andReturn().getResponse().getContentAsByteArray();

            assertThat(arquivo).isNotEmpty();
            String texto = "CSV".equals(formato) ? new String(arquivo, StandardCharsets.UTF_8) : textoDoPdf(arquivo);
            assertThat(texto).contains(titulo, "Período: 01/01/2026 a 31/03/2026", "Resumo", secao)
                    .doesNotContain("Nenhum registro encontrado no período.");
            assertThat(emissoesAuditadas()).isEqualTo(emissoesAntes + 1);
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Sem formato, o arquivo é PDF")
        void semFormatoGeraPdf() throws Exception {
            mockMvc.perform(get("/api/relatorios/treinamentos/arquivo").param("inicio", INICIO).param("fim", FIM))
                    .andExpect(status().isOk())
                    .andExpect(content().contentType("application/pdf"))
                    .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION,
                            "attachment; filename=\"relatorio-treinamentos-2026-01-01-a-2026-03-31.pdf\""));
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Período sem registros: o arquivo traz o aviso no topo em vez de parecer quebrado")
        void periodoSemRegistrosTrazAviso() throws Exception {
            byte[] arquivo = mockMvc.perform(get("/api/relatorios/acidentes/arquivo")
                            .param("inicio", "2020-01-01").param("fim", "2020-01-31").param("formato", "CSV"))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsByteArray();

            assertThat(new String(arquivo, StandardCharsets.UTF_8))
                    .contains("Nenhum registro encontrado no período.")
                    .contains("Nenhum acidente no período.");
        }

        @Test
        @WithMockUser(username = "supervisor.relatorio346@safeplace.test", roles = "SUPERVISOR")
        @DisplayName("O Supervisor também baixa o arquivo, e a emissão fica no nome dele")
        void supervisorBaixaArquivo() throws Exception {
            exportar("treinamentos", "CSV").andExpect(status().isOk());

            Integer emissoes = jdbc.queryForObject("""
                    SELECT count(*) FROM logs_auditoria
                    WHERE entidade = 'Relatorio' AND tipo_operacao = 'EMISSAO' AND responsavel = ?
                    """, Integer.class, "supervisor.relatorio346@safeplace.test");
            assertThat(emissoes).isPositive();
        }
    }

    @Nested
    @DisplayName("Erros no padrão {timestamp, status, error, message}")
    class Erros {

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Tipo de relatório desconhecido: 400 na pré-visualização")
        void tipoInvalidoNaPreVisualizacao() throws Exception {
            erroPadrao(gerar("inexistente", INICIO, FIM), "Requisição Inválida",
                    "Tipo de relatório inválido: inexistente. Use acidentes, treinamentos ou areas-risco.");
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Tipo de relatório desconhecido: 400 no download, sem registrar emissão")
        void tipoInvalidoNoDownload() throws Exception {
            int emissoesAntes = emissoesAuditadas();

            erroPadrao(exportar("epis", "CSV"), "Requisição Inválida",
                    "Tipo de relatório inválido: epis. Use acidentes, treinamentos ou areas-risco.");
            assertThat(emissoesAuditadas()).isEqualTo(emissoesAntes);
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Formato desconhecido: 400, sem registrar emissão")
        void formatoInvalido() throws Exception {
            int emissoesAntes = emissoesAuditadas();

            erroPadrao(exportar("acidentes", "xlsx"), "Requisição Inválida",
                    "Formato de relatório inválido: xlsx. Use CSV ou PDF.");
            assertThat(emissoesAuditadas()).isEqualTo(emissoesAntes);
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Só uma das datas: 400")
        void apenasUmaData() throws Exception {
            erroPadrao(mockMvc.perform(get("/api/relatorios/acidentes").param("inicio", INICIO)),
                    "Requisição Inválida", "Informe as datas inicial e final do período do relatório.");
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Período invertido: 400")
        void periodoInvertido() throws Exception {
            erroPadrao(gerar("acidentes", FIM, INICIO), "Requisição Inválida",
                    "A data inicial do período não pode ser posterior à data final.");
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Período maior que um ano: 400, também no download")
        void periodoMaiorQueUmAno() throws Exception {
            erroPadrao(mockMvc.perform(get("/api/relatorios/acidentes/arquivo")
                            .param("inicio", "2025-01-01").param("fim", "2026-01-01").param("formato", "CSV")),
                    "Requisição Inválida", "O período do relatório pode ter no máximo um ano.");
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Data fora do formato AAAA-MM-DD: 400")
        void dataEmFormatoInvalido() throws Exception {
            // A conversão do parâmetro é recusada pelo próprio Spring (TypeMismatchException), antes do caso de uso.
            gerar("acidentes", "01/01/2026", FIM)
                    .andExpect(status().isBadRequest());
        }

        @Test
        @WithMockUser(username = EMAIL_GESTOR, roles = "GESTOR_SEGURANCA")
        @DisplayName("Outros métodos em /api/relatorios são negados com 403")
        void outrosMetodosNegados() throws Exception {
            mockMvc.perform(post("/api/relatorios/acidentes"))
                    .andExpect(status().isForbidden());
        }

        private void erroPadrao(ResultActions resposta, String erro, String mensagem) throws Exception {
            resposta.andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.timestamp").value(notNullValue()))
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.error").value(erro))
                    .andExpect(jsonPath("$.message").value(mensagem));
        }
    }

    /**
     * Lista esperada num {@code jsonPath(...).value(...)}. O Spring converte o JSON para a classe do valor
     * esperado; com a lista imutável de {@code List.of} a conversão falha e o valor lido vira nulo.
     */
    @SafeVarargs
    private static <T> List<T> lista(T... itens) {
        return new ArrayList<>(Arrays.asList(itens));
    }

    private ResultActions gerar(String tipo, String inicio, String fim) throws Exception {
        return mockMvc.perform(get("/api/relatorios/" + tipo).param("inicio", inicio).param("fim", fim));
    }

    private ResultActions exportar(String tipo, String formato) throws Exception {
        return mockMvc.perform(get("/api/relatorios/" + tipo + "/arquivo")
                .param("inicio", INICIO).param("fim", FIM).param("formato", formato));
    }

    private static String textoDoPdf(byte[] arquivo) throws Exception {
        assertThat(new String(arquivo, 0, 5, StandardCharsets.US_ASCII)).isEqualTo("%PDF-");
        try (PDDocument documento = Loader.loadPDF(arquivo)) {
            return new PDFTextStripper().getText(documento);
        }
    }

    private int emissoesAuditadas() {
        return jdbc.queryForObject(
                "SELECT count(*) FROM logs_auditoria WHERE entidade = 'Relatorio' AND tipo_operacao = 'EMISSAO'",
                Integer.class);
    }

    private Integer inserirUsuario(String cpf, String nome, String email, String senha, String perfil) {
        return jdbc.queryForObject("""
                INSERT INTO usuarios (cpf, nome, data_nascimento, email, senha, perfil, ativo)
                VALUES (?, ?, ?, ?, ?, ?, TRUE)
                RETURNING id
                """, Integer.class, cpf, nome, Date.valueOf(LocalDate.of(1990, 1, 1)), email, senha, perfil);
    }

    private Integer inserirArea(String codigo, String nome, String nivelPerigo, Integer setorId) {
        return jdbc.queryForObject("""
                INSERT INTO areas_risco (codigo, nome, nivel_perigo, setor_id)
                VALUES (?, ?, ?, ?)
                RETURNING id
                """, Integer.class, codigo, nome, nivelPerigo, setorId);
    }

    private Integer inserirOcorrencia(LocalDateTime data, Integer areaId, Integer colaboradorId, String status) {
        return jdbc.queryForObject("""
                INSERT INTO ocorrencias (data_ocorrencia, descricao, status_ocorrencia, area_risco_id, colaborador_id)
                VALUES (?, 'Ocorrência do relatório 346', ?, ?, ?)
                RETURNING id_ocorrencia
                """, Integer.class, Timestamp.valueOf(data), status, areaId, colaboradorId);
    }

    private void inserirAcidente(LocalDateTime data, Integer areaId, Integer colaboradorId, String gravidade,
            String status) {
        Integer id = inserirOcorrencia(data, areaId, colaboradorId, status);
        jdbc.update("INSERT INTO acidentes (id_ocorrencia, tipo, dano, gravidade) VALUES (?, 'Impacto', 'Contusão', ?)",
                id, gravidade);
    }

    private void inserirIncidente(LocalDateTime data, Integer areaId, Integer colaboradorId) {
        Integer id = inserirOcorrencia(data, areaId, colaboradorId, "ABERTA");
        jdbc.update("INSERT INTO incidentes (id_ocorrencia, situacao_risco, potencial_dano) VALUES (?, 'Piso solto', 'Queda')",
                id);
    }

    private void inserirInspecao(Integer areaId, LocalDate data, Integer gestorId, boolean... conformidades) {
        Integer inspecaoId = jdbc.queryForObject(
                "INSERT INTO inspecoes (area_risco_id, data_inspecao, gestor_id) VALUES (?, ?, ?) RETURNING id",
                Integer.class, areaId, Date.valueOf(data), gestorId);
        for (boolean conforme : conformidades) {
            jdbc.update("INSERT INTO itens_verificados (inspecao_id, descricao, conformidade) VALUES (?, 'Item', ?)",
                    inspecaoId, conforme);
        }
    }

    private Integer inserirTreinamento(String nome, String instrutor, LocalDate data, int cargaHoraria) {
        return jdbc.queryForObject("""
                INSERT INTO treinamentos (nome, instrutor, data_realizacao, carga_horaria)
                VALUES (?, ?, ?, ?)
                RETURNING id
                """, Integer.class, nome, instrutor, Date.valueOf(data), cargaHoraria);
    }

    private void inserirCertificacao(String nome, LocalDate emissao, LocalDate vencimento, Integer colaboradorId) {
        jdbc.update("INSERT INTO certificacoes (nome, data_emissao, data_vencimento, colaborador_id) VALUES (?, ?, ?, ?)",
                nome, Date.valueOf(emissao), Date.valueOf(vencimento), colaboradorId);
    }
}
