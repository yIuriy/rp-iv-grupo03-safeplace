<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="frontend/design-system/assets/logo-inverse.svg">
    <source media="(prefers-color-scheme: light)" srcset="frontend/design-system/assets/logo-primary.svg">
    <img src="frontend/design-system/assets/logo-primary.svg" alt="SafePlace" width="420">
  </picture>
</h1>

<p align="center">
  <strong>Registrar. Acompanhar. Agir.</strong><br>
  Segurança do trabalho: ocorrências, EPIs e áreas de risco.
</p>

<p align="center">
  <a href="backend/pom.xml"><img src="https://img.shields.io/badge/Java-21-174B3F?style=for-the-badge&amp;labelColor=243D35" alt="Java 21"></a>
  <a href="backend/pom.xml"><img src="https://img.shields.io/badge/Spring_Boot-4.1.1-174B3F?style=for-the-badge&amp;logo=springboot&amp;logoColor=white&amp;labelColor=243D35" alt="Spring Boot 4.1.1"></a>
  <a href="docker-compose.yml"><img src="https://img.shields.io/badge/PostgreSQL-16-174B3F?style=for-the-badge&amp;logo=postgresql&amp;logoColor=white&amp;labelColor=243D35" alt="PostgreSQL 16"></a>
  <br>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/React-19-174B3F?style=for-the-badge&amp;logo=react&amp;logoColor=white&amp;labelColor=243D35" alt="React 19"></a>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/TypeScript-6-174B3F?style=for-the-badge&amp;logo=typescript&amp;logoColor=white&amp;labelColor=243D35" alt="TypeScript 6"></a>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/Vite-8-174B3F?style=for-the-badge&amp;logo=vite&amp;logoColor=white&amp;labelColor=243D35" alt="Vite 8"></a>
  <br>
  <a href="https://github.com/yIuriy/rp-iv-grupo03-safeplace/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/yIuriy/rp-iv-grupo03-safeplace/ci.yml?branch=dev&amp;style=for-the-badge&amp;label=CI&amp;labelColor=243D35" alt="CI"></a>
</p>

<p align="center">
  <a href="#sobre-o-projeto">Sobre</a> ·
  <a href="#tecnologias">Tecnologias</a> ·
  <a href="#executar-com-docker-compose">Como executar</a> ·
  <a href="frontend/design-system/README.md">Design system</a> ·
  <a href="#documentação">Documentação</a> ·
  <a href="#membros-do-grupo">Equipe</a>
</p>

## Sobre o projeto

O SafePlace é um projeto de sistema para apoiar a segurança do trabalho, com foco no registro e acompanhamento de acidentes e incidentes, no controle de Equipamentos de Proteção Individual (EPIs) e no mapeamento de áreas de risco. Seus usuários com acesso são o Gestor de Segurança e o Supervisor, com permissões conforme cada perfil.

O Gestor gerencia as contas dos supervisores. O Supervisor cadastra os colaboradores e registra os relatos comunicados por eles. O Colaborador permanece cadastrado para vínculo a ocorrências, capacitações e empréstimos de EPIs, sem conta, senha ou acesso ao sistema.

Este repositório reúne o trabalho do Grupo 03 na disciplina de Resolução de Problemas IV, dando continuidade ao projeto elaborado em Análise e Projeto de Software (APS).

## Tecnologias

As tecnologias abaixo compõem a base do projeto. O que já está disponível está descrito em [Base implementada](#base-implementada).

| Parte | Tecnologias | Uso no projeto |
| --- | --- | --- |
| Interface web | **React 19**, **TypeScript 6** e **Vite 8** | Interface e componentes reutilizáveis. Configuração em [package.json](frontend/package.json). |
| API e regras de negócio | **Java 21** e **Spring Boot 4.1.1** | Serviços do backend e operações da API. Configuração em [pom.xml](backend/pom.xml). |
| Persistência | **PostgreSQL 16**, **Spring Data JPA** e **Flyway** | Armazenamento dos dados e controle das alterações no banco. Veja a [configuração de conexão](backend/src/main/resources/application.yaml) e as [migrações](backend/src/main/resources/db/migration/). |
| Ambiente de desenvolvimento | **Docker Compose** e **Maven Wrapper** | Execução dos serviços locais e compilação do backend. Veja o [Compose](docker-compose.yml) e os [comandos de desenvolvimento](#desenvolver-com-execução-local). |
| Documentação da API | **Springdoc**, **OpenAPI** e **Swagger UI** | Contrato da API e consulta interativa às operações em `/docs`. |
| Design e identidade visual | **Figma**, **SVG** e **CSS** | Logo, cores, tipografia e componentes do [design system](frontend/design-system/README.md). |

## Escopo inicial

O MVP, a versão inicial com as funcionalidades essenciais, prevê:

- Registro e acompanhamento de acidentes e incidentes.
- Identificação de acidentes relacionados a fatores humanos.
- Classificação do nível de periculosidade das tarefas.
- Definição e acompanhamento de planos de ação.
- Controle de certificações e treinamentos obrigatórios.
- Gestão do ciclo de vida e planejamento da substituição dos EPIs.
- Controle de estoque, manutenção, empréstimos e devoluções de EPIs.
- Cadastro, consulta e atualização de áreas de risco.
- Gestão de supervisores com conta de acesso e de colaboradores sem conta, conforme RF23.

A documentação dos casos de uso também inclui funcionalidades previstas para versões posteriores. O recorte da versão inicial está definido na [Especificação do MVP e Arquitetura](docs/mvp/especificacao-mvp-arquitetura.md).

## Base implementada

O [backend](backend/) usa Java 21, Spring Boot 4.1.1, persistência JPA, migrações Flyway e PostgreSQL. A base atual oferece operações completas de ocorrências e planos de ação em `/api/ocorrencias` e `/api/planos-acao`, cadastro, movimentações e manutenção de EPIs em `/api/epis`, empréstimos e projeções em `/api/emprestimos` e `/api/projecoes`, capacitações em `/api/capacitacoes`, gestão de usuários em `/api/usuarios`, mapeamento de áreas de risco em `/api/areas-risco` e classificação de tarefas em `/api/tarefas`, além de autenticação JWT e controle de acesso RBAC (RNF03).

O [frontend](frontend/README.md) usa React 19, TypeScript e Vite 8. A interface integra com a API o login, a gestão de usuários (supervisores e colaboradores), o controle de EPIs e estoque, empréstimos com painel de projeções do gestor, ocorrências e acompanhamento de planos de ação, áreas de risco, tarefas e capacitações, respeitando os perfis de acesso. O catálogo de componentes em `/design-system` continua disponível para referência.

## Executar com Docker Compose

É necessário ter Docker com o plugin Compose e as portas 5432, 8080 e 5173 disponíveis. Execute os comandos a partir da raiz do repositório. O [Compose](docker-compose.yml) inicia banco, backend e frontend na mesma máquina; os servidores dos diagramas de implantação não são pré-requisito para o desenvolvimento local.

Antes do primeiro uso, crie o arquivo `.env` a partir do modelo. Ele guarda a `JWT_SECRET`, chave que assina os tokens de login, e fica fora do Git. Sem essa chave, o backend não sobe.

```sh
cp .env.example .env
openssl rand -base64 32
```

Cole a saída do `openssl` depois de `JWT_SECRET=` no `.env`. Cada pessoa usa a própria chave, e a chave nunca vai para o repositório.

Inicie o banco:

```sh
docker compose up -d postgres
docker compose exec postgres pg_isready -U safeplace -d safeplace
```

Quando a verificação informar `accepting connections`, inicie as aplicações:

```sh
docker compose up -d --build backend frontend
docker compose ps
```

O Compose atual declara a ordem dos serviços, mas não contém verificação de prontidão do banco. Se a API encerrar por falta de conexão durante a primeira inicialização, confira os logs e inicie o backend novamente após o banco aceitar conexões:

```sh
docker compose logs backend
docker compose up -d backend
```

| Serviço | Endereço local | Como conferir |
| --- | --- | --- |
| Interface | [Tela de login](http://localhost:5173/login) | Deve apresentar o formulário de e-mail e senha. O [catálogo de componentes](http://localhost:5173/design-system) continua acessível sem login. |
| Backend | [Estado da aplicação](http://localhost:8080/actuator/health) | A resposta deve conter `"status":"UP"`. |
| API | [Documentação interativa](http://localhost:8080/docs) | Deve listar as operações completas de todos os módulos (13 controladores documentados com OpenAPI). |
| Contrato da API | [OpenAPI](http://localhost:8080/v3/api-docs) | Deve retornar a descrição da API em JSON. |
| Banco | `localhost:5432` | Banco `safeplace`, usuário `safeplace` e senha de desenvolvimento `safeplace`, conforme o Compose. |

Para entrar na interface é preciso existir um Gestor de Segurança na tabela `usuarios`, conforme a carga inicial prevista na [especificação do MVP, seção 3.1](docs/mvp/especificacao-mvp-arquitetura.md#31-pessoas-cadastradas-fluxo-de-acesso-e-ausência-de-autocadastro). A migração [V17](backend/src/main/resources/db/migration/V17__inserir_usuarios_demonstracao.sql) cria contas locais de demonstração de Gestor, Supervisor e Colaborador; o primeiro comentário dessa migração informa a senha dos dois perfis com acesso. Os detalhes estão no [README do frontend](frontend/README.md#primeiro-acesso).

Para encerrar os serviços mantendo os dados do volume do PostgreSQL:

```sh
docker compose down
```

## Desenvolver com execução local

Para executar as aplicações fora dos contêineres, use JDK 21 e Node.js 22.12 ou superior com npm. O backend inclui o Maven Wrapper, que baixa a versão configurada do Maven na primeira execução; não é necessário instalar Maven separadamente. Mantenha o PostgreSQL iniciado e verificado conforme os comandos anteriores, sem iniciar os contêineres de backend e frontend.

Em um terminal, a partir da raiz:

```sh
cd backend
./mvnw spring-boot:run
```

No Windows, use `mvnw.cmd` no lugar de `./mvnw`. A conexão é configurada em [application.yaml](backend/src/main/resources/application.yaml):

| Variável de ambiente | Padrão para execução local |
| --- | --- |
| `DB_HOST` | `localhost` |
| `DB_PORT` | `5432` |
| `DB_NAME` | `safeplace` |
| `DB_USER` | `safeplace` |
| `DB_PASSWORD` | `safeplace` |
| `JWT_SECRET` | Sem padrão. Obrigatória, com pelo menos 32 bytes. |

Antes de `./mvnw spring-boot:run`, defina a `JWT_SECRET` no terminal, por exemplo com `export JWT_SECRET="$(openssl rand -base64 32)"`. Os testes usam uma chave própria, definida em [config/application.yaml](backend/src/test/resources/config/application.yaml).

Se usar outra instância de PostgreSQL, crie o banco e o usuário e defina essas variáveis antes de iniciar o backend. O Flyway aplica os arquivos de [migração](backend/src/main/resources/db/migration/) na inicialização; o JPA valida o esquema resultante.

Em outro terminal, a partir da raiz:

```sh
cd frontend
npm ci
npm run dev
```

Use o endereço exibido pelo Vite. A configuração da URL da API e os comandos de validação da interface estão no [README do frontend](frontend/README.md).

Para testar e empacotar o backend, execute em `backend/`:

```sh
./mvnw test
./mvnw package
```

### Configuração dos Git Hooks

Após clonar o projeto, execute a partir da raiz:

```sh
./scripts/setup-git-hooks.sh
```

Antes de cada `git push`, o hook executará automaticamente no diretório `backend/`:

```sh
./mvnw clean verify
```

Se a compilação ou os testes falharem, o push será bloqueado. O hook não executa `docker build`.

A suíte é dividida em dois grupos. Os testes de domínio, casos de uso e controladores rodam sempre, sem banco. Os testes de integração — que aplicam as migrações Flyway, validam o mapeamento JPA e exercitam a API com o servidor real — precisam de um PostgreSQL e são **ignorados** quando não encontram nenhum, em vez de falhar. Há duas formas de fornecê-lo:

```sh
# 1. Docker disponível: os testes sobem o PostgreSQL sozinhos, via Testcontainers.
./mvnw test

# 2. Sem Docker: aponte para um PostgreSQL já em execução.
./mvnw test -Dsafeplace.test.datasource.url=jdbc:postgresql://localhost:5432/safeplace
```

A forma 1 funciona com o Docker 29, que exige a API 1.44 ou superior, a partir do Testcontainers 1.21.4. Versões anteriores não alcançam o daemon e ignoram os 131 testes de integração.

Use `-Dsafeplace.test.datasource.username` e `-Dsafeplace.test.datasource.password` se as credenciais forem diferentes de `safeplace`. O banco indicado recebe as migrações; os testes rodam em transações com rollback e não deixam dados. O relatório de cobertura fica em `backend/target/site/jacoco/index.html` e o empacotamento gera `backend/target/backend-0.0.1-SNAPSHOT.jar`.

### Integração contínua

O workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml) roda em todo PR e push para `dev` e `main`, com três jobs em paralelo:

| Job | O que valida |
|---|---|
| Backend | `./mvnw clean verify` com Testcontainers (JDK 21) e piso de cobertura do JaCoCo (92% de linhas, 74% de ramos) |
| Frontend | `npm ci`, `npm run lint`, `npm run build` e os testes Playwright (Chromium) |
| Mobile | `flutter analyze` e `flutter test`, incluindo a fumaça de `mobile/test/fumaca` |

No CI, `SAFEPLACE_TEST_DATASOURCE_EXIGIR=true` faz a falta de banco **derrubar** a suíte, em vez de ignorar os testes de integração. Use a mesma variável localmente para garantir que eles rodaram. O piso de cobertura também vale no hook de pre-push: sem Docker, os testes de integração são ignorados e a cobertura cai abaixo do piso, então aponte para um PostgreSQL com a forma 2 acima. O relatório de cobertura de cada execução fica nos artefatos do job.

## Documentação

- [Design system e biblioteca de componentes](frontend/design-system/README.md)
- [Identidade visual e arquivos de design](frontend/design/README.md)
- [Requisitos funcionais](docs/requisitos/requisitos-funcionais.md)
- [Requisitos não funcionais](docs/requisitos/requisitos-nao-funcionais.md)
- [Priorização de requisitos](docs/requisitos/priorizacao-moscow.md)
- [Casos de Uso](docs/casos-de-uso/casos-de-uso.md)
- [Histórias de usuário](docs/historias-de-usuario.md)
- [Glossário](docs/glossario.md)
- [Especificação do MVP e Arquitetura](docs/mvp/especificacao-mvp-arquitetura.md)
- [Especificação arquitetural](docs/arquitetura/especificacao-arquitetural.md)
- [Diagramas UML](docs/diagramas/)
- [Pendências da revisão documental](docs/mvp/especificacao-mvp-arquitetura.md#11-pendências-da-revisão-documental)

## Membros do grupo

| Membro |
| --- |
| Amanda Dias de Souza |
| Dyonathan Bento Laner |
| Iuri da Silva Fernandes |
| Rafaela de Menezes |
| Rafaela Pacheco Nunes |
| Sidnei Correia Junior |
