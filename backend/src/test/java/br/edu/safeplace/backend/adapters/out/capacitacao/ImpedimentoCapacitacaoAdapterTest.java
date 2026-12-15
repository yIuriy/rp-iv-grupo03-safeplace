/*
 * Issue #347: o adaptador que informa ao empréstimo os motivos de impedimento por capacitação (os
 * textos do 422 na entrega) repassa colaborador e EPI ao caso de uso e devolve a lista sem mudanças.
 */
package br.edu.safeplace.backend.adapters.out.capacitacao;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import br.edu.safeplace.backend.application.port.in.capacitacao.ConsultarCapacitacaoUseCase;

@ExtendWith(MockitoExtension.class)
@DisplayName("ImpedimentoCapacitacaoAdapter: motivos de impedimento por capacitação na entrega de EPI")
class ImpedimentoCapacitacaoAdapterTest {

    @Mock
    private ConsultarCapacitacaoUseCase consultarCapacitacaoUseCase;

    private ImpedimentoCapacitacaoAdapter adapter;

    @BeforeEach
    void criarAdapter() {
        adapter = new ImpedimentoCapacitacaoAdapter(consultarCapacitacaoUseCase);
    }

    @Test
    @DisplayName("Devolve os motivos na ordem dada pelo caso de uso")
    void devolveMotivosDoCasoDeUso() {
        List<String> motivos = List.of(
                "Certificação 'NR-33' vencida em 10/11/2026.",
                "Treinamento 'Proteção respiratória' não realizado.");
        when(consultarCapacitacaoUseCase.listarImpedimentosEpi(3, 8)).thenReturn(motivos);

        assertThat(adapter.listarParaEntrega(3, 8)).containsExactlyElementsOf(motivos);
        verify(consultarCapacitacaoUseCase).listarImpedimentosEpi(3, 8);
        verifyNoMoreInteractions(consultarCapacitacaoUseCase);
    }

    @Test
    @DisplayName("Colaborador apto: lista vazia, e a entrega segue")
    void colaboradorAptoDevolveListaVazia() {
        when(consultarCapacitacaoUseCase.listarImpedimentosEpi(3, 9)).thenReturn(List.of());

        assertThat(adapter.listarParaEntrega(3, 9)).isEmpty();
    }

    @Test
    @DisplayName("Não troca a ordem dos argumentos: colaborador primeiro, EPI depois")
    void preservaOrdemDosArgumentos() {
        lenient().when(consultarCapacitacaoUseCase.listarImpedimentosEpi(8, 3)).thenReturn(List.of("motivo invertido"));
        when(consultarCapacitacaoUseCase.listarImpedimentosEpi(3, 8)).thenReturn(List.of("motivo certo"));

        assertThat(adapter.listarParaEntrega(3, 8)).containsExactly("motivo certo");
    }
}
