// Testes de widget da listagem (`/areas-risco`) e do detalhe (`/areas-risco/{id}`) (#323):
// filtro por `nivelPerigo`, busca local, acesso por perfil (histórico só do Gestor) e cache offline.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safeplace/features/areas_risco/data/area_risco.dart';
import 'package:safeplace/features/areas_risco/presentation/areas_risco_page.dart';
import 'package:safeplace/shared/offline/cache_offline.dart';

import '../../apoio.dart';
import '../../shared/apoio_offline.dart';
import 'apoio_areas_risco.dart';

void main() {
  late ApiUsuariosFalsa api;

  setUp(() => api = ApiUsuariosFalsa(responderAreasRisco));

  test('busca local encontra por código, nome ou agente ignorando maiúsculas', () {
    final areas = lerAreasRisco([areaCaldeirariaJson, areaAlmoxarifadoJson]);
    expect(filtrarAreasRisco(areas, 'ar-03').single.id, 3);
    expect(filtrarAreasRisco(areas, 'POEIRA').single.id, 4);
    expect(filtrarAreasRisco(areas, '   '), hasLength(2));
  });

  group('listagem de áreas de risco', () {
    testWidgets('mostra áreas com setor, grau, agentes e EPIs obrigatórios', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoSupervisor,
        api: api,
        rota: '/areas-risco',
      );

      expect(find.text('2 áreas encontradas'), findsOneWidget);
      expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
      expect(find.text('Produção (Galpão A)'), findsOneWidget);
      expect(find.text('Agentes: Ruído, Calor'), findsOneWidget);
      expect(
        find.text('EPIs obrigatórios: Protetor auricular'),
        findsOneWidget,
      );
    });

    testWidgets('filtro por nivelPerigo consulta o servidor e permite limpar', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/areas-risco',
      );

      await tocar(tester, find.widgetWithText(ChoiceChip, 'Alto'));
      expect(find.text('1 área encontrada'), findsOneWidget);
      expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
      expect(find.text('AR-04 · Almoxarifado'), findsNothing);
      expect(
        api.recebidas.where((r) => r.caminho == '/areas-risco').last.consulta,
        {'nivelPerigo': 'ALTO'},
      );

      await tocar(tester, find.widgetWithText(ChoiceChip, 'Crítico'));
      expect(find.text('Nenhuma área encontrada'), findsOneWidget);

      await tocar(tester, find.text('Limpar filtros'));
      expect(find.text('2 áreas encontradas'), findsOneWidget);
    });

    testWidgets('sem conexão exibe cópia local com aviso de modo offline', (
      tester,
    ) async {
      final cache = ArmazenamentoCacheEmMemoria();
      await CacheOffline(
        cache,
      ).guardar(sessaoSupervisor.email, 'areas-risco', [areaCaldeirariaJson]);
      api.responder = servidorFora;

      await abrirApp(
        tester,
        sessao: sessaoSupervisor,
        api: api,
        cache: cache,
        rota: '/areas-risco',
      );

      expect(find.text('Modo offline: exibindo dados locais'), findsOneWidget);
      expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
    });
  });

  group('detalhe da área e histórico por perfil', () {
    testWidgets('Gestor vê detalhes completos e histórico de alterações', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoGestor,
        api: api,
        rota: '/areas-risco/3',
      );

      expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
      expect(find.text('Entre pilares A e B'), findsOneWidget);
      expect(find.text('• Protetor auricular (CA 12345)'), findsOneWidget);
      expect(find.text('Histórico de alterações'), findsOneWidget);
      expect(find.text('Alteração'), findsOneWidget);
      expect(
        find.textContaining('Justificativa: revisão anual.'),
        findsOneWidget,
      );
      expect(api.chamadas('GET', '/areas-risco/3/historico'), hasLength(1));
    });

    testWidgets('Supervisor consulta detalhes mas não consulta nem vê histórico', (
      tester,
    ) async {
      await abrirApp(
        tester,
        sessao: sessaoSupervisor,
        api: api,
        rota: '/areas-risco/3',
      );

      expect(find.text('AR-03 · Caldeiraria'), findsOneWidget);
      expect(find.text('• Protetor auricular (CA 12345)'), findsOneWidget);
      expect(find.text('Histórico de alterações'), findsNothing);
      expect(api.chamadas('GET', '/areas-risco/3/historico'), isEmpty);
    });
  });
}
