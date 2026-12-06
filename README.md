<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="frontend/design-system/assets/logo-inverse.svg">
    <source media="(prefers-color-scheme: light)" srcset="frontend/design-system/assets/logo-primary.svg">
    <img src="frontend/design-system/assets/logo-primary.svg" alt="SafePlace" width="420">
  </picture>
</h1>

<p align="center">
  <strong>Registrar. Acompanhar. Agir.</strong><br>
  Ocorrências, EPIs e áreas de risco na web e no celular.
</p>

<p align="center">
  <a href="backend/pom.xml"><img src="https://img.shields.io/badge/Java-21-174B3F?style=for-the-badge&amp;labelColor=243D35" alt="Java 21"></a>
  <a href="backend/pom.xml"><img src="https://img.shields.io/badge/Spring_Boot-4.1.1-174B3F?style=for-the-badge&amp;logo=springboot&amp;logoColor=white&amp;labelColor=243D35" alt="Spring Boot 4.1.1"></a>
  <a href="docker-compose.yml"><img src="https://img.shields.io/badge/PostgreSQL-16-174B3F?style=for-the-badge&amp;logo=postgresql&amp;logoColor=white&amp;labelColor=243D35" alt="PostgreSQL 16"></a>
  <br>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/React-19-174B3F?style=for-the-badge&amp;logo=react&amp;logoColor=white&amp;labelColor=243D35" alt="React 19"></a>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/TypeScript-6-174B3F?style=for-the-badge&amp;logo=typescript&amp;logoColor=white&amp;labelColor=243D35" alt="TypeScript 6"></a>
  <a href="mobile/pubspec.yaml"><img src="https://img.shields.io/badge/Flutter-3.50-174B3F?style=for-the-badge&amp;logo=flutter&amp;logoColor=white&amp;labelColor=243D35" alt="Flutter 3.50"></a>
  <br>
  <a href="https://github.com/yIuriy/rp-iv-grupo03-safeplace/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/yIuriy/rp-iv-grupo03-safeplace/ci.yml?branch=dev&amp;style=for-the-badge&amp;label=CI&amp;labelColor=243D35" alt="CI"></a>
</p>

<p align="center">
  <a href="#o-que-o-safeplace-faz">Funcionalidades</a> ·
  <a href="#arquitetura">Arquitetura</a> ·
  <a href="#como-executar">Como executar</a> ·
  <a href="#qualidade">Qualidade</a> ·
  <a href="#documentação">Documentação</a> ·
  <a href="#equipe">Equipe</a>
</p>

## O que o SafePlace faz

O SafePlace apoia a segurança do trabalho de uma empresa. Ele registra acidentes e incidentes, controla os Equipamentos de Proteção Individual (EPIs) e mapeia as áreas de risco. O mesmo backend atende a interface web e o app Android e iOS.

| Módulo | O que resolve | Requisitos |
| --- | --- | --- |
| **Ocorrências** | Registro, triagem e acompanhamento de acidentes e incidentes, com planos de ação e avisos de prazo. | RF01, RF02, RF07, RF13, RF16 |
| **EPIs** | Estoque, entradas e saídas, manutenção e previsão de substituição. | RF03, RF04, RF21 |
| **Empréstimos** | Entrega e devolução de EPIs, atrasos e bloqueio de quem está sem a capacitação exigida. | RF11 |
| **Áreas de risco** | Setores físicos, áreas com seus agentes de risco e inspeções. | RF05, RF09 |
| **Tarefas** | Nível de periculosidade, alocação de colaboradores e EPIs obrigatórios. | RF06, RF10, RF12 |
| **Capacitações** | Certificações e treinamentos com controle de vencimento. | RF10 |
| **Relatórios** | Pré-visualização e download em CSV ou PDF. | RF18 |
| **Usuários** | Contas de supervisores e cadastro de colaboradores. | RF23 |

Três perfis aparecem no sistema, e só dois entram nele:

| Perfil | Tem conta? | Papel |
| --- | :---: | --- |
| Gestor de Segurança | Sim | Gerencia supervisores, cadastros, alertas e relatórios. |
| Supervisor | Sim | Cadastra colaboradores, registra os relatos deles e consulta os módulos. |
| Colaborador | Não | Fica cadastrado para vínculo com ocorrências, capacitações e empréstimos. |

## Arquitetura

O backend segue a **Arquitetura Hexagonal** (portas e adaptadores). As regras de negócio ficam no centro e não conhecem a web, o banco nem o celular. A interface web e o app Flutter são adaptadores de entrada que usam a mesma API REST em `/api`, com login por JWT (token assinado que identifica o usuário) e acesso por perfil.

```mermaid
flowchart LR
  subgraph clientes["Clientes"]
    web["Web<br/>React 19 + Vite 8"]
    app["Mobile<br/>Flutter, Android e iOS"]
  end

  subgraph backend["Backend Spring Boot"]
    entrada["Adaptadores de entrada<br/>controllers REST, JWT e perfis"]
    aplicacao["Aplicação<br/>casos de uso e portas"]
    dominio["Domínio<br/>entidades e regras"]
    saida["Adaptadores de saída<br/>JPA, auditoria e relatórios"]
  end

  banco[("PostgreSQL 16<br/>migrações Flyway")]

  web -- "REST /api + JWT" --> entrada
  app -- "REST /api + JWT" --> entrada
  entrada --> aplicacao
  aplicacao --> dominio
  aplicacao -- "portas de saída" --> saida
  saida --> banco

  classDef cliente fill:#DDF2E7,stroke:#174B3F,color:#172B26
  classDef nucleo fill:#174B3F,stroke:#102F29,color:#FFFFFF
  classDef adaptador fill:#D7EB83,stroke:#174B3F,color:#172B26
  classDef dados fill:#FFFFFF,stroke:#174B3F,color:#172B26
  class web,app cliente
  class aplicacao,dominio nucleo
  class entrada,saida adaptador
  class banco dados
  style clientes fill:#F6F7F2,stroke:#174B3F,color:#172B26
  style backend fill:#F6F7F2,stroke:#174B3F,color:#172B26
```

| Parte | Pasta | Organização |
| --- | --- | --- |
| Backend | [`backend/`](backend/README.md) | `domain`, `application` (casos de uso e portas) e `adapters` (`in` para web, `out` para banco e serviços). |
| Web | [`frontend/`](frontend/README.md) | Uma pasta por módulo em `src/features`, com componentes do [design system](frontend/design-system/README.md). |
| Mobile | [`mobile/`](mobile/README.md) | Cada módulo em `lib/features` repete `domain`, `data` e `presentation`. Consultas funcionam offline com a última cópia salva. |

Os detalhes estão na [especificação arquitetural](docs/arquitetura/especificacao-arquitetural.md) e nos [padrões de projeto](docs/arquitetura/padroes-de-projeto.md).

## Como executar

Precisa de Docker com o plugin Compose e das portas 5432, 8080 e 5173 livres. Na raiz do repositório, crie o `.env` e cole a saída do `openssl` depois de `JWT_SECRET=`. Essa chave assina os tokens de login e nunca vai para o Git.

```sh
cp .env.example .env
openssl rand -base64 32
```

Suba o banco, espere a resposta `accepting connections` e depois suba as aplicações:

```sh
docker compose up -d postgres
docker compose exec postgres pg_isready -U safeplace -d safeplace
docker compose up -d --build backend frontend
```

| Serviço | Endereço |
| --- | --- |
| Interface web | [localhost:5173/login](http://localhost:5173/login) |
| Documentação da API (Swagger) | [localhost:8080/docs](http://localhost:8080/docs) |
| Estado do backend | [localhost:8080/actuator/health](http://localhost:8080/actuator/health) |
| Banco | `localhost:5432`, banco, usuário e senha `safeplace` |

A migração [V17](backend/src/main/resources/db/migration/V17__inserir_usuarios_demonstracao.sql) cria as contas de demonstração do Gestor e do Supervisor, e o primeiro comentário dela traz a senha. Para rodar o app no emulador ou no celular, siga o [README do mobile](mobile/README.md#como-rodar). Para rodar o backend ou a web fora do contêiner, veja o [README do backend](backend/README.md) e o [README do frontend](frontend/README.md).

## Qualidade

O [CI](.github/workflows/ci.yml) roda em todo PR e push para `dev` e `main`:

| Job | O que valida |
| --- | --- |
| Backend | `./mvnw clean verify` com PostgreSQL real e piso de cobertura de 92% de linhas e 74% de ramos. |
| Frontend | Lint, build e testes Playwright com a API simulada. |
| Mobile | `flutter analyze` e `flutter test`, incluindo a suíte de fumaça. |
| E2E real | A pilha inteira do Docker Compose percorrida pelo Playwright com os dois perfis. |

Depois de clonar, rode `./scripts/setup-git-hooks.sh` para que o push só saia com o backend e o mobile verdes.

## Documentação

| Produto | Projeto |
| --- | --- |
| [Requisitos funcionais](docs/requisitos/requisitos-funcionais.md) | [Especificação do MVP](docs/mvp/especificacao-mvp-arquitetura.md) |
| [Requisitos não funcionais](docs/requisitos/requisitos-nao-funcionais.md) | [Especificação arquitetural](docs/arquitetura/especificacao-arquitetural.md) |
| [Casos de uso](docs/casos-de-uso/casos-de-uso.md) | [Diagramas UML](docs/diagramas/) |
| [Histórias de usuário](docs/historias-de-usuario.md) | [Matriz de rastreabilidade](docs/mvp/matriz-rastreabilidade-evidencias.md) |
| [Glossário](docs/glossario.md) | [Design system](frontend/design-system/README.md) |

## Equipe

Grupo 03 de Resolução de Problemas IV, na Unipampa. O projeto continua o trabalho de Análise e Projeto de Software (APS).

<table>
  <tr>
    <td align="center" width="33%">
      <a href="https://github.com/amandadiasdev"><img src="https://github.com/amandadiasdev.png?size=160" width="96" alt="Foto de Amanda Dias de Souza"></a><br>
      <strong>Amanda Dias de Souza</strong><br>
      <a href="https://github.com/amandadiasdev">@amandadiasdev</a><br>
      <sub><a href="mailto:amandadds.aluno@unipampa.edu.br">amandadds.aluno@unipampa.edu.br</a></sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/Dyonathan-Laner"><img src="https://github.com/Dyonathan-Laner.png?size=160" width="96" alt="Foto de Dyonathan Bento Laner"></a><br>
      <strong>Dyonathan Bento Laner</strong><br>
      <a href="https://github.com/Dyonathan-Laner">@Dyonathan-Laner</a><br>
      <sub><a href="mailto:dyonathanlaner.aluno@unipampa.edu.br">dyonathanlaner.aluno@unipampa.edu.br</a></sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/yIuriy"><img src="https://github.com/yIuriy.png?size=160" width="96" alt="Foto de Iuri da Silva Fernandes"></a><br>
      <strong>Iuri da Silva Fernandes</strong><br>
      <a href="https://github.com/yIuriy">@yIuriy</a><br>
      <sub><a href="mailto:iurifernandes.aluno@unipampa.edu.br">iurifernandes.aluno@unipampa.edu.br</a></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <a href="https://github.com/Rafaela-06"><img src="https://github.com/Rafaela-06.png?size=160" width="96" alt="Foto de Rafaela de Menezes"></a><br>
      <strong>Rafaela de Menezes</strong><br>
      <a href="https://github.com/Rafaela-06">@Rafaela-06</a><br>
      <sub><a href="mailto:rafaeladm.aluno@unipampa.edu.br">rafaeladm.aluno@unipampa.edu.br</a></sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/rafaelapnunes"><img src="https://github.com/rafaelapnunes.png?size=160" width="96" alt="Foto de Rafaela Pacheco Nunes"></a><br>
      <strong>Rafaela Pacheco Nunes</strong><br>
      <a href="https://github.com/rafaelapnunes">@rafaelapnunes</a><br>
      <sub><a href="mailto:rafaelanunes.aluno@unipampa.edu.br">rafaelanunes.aluno@unipampa.edu.br</a></sub>
    </td>
    <td align="center" width="33%">
      <a href="https://github.com/sidneicjr28"><img src="https://github.com/sidneicjr28.png?size=160" width="96" alt="Foto de Sidnei Correia Junior"></a><br>
      <strong>Sidnei Correia Junior</strong><br>
      <a href="https://github.com/sidneicjr28">@sidneicjr28</a><br>
      <sub><a href="mailto:sidneicorreia.aluno@unipampa.edu.br">sidneicorreia.aluno@unipampa.edu.br</a></sub>
    </td>
  </tr>
</table>
