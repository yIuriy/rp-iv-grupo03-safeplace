package br.edu.safeplace.backend.adapters.out.notificacao;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import br.edu.safeplace.backend.adapters.out.persistencia.NotificacaoOcorrenciaJpaRepository;
import br.edu.safeplace.backend.domain.area_risco.AreaRisco;
import br.edu.safeplace.backend.domain.comum.NivelPerigo;
import br.edu.safeplace.backend.domain.ocorrencia.Acidente;
import br.edu.safeplace.backend.domain.ocorrencia.FabricaRelatoAcidente;
import br.edu.safeplace.backend.domain.ocorrencia.FabricaRelatoIncidente;
import br.edu.safeplace.backend.domain.ocorrencia.Incidente;
import br.edu.safeplace.backend.domain.ocorrencia.NotificacaoOcorrencia;
import br.edu.safeplace.backend.domain.ocorrencia.NumeroProtocoloCAT;
import br.edu.safeplace.backend.domain.ocorrencia.Ocorrencia;
import br.edu.safeplace.backend.domain.ocorrencia.TipoOcorrencia;
import br.edu.safeplace.backend.validacao.Validador;
import br.edu.safeplace.backend.validacao.ocorrencia.NotificacaoOcorrenciaValidador;

/**
 * Notificação interna de novos relatos ao Gestor de Segurança (UC09, passo 12; issues #195, #239, #261, #266 e
 * #346): valida a ocorrência, escolhe a fábrica pelo tipo e grava a notificação montada por ela.
 */
@ExtendWith(MockitoExtension.class)
@DisplayName("Testes de Unidade - NotificacaoOcorrenciaInternaAdapter (novos relatos, UC09)")
class NotificacaoOcorrenciaInternaAdapterTest {

    private static final LocalDateTime DATA_FATO = LocalDateTime.of(2026, 9, 20, 10, 0);

    @Mock
    private NotificacaoOcorrenciaJpaRepository repository;

    private NotificacaoOcorrenciaInternaAdapter adapter;

    private final AreaRisco prensas = new AreaRisco(3, "AR-01", "Prensas", null, NivelPerigo.ALTO, List.of());

    @BeforeEach
    void setUp() {
        adapter = new NotificacaoOcorrenciaInternaAdapter(repository, new NotificacaoOcorrenciaValidador(),
                new FabricaRelatoAcidente(), new FabricaRelatoIncidente());
    }

    private NotificacaoOcorrencia gravada() {
        ArgumentCaptor<NotificacaoOcorrencia> captor = ArgumentCaptor.forClass(NotificacaoOcorrencia.class);
        verify(repository).save(captor.capture());
        return captor.getValue();
    }

    @Test
    @DisplayName("Acidente: grava a notificação de acidente com o protocolo CAT e a área")
    void notificaAcidente() {
        Acidente acidente = Acidente.builder()
                .idOcorrencia(7)
                .descricao("Prensagem da mão")
                .dataOcorrencia(DATA_FATO)
                .area(prensas)
                .numeroProtocoloCAT(NumeroProtocoloCAT.de("CAT-2026-09-0001"))
                .gravidade(NivelPerigo.ALTO)
                .build();

        adapter.notificar(acidente);

        NotificacaoOcorrencia notificacao = gravada();
        assertThat(notificacao.ocorrenciaId()).isEqualTo(7);
        assertThat(notificacao.tipoOcorrencia()).isEqualTo(TipoOcorrencia.ACIDENTE);
        assertThat(notificacao.numeroProtocoloCAT().getValor()).isEqualTo("CAT-2026-09-0001");
        assertThat(notificacao.areaNome()).isEqualTo("Prensas");
        assertThat(notificacao.mensagem())
                .isEqualTo("Novo acidente registrado (protocolo CAT-2026-09-0001) na área Prensas. Aguarda triagem.");
        assertThat(notificacao.criadaEm()).isNotNull();
    }

    @Test
    @DisplayName("Incidente: grava a notificação de incidente, sem protocolo CAT")
    void notificaIncidente() {
        Incidente incidente = Incidente.builder()
                .idOcorrencia(8)
                .descricao("Piso molhado")
                .dataOcorrencia(DATA_FATO)
                .build();

        adapter.notificar(incidente);

        NotificacaoOcorrencia notificacao = gravada();
        assertThat(notificacao.ocorrenciaId()).isEqualTo(8);
        assertThat(notificacao.tipoOcorrencia()).isEqualTo(TipoOcorrencia.INCIDENTE);
        assertThat(notificacao.numeroProtocoloCAT()).isNull();
        assertThat(notificacao.areaNome()).isNull();
        assertThat(notificacao.mensagem()).isEqualTo("Novo incidente registrado. Aguarda triagem.");
    }

    @Test
    @DisplayName("Ocorrência nula: não grava nada")
    void ocorrenciaNulaIgnorada() {
        adapter.notificar(null);

        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("Ocorrência ainda não registrada (sem id): recusada antes de gravar")
    void ocorrenciaSemIdRecusada() {
        Incidente semId = Incidente.builder().descricao("Piso molhado").dataOcorrencia(DATA_FATO).build();

        assertThatThrownBy(() -> adapter.notificar(semId))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("A notificação exige uma ocorrência já registrada.");
        verify(repository, never()).save(any());
    }

    @Test
    @DisplayName("Usa o validador injetado antes de montar a notificação")
    void usaValidadorInjetado() {
        @SuppressWarnings("unchecked")
        Validador<Ocorrencia> validador = mock(Validador.class);
        NotificacaoOcorrenciaInternaAdapter comValidador = new NotificacaoOcorrenciaInternaAdapter(repository, validador,
                new FabricaRelatoAcidente(), new FabricaRelatoIncidente());
        Incidente incidente = Incidente.builder().idOcorrencia(9).descricao("Queda de peça").dataOcorrencia(DATA_FATO).build();

        comValidador.notificar(incidente);

        verify(validador).validar(incidente);
        verify(repository).save(any(NotificacaoOcorrencia.class));
    }

    @Test
    @DisplayName("Construtor sem Spring usa o validador e as fábricas padrão")
    void construtorPadrao() {
        NotificacaoOcorrenciaInternaAdapter padrao = new NotificacaoOcorrenciaInternaAdapter(repository);

        padrao.notificar(Incidente.builder().idOcorrencia(10).descricao("Fio exposto").dataOcorrencia(DATA_FATO).build());

        assertThat(gravada().tipoOcorrencia()).isEqualTo(TipoOcorrencia.INCIDENTE);
        assertThatThrownBy(() -> padrao.notificar(Incidente.builder().descricao("Sem id").dataOcorrencia(DATA_FATO).build()))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("As fábricas de acidente e de incidente são obrigatórias")
    void fabricasObrigatorias() {
        NotificacaoOcorrenciaValidador validador = new NotificacaoOcorrenciaValidador();

        assertThatThrownBy(() -> new NotificacaoOcorrenciaInternaAdapter(repository, validador, null,
                new FabricaRelatoIncidente()))
                .isInstanceOf(NullPointerException.class)
                .hasMessage("Fábrica de acidente é obrigatória.");
        assertThatThrownBy(() -> new NotificacaoOcorrenciaInternaAdapter(repository, validador,
                new FabricaRelatoAcidente(), null))
                .isInstanceOf(NullPointerException.class)
                .hasMessage("Fábrica de incidente é obrigatória.");
    }

    @Test
    @DisplayName("A consulta devolve as notificações na ordem do repositório (mais recente primeiro)")
    void listarDelegaAoRepositorio() {
        NotificacaoOcorrencia recente = new NotificacaoOcorrencia(2, 8, TipoOcorrencia.INCIDENTE, null, "Prensas",
                "Novo incidente registrado na área Prensas. Aguarda triagem.", LocalDateTime.of(2026, 9, 21, 9, 0));
        NotificacaoOcorrencia antiga = new NotificacaoOcorrencia(1, 7, TipoOcorrencia.ACIDENTE,
                NumeroProtocoloCAT.de("CAT-2026-09-0001"), "Prensas", "Novo acidente registrado.",
                LocalDateTime.of(2026, 9, 20, 10, 5));
        when(repository.findAllByOrderByCriadaEmDescIdDesc()).thenReturn(List.of(recente, antiga));

        assertThat(adapter.listar()).containsExactly(recente, antiga);
    }
}
