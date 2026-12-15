/*
 * Issue #347: verifica, com a Criteria API simulada, que OcorrenciaEspecificacoes monta uma condição
 * para cada critério informado no filtro de ocorrências (período, setor, colaborador, tipo e
 * gravidade) e nenhuma para os critérios vazios.
 */
package br.edu.safeplace.backend.adapters.out.persistencia;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import java.time.LocalDate;
import java.time.LocalDateTime;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Sort;

import br.edu.safeplace.backend.application.dto.input.FiltroOcorrenciasDTO;
import br.edu.safeplace.backend.domain.comum.NivelPerigo;
import br.edu.safeplace.backend.domain.ocorrencia.Acidente;
import br.edu.safeplace.backend.domain.ocorrencia.Incidente;
import br.edu.safeplace.backend.domain.ocorrencia.Ocorrencia;
import br.edu.safeplace.backend.domain.ocorrencia.TipoOcorrencia;
import jakarta.persistence.criteria.CriteriaBuilder;
import jakarta.persistence.criteria.CriteriaQuery;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Join;
import jakarta.persistence.criteria.JoinType;
import jakarta.persistence.criteria.Path;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;

@ExtendWith(MockitoExtension.class)
@DisplayName("OcorrenciaEspecificacoes: uma condição por critério do filtro de ocorrências")
class OcorrenciaEspecificacoesTest {

    @Mock
    private Root<Ocorrencia> root;

    @Mock
    private CriteriaQuery<?> query;

    @Mock
    private CriteriaBuilder builder;

    @Mock
    private Predicate condicao;

    @Mock
    private Predicate todas;

    private Predicate montar(FiltroOcorrenciasDTO filtro) {
        return OcorrenciaEspecificacoes.atendem(filtro).toPredicate(root, query, builder);
    }

    @Test
    @DisplayName("Filtro vazio junta zero condições e não consulta nenhum campo")
    void filtroVazioNaoCriaCondicao() {
        doReturn(todas).when(builder).and();

        assertThat(montar(FiltroOcorrenciasDTO.SEM_FILTRO)).isSameAs(todas);
        verify(root, never()).get(anyString());
        verify(root, never()).join(anyString(), any(JoinType.class));
        verify(query, never()).subquery(any(Class.class));
    }

    @Test
    @DisplayName("Período vai do início do primeiro dia até antes do dia seguinte ao último")
    void periodoUsaInicioInclusivoEFimExclusivo(@Mock Path<LocalDateTime> data) {
        doReturn(data).when(root).get("dataOcorrencia");
        LocalDateTime inicio = LocalDateTime.of(2026, 11, 1, 0, 0);
        LocalDateTime fimExclusivo = LocalDateTime.of(2026, 12, 1, 0, 0);
        doReturn(condicao).when(builder).greaterThanOrEqualTo(data, inicio);
        doReturn(condicao).when(builder).lessThan(data, fimExclusivo);
        // Array explícito: and(a, b) sem ele cairia na sobrecarga de dois argumentos, não na de varargs.
        doReturn(todas).when(builder).and(new Predicate[] {condicao, condicao});

        Predicate resultado = montar(new FiltroOcorrenciasDTO(
                LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30), null, null));

        assertThat(resultado).isSameAs(todas);
        verify(builder).greaterThanOrEqualTo(data, inicio);
        verify(builder).lessThan(data, fimExclusivo);
    }

    @Test
    @DisplayName("Só a data final informada gera só o limite superior")
    void soDataFinalGeraSoLimiteSuperior(@Mock Path<LocalDateTime> data) {
        doReturn(data).when(root).get("dataOcorrencia");
        LocalDateTime fimExclusivo = LocalDateTime.of(2026, 3, 1, 0, 0);
        doReturn(condicao).when(builder).lessThan(data, fimExclusivo);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, LocalDate.of(2026, 2, 28), null, null))).isSameAs(todas);
        verify(builder, never()).greaterThanOrEqualTo(any(Expression.class), any(LocalDateTime.class));
    }

    @Test
    @DisplayName("Setor filtra pelo setor da área com junção interna, que exclui ocorrência sem área")
    void setorUsaJuncaoInternaComArea(@Mock Join<Object, Object> area, @Mock Path<Object> setor,
            @Mock Path<Object> setorId) {
        doReturn(area).when(root).join("area", JoinType.INNER);
        doReturn(setor).when(area).get("setor");
        doReturn(setorId).when(setor).get("id");
        doReturn(condicao).when(builder).equal(setorId, 4);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, null, 4, null))).isSameAs(todas);
        verify(root).join("area", JoinType.INNER);
    }

    @Test
    @DisplayName("Colaborador filtra pela chave do colaborador envolvido")
    void colaboradorFiltraPelaChave(@Mock Path<Object> colaborador, @Mock Path<Object> colaboradorId) {
        doReturn(colaborador).when(root).get("colaborador");
        doReturn(colaboradorId).when(colaborador).get("id");
        doReturn(condicao).when(builder).equal(colaboradorId, 7);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, null, null, 7))).isSameAs(todas);
        verify(builder).equal(colaboradorId, 7);
    }

    @Test
    @DisplayName("Tipo ACIDENTE compara a subclasse com Acidente")
    void tipoAcidenteComparaSubclasse(@Mock Expression<Class<? extends Ocorrencia>> tipo) {
        doReturn(tipo).when(root).type();
        doReturn(condicao).when(builder).equal(tipo, Acidente.class);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, null, null, null, TipoOcorrencia.ACIDENTE, null)))
                .isSameAs(todas);
        verify(builder).equal(tipo, Acidente.class);
    }

    @Test
    @DisplayName("Tipo INCIDENTE compara a subclasse com Incidente")
    void tipoIncidenteComparaSubclasse(@Mock Expression<Class<? extends Ocorrencia>> tipo) {
        doReturn(tipo).when(root).type();
        doReturn(condicao).when(builder).equal(tipo, Incidente.class);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, null, null, null, TipoOcorrencia.INCIDENTE, null)))
                .isSameAs(todas);
        verify(builder).equal(tipo, Incidente.class);
    }

    @Test
    @DisplayName("Gravidade usa subconsulta em acidentes, que deixa incidentes de fora")
    void gravidadeUsaSubconsultaDeAcidentes(@Mock Subquery<Integer> acidentes, @Mock Root<Acidente> acidente,
            @Mock Path<Integer> idAcidente, @Mock Path<Object> gravidade, @Mock Path<Object> idOcorrencia,
            @Mock Predicate mesmaGravidade) {
        doReturn(acidentes).when(query).subquery(Integer.class);
        doReturn(acidente).when(acidentes).from(Acidente.class);
        doReturn(idAcidente).when(acidente).get("idOcorrencia");
        doReturn(gravidade).when(acidente).get("gravidade");
        doReturn(acidentes).when(acidentes).select(idAcidente);
        doReturn(mesmaGravidade).when(builder).equal(gravidade, NivelPerigo.ALTO);
        doReturn(idOcorrencia).when(root).get("idOcorrencia");
        doReturn(condicao).when(idOcorrencia).in(acidentes);
        doReturn(todas).when(builder).and(condicao);

        assertThat(montar(new FiltroOcorrenciasDTO(null, null, null, null, null, NivelPerigo.ALTO)))
                .isSameAs(todas);
        verify(acidentes).where(mesmaGravidade);
        verify(idOcorrencia).in(acidentes);
    }

    @Test
    @DisplayName("Ordem de registro é crescente pelo identificador da ocorrência")
    void ordemDeRegistroPeloIdentificador() {
        assertThat(OcorrenciaEspecificacoes.ORDEM_DE_REGISTRO)
                .isEqualTo(Sort.by(Sort.Direction.ASC, "idOcorrencia"));
    }
}
