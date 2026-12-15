package br.edu.safeplace.backend.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

import java.util.Set;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor;
import org.springframework.scheduling.config.CronTask;
import org.springframework.scheduling.config.ScheduledTask;
import org.springframework.scheduling.config.ScheduledTaskHolder;

import br.edu.safeplace.backend.adapters.in.agendamento.AlertaPrazoAcaoAgendador;
import br.edu.safeplace.backend.application.port.in.EmitirAlertasPrazoUseCase;

/**
 * Liga e desliga as rotinas agendadas (issues #196 e #346). A suíte desliga o agendamento pelo Surefire
 * ({@code safeplace.agendamento.ativo=false}); aqui cada contexto define a propriedade e confere se a
 * rotina dos alertas de prazo fica, ou não, registrada no cron.
 */
@DisplayName("Testes de Unidade - AgendamentoConfig (rotinas agendadas, issue #196)")
class AgendamentoConfigTest {

    private static final String CRON_PADRAO = "0 0 * * * *";

    private final ApplicationContextRunner contexto = new ApplicationContextRunner()
            .withUserConfiguration(AgendamentoConfig.class)
            .withBean(EmitirAlertasPrazoUseCase.class, () -> mock(EmitirAlertasPrazoUseCase.class))
            .withBean(AlertaPrazoAcaoAgendador.class);

    @Test
    @DisplayName("Ativo: registra a verificação dos alertas de prazo de hora em hora")
    void ativoRegistraRotinaNoCronPadrao() {
        contexto.withPropertyValues("safeplace.agendamento.ativo=true").run(ctx -> {
            assertThat(ctx).hasSingleBean(AgendamentoConfig.class);
            assertThat(ctx).hasSingleBean(ScheduledAnnotationBeanPostProcessor.class);
            assertThat(cronDaVerificacaoDePrazos(tarefas(ctx.getBean(ScheduledTaskHolder.class))))
                    .isEqualTo(CRON_PADRAO);
        });
    }

    @Test
    @DisplayName("Ativo: o cron dos alertas vem da propriedade safeplace.plano-acao.alertas.cron")
    void cronConfiguravel() {
        contexto.withPropertyValues("safeplace.agendamento.ativo=true", "safeplace.plano-acao.alertas.cron=0 */15 * * * *")
                .run(ctx -> assertThat(cronDaVerificacaoDePrazos(tarefas(ctx.getBean(ScheduledTaskHolder.class))))
                        .isEqualTo("0 */15 * * * *"));
    }

    @Test
    @DisplayName("Sem a propriedade, o agendamento fica ligado (matchIfMissing)")
    void ligadoQuandoAPropriedadeFalta() {
        // O Surefire define safeplace.agendamento.ativo=false nas propriedades de sistema: sem elas, a
        // propriedade realmente falta neste contexto.
        contexto.withInitializer(ctx -> ctx.getEnvironment().getPropertySources()
                        .remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME))
                .withInitializer(ctx -> ctx.getEnvironment().getPropertySources()
                        .remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME))
                .run(ctx -> {
                    assertThat(ctx.getEnvironment().getProperty("safeplace.agendamento.ativo")).isNull();
                    assertThat(ctx).hasSingleBean(AgendamentoConfig.class);
                    assertThat(ctx).hasSingleBean(ScheduledAnnotationBeanPostProcessor.class);
                });
    }

    @Test
    @DisplayName("Desligado: nenhuma rotina é agendada, embora o componente da rotina continue no contexto")
    void desligadoNaoAgenda() {
        contexto.withPropertyValues("safeplace.agendamento.ativo=false").run(ctx -> {
            assertThat(ctx).doesNotHaveBean(AgendamentoConfig.class);
            assertThat(ctx).doesNotHaveBean(ScheduledAnnotationBeanPostProcessor.class);
            assertThat(ctx).hasSingleBean(AlertaPrazoAcaoAgendador.class);
        });
    }

    private static Set<ScheduledTask> tarefas(ScheduledTaskHolder holder) {
        return holder.getScheduledTasks();
    }

    private static String cronDaVerificacaoDePrazos(Set<ScheduledTask> tarefas) {
        return tarefas.stream()
                .filter(tarefa -> tarefa.getTask() instanceof CronTask)
                .filter(tarefa -> tarefa.toString().contains("verificarPrazos"))
                .map(tarefa -> ((CronTask) tarefa.getTask()).getExpression())
                .findFirst()
                .orElseThrow(() -> new AssertionError("Rotina verificarPrazos não agendada: " + tarefas));
    }
}
