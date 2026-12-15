package br.edu.safeplace.backend.adapters.out.notificacao;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import br.edu.safeplace.backend.adapters.out.persistencia.NotificacaoAcaoGravador;
import br.edu.safeplace.backend.adapters.out.persistencia.NotificacaoAcaoJpaRepository;
import br.edu.safeplace.backend.domain.area_risco.Setor;
import br.edu.safeplace.backend.domain.comum.NivelPerigo;
import br.edu.safeplace.backend.domain.ocorrencia.AvisoAcao;
import br.edu.safeplace.backend.domain.ocorrencia.Incidente;
import br.edu.safeplace.backend.domain.ocorrencia.MotivoAvisoAcao;
import br.edu.safeplace.backend.domain.ocorrencia.NotificacaoAcao;
import br.edu.safeplace.backend.domain.ocorrencia.Ocorrencia;
import br.edu.safeplace.backend.domain.ocorrencia.PlanoDeAcao;
import br.edu.safeplace.backend.domain.ocorrencia.PlanoDeAcaoBuilder;
import br.edu.safeplace.backend.domain.usuario.Colaborador;
import br.edu.safeplace.backend.validacao.ocorrencia.AvisoAcaoValidador;

/**
 * Canal interno dos avisos das ações do plano (UC07; issues #196, #262, #266 e #346): valida o aviso, monta a
 * notificação e escolhe a gravação pelo motivo (alerta de prazo único ou reatribuição sempre gravada).
 */
@ExtendWith(MockitoExtension.class)
@DisplayName("Testes de Unidade - NotificacaoAcaoInternaAdapter (avisos das ações do plano, UC07)")
class NotificacaoAcaoInternaAdapterTest {

    private static final LocalDate HOJE = LocalDate.of(2026, 10, 18);
    private static final LocalDate PRAZO = HOJE.plusDays(2);

    @Mock
    private NotificacaoAcaoJpaRepository repository;

    @Mock
    private NotificacaoAcaoGravador gravador;

    private NotificacaoAcaoInternaAdapter adapter;

    private final Colaborador maria = new Colaborador(7, "52998224725", "Maria Souza", LocalDate.of(1990, 1, 1),
            null, true, LocalDateTime.now(), LocalDateTime.now());
    private final Setor manutencao = Setor.reconstituir(4, "Manutenção", null, "Bloco A", NivelPerigo.MEDIO);
    private final Ocorrencia ocorrencia = Incidente.builder()
            .idOcorrencia(5)
            .descricao("Piso molhado")
            .dataOcorrencia(HOJE.atStartOfDay())
            .build();
    private final PlanoDeAcao acao = new PlanoDeAcaoBuilder()
            .id(12)
            .ocorrencia(ocorrencia)
            .medidasCorretivas("Sinalizar piso")
            .prazo(PRAZO)
            .responsavelColaborador(maria)
            .build();

    @BeforeEach
    void setUp() {
        adapter = new NotificacaoAcaoInternaAdapter(repository, gravador, new AvisoAcaoValidador());
    }

    private AvisoAcao aviso(MotivoAvisoAcao motivo, Colaborador colaborador, Setor setor) {
        return new AvisoAcao(acao, ocorrencia, motivo, colaborador, setor, PRAZO, HOJE);
    }

    @Test
    @DisplayName("Alerta de prazo inédito: grava pela regra de emissão única e devolve verdadeiro")
    void alertaDePrazoInedito() {
        when(gravador.gravarAlertaPrazoUnico(any())).thenReturn(true);

        boolean entregue = adapter.notificar(aviso(MotivoAvisoAcao.PRAZO, maria, null));

        ArgumentCaptor<NotificacaoAcao> gravada = ArgumentCaptor.forClass(NotificacaoAcao.class);
        verify(gravador).gravarAlertaPrazoUnico(gravada.capture());
        verify(gravador, never()).gravar(any());
        assertThat(entregue).isTrue();
        NotificacaoAcao notificacao = gravada.getValue();
        assertThat(notificacao.getMotivo()).isEqualTo(MotivoAvisoAcao.PRAZO);
        assertThat(notificacao.getIdAcao()).isEqualTo(12);
        assertThat(notificacao.getIdOcorrencia()).isEqualTo(5);
        assertThat(notificacao.getResponsavelTipo()).isEqualTo(NotificacaoAcao.RESPONSAVEL_COLABORADOR);
        assertThat(notificacao.getResponsavelId()).isEqualTo(7);
        assertThat(notificacao.getResponsavelNome()).isEqualTo("Maria Souza");
        assertThat(notificacao.getPrazo()).isEqualTo(PRAZO);
        assertThat(notificacao.getDataAviso()).isEqualTo(HOJE);
        assertThat(notificacao.getMensagem())
                .isEqualTo("Ação #12 da ocorrência #5 com prazo em 20/10/2026. Responsável: Maria Souza (colaborador).");
    }

    @Test
    @DisplayName("Alerta de prazo já emitido para a mesma ação e prazo: devolve falso")
    void alertaDePrazoRepetido() {
        when(gravador.gravarAlertaPrazoUnico(any())).thenReturn(false);

        assertThat(adapter.notificar(aviso(MotivoAvisoAcao.PRAZO, maria, null))).isFalse();
        verify(gravador, never()).gravar(any());
    }

    @Test
    @DisplayName("Reatribuição: grava sempre, sem a regra de emissão única, com o setor como responsável")
    void reatribuicaoSempreGravada() {
        when(gravador.gravar(any())).thenReturn(true);

        boolean entregue = adapter.notificar(aviso(MotivoAvisoAcao.REATRIBUICAO, null, manutencao));

        ArgumentCaptor<NotificacaoAcao> gravada = ArgumentCaptor.forClass(NotificacaoAcao.class);
        verify(gravador).gravar(gravada.capture());
        verify(gravador, never()).gravarAlertaPrazoUnico(any());
        assertThat(entregue).isTrue();
        assertThat(gravada.getValue().getResponsavelTipo()).isEqualTo(NotificacaoAcao.RESPONSAVEL_SETOR);
        assertThat(gravada.getValue().getResponsavelId()).isEqualTo(4);
        assertThat(gravada.getValue().getMensagem())
                .isEqualTo("Ação #12 da ocorrência #5 reatribuída a setor Manutenção. Prazo: 20/10/2026. "
                        + "Comunique o novo responsável.");
    }

    @Test
    @DisplayName("Aviso sem responsável ou com dois responsáveis é recusado antes de gravar")
    void avisoSemResponsavelUnicoRecusado() {
        assertThatThrownBy(() -> adapter.notificar(aviso(MotivoAvisoAcao.PRAZO, null, null)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("O aviso exige um único responsável");
        assertThatThrownBy(() -> adapter.notificar(aviso(MotivoAvisoAcao.REATRIBUICAO, maria, manutencao)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("O aviso exige um único responsável");
        verifyNoInteractions(gravador, repository);
    }

    @Test
    @DisplayName("Aviso de ação ainda não registrada é recusado antes de gravar")
    void avisoDeAcaoNaoRegistradaRecusado() {
        PlanoDeAcao semId = new PlanoDeAcaoBuilder()
                .ocorrencia(ocorrencia)
                .medidasCorretivas("Sinalizar piso")
                .prazo(PRAZO)
                .responsavelColaborador(maria)
                .build();

        assertThatThrownBy(() -> adapter.notificar(
                new AvisoAcao(semId, ocorrencia, MotivoAvisoAcao.PRAZO, maria, null, PRAZO, HOJE)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("O aviso exige uma ação já registrada.");
        verifyNoInteractions(gravador, repository);
    }

    @Test
    @DisplayName("A consulta devolve os avisos na ordem do repositório (mais recente primeiro)")
    void listarDelegaAoRepositorio() {
        NotificacaoAcao recente = new NotificacaoAcao(aviso(MotivoAvisoAcao.REATRIBUICAO, null, manutencao));
        NotificacaoAcao antiga = new NotificacaoAcao(aviso(MotivoAvisoAcao.PRAZO, maria, null));
        when(repository.findAllByOrderByCriadaEmDescIdDesc()).thenReturn(List.of(recente, antiga));

        assertThat(adapter.listar()).containsExactly(recente, antiga);
    }

    @Test
    @DisplayName("Construtor sem Spring usa o gravador e o validador padrão sobre o mesmo repositório")
    void construtorPadrao() {
        NotificacaoAcaoInternaAdapter padrao = new NotificacaoAcaoInternaAdapter(repository);
        when(repository.existsByAcaoIdAndPrazoAndMotivo(12, PRAZO, MotivoAvisoAcao.PRAZO)).thenReturn(false);

        assertThat(padrao.notificar(aviso(MotivoAvisoAcao.PRAZO, maria, null))).isTrue();
        verify(repository).saveAndFlush(any(NotificacaoAcao.class));

        assertThatThrownBy(() -> padrao.notificar(aviso(MotivoAvisoAcao.PRAZO, null, null)))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
