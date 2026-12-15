// Apoio dos testes de widget do módulo de áreas de risco (#323): registros de exemplo como o
// backend devolve e um respondedor padrão para áreas, setores, histórico, inspeções e EPIs.

import '../usuarios/apoio_usuarios.dart';

export '../usuarios/apoio_usuarios.dart'
    show
        ApiUsuariosFalsa,
        Requisicao,
        abrirApp,
        botao,
        campo,
        falhaComMensagem,
        noCampo,
        servidorFora,
        sessaoSupervisor,
        tocar;

const protetorJson = <String, Object?>{
  'id': 5,
  'nome': 'Protetor auricular',
  'numeroCa': '12345',
  'quantidade': 20,
  'estoqueMinimo': 5,
  'status': 'DISPONIVEL',
  'classificacao': 'PROTECAO_AUDITIVA',
};

const luvaAreaJson = <String, Object?>{
  'id': 6,
  'nome': 'Luva de vaqueta',
  'numeroCa': '54321',
  'quantidade': 15,
  'estoqueMinimo': 3,
  'status': 'DISPONIVEL',
  'classificacao': 'PROTECAO_DE_MEMBROS_SUPERIORES',
};

const setorProducaoJson = <String, Object?>{
  'id': 1,
  'nome': 'Produção',
  'descricao': 'Linha principal de soldagem',
  'localizacao': 'Galpão A',
  'status': 'ALTO',
};

const setorEstoqueJson = <String, Object?>{
  'id': 2,
  'nome': 'Estoque',
  'descricao': 'Armazenamento geral',
  'localizacao': 'Galpão B',
  'status': 'BAIXO',
};

const areaCaldeirariaJson = <String, Object?>{
  'id': 3,
  'codigo': 'AR-03',
  'nome': 'Caldeiraria',
  'descricao': 'Soldagem e corte de chapas',
  'nivelPerigo': 'ALTO',
  'setorId': 1,
  'agentesRisco': ['Ruído', 'Calor'],
  'limites': 'Entre pilares A e B',
  'episObrigatorios': [
    {
      'id': 5,
      'nome': 'Protetor auricular',
      'numeroCa': '12345',
      'status': 'DISPONIVEL',
    },
  ],
};

const areaAlmoxarifadoJson = <String, Object?>{
  'id': 4,
  'codigo': 'AR-04',
  'nome': 'Almoxarifado',
  'descricao': 'Guarda de peças',
  'nivelPerigo': 'BAIXO',
  'setorId': 2,
  'agentesRisco': ['Poeira'],
  'limites': 'Corredor norte',
  'episObrigatorios': [
    {
      'id': 6,
      'nome': 'Luva de vaqueta',
      'numeroCa': '54321',
      'status': 'DISPONIVEL',
    },
  ],
};

const historicoCaldeirariaJson = <String, Object?>{
  'id': 10,
  'tipoOperacao': 'ALTERACAO',
  'dataHora': '2026-11-26T09:15:00',
  'responsavel': 'gestor.demo@safeplace.com',
  'descricao': 'Grau de perigo: MEDIO -> ALTO. Justificativa: revisão anual.',
};

const inspecaoCaldeirariaJson = <String, Object?>{
  'id': 7,
  'areaRiscoId': 3,
  'dataInspecao': '2026-11-27',
  'responsavelId': 1,
  'responsavelNome': 'Gestor Demo',
  'naoConformidades': 1,
  'itens': [
    {
      'id': 1,
      'descricao': 'NR-26: sinalização de segurança',
      'conformidade': false,
      'observacoes': 'Faixa desgastada no corredor',
    },
    {
      'id': 2,
      'descricao': 'NR-12: proteção de máquinas',
      'conformidade': true,
      'observacoes': null,
    },
  ],
};

/// Respostas padrão de leitura do módulo; escritas caem em [UnimplementedError] até o teste trocar.
Object? responderAreasRisco(Requisicao r) => switch ((r.metodo, r.caminho)) {
  ('GET', '/areas-risco') => switch (r.consulta?['nivelPerigo']) {
    null => [areaCaldeirariaJson, areaAlmoxarifadoJson],
    'ALTO' => [areaCaldeirariaJson],
    'BAIXO' => [areaAlmoxarifadoJson],
    _ => <Object?>[],
  },
  ('GET', '/areas-risco/3') => areaCaldeirariaJson,
  ('GET', '/areas-risco/4') => areaAlmoxarifadoJson,
  ('GET', '/areas-risco/3/historico') => [historicoCaldeirariaJson],
  ('GET', '/areas-risco/4/historico') => <Object?>[],
  ('GET', '/areas-risco/3/inspecoes') => [inspecaoCaldeirariaJson],
  ('GET', '/areas-risco/4/inspecoes') => <Object?>[],
  ('GET', '/setores') => [setorProducaoJson, setorEstoqueJson],
  ('GET', '/setores/1') => setorProducaoJson,
  ('GET', '/setores/2') => setorEstoqueJson,
  ('GET', '/epis') => [protetorJson, luvaAreaJson],
  ('GET', '/usuarios/me') => responderPadrao(r),
  _ => throw UnimplementedError('Chamada inesperada: $r'),
};
