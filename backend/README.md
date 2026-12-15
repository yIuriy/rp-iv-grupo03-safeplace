# SafePlace backend

API REST do SafePlace em Java 21 e Spring Boot 4.1.1, com PostgreSQL 16, Spring Data JPA e Flyway. A organização em portas e adaptadores está na [especificação arquitetural](../docs/arquitetura/especificacao-arquitetural.md) e no [guia da arquitetura hexagonal](../docs/arquitetura/HEXAGONAL_ARCHITECTURE_GUIDE.md).

## Executar fora do contêiner

Use JDK 21. O Maven Wrapper baixa a versão configurada do Maven na primeira execução, então não é necessário instalar Maven. Mantenha o PostgreSQL do Compose iniciado e verificado, conforme o [README da raiz](../README.md#como-executar).

```sh
cd backend
export JWT_SECRET="$(openssl rand -base64 32)"
./mvnw spring-boot:run
```

No Windows, use `mvnw.cmd` no lugar de `./mvnw`. A conexão é configurada em [application.yaml](src/main/resources/application.yaml):

| Variável de ambiente | Padrão para execução local |
| --- | --- |
| `DB_HOST` | `localhost` |
| `DB_PORT` | `5432` |
| `DB_NAME` | `safeplace` |
| `DB_USER` | `safeplace` |
| `DB_PASSWORD` | `safeplace` |
| `JWT_SECRET` | Sem padrão. Obrigatória, com pelo menos 32 bytes. |

Os testes usam uma chave própria, definida em [config/application.yaml](src/test/resources/config/application.yaml).

Se usar outra instância de PostgreSQL, crie o banco e o usuário e defina essas variáveis antes de iniciar o backend. O Flyway aplica as [migrações](src/main/resources/db/migration/) na inicialização, e o JPA valida o esquema resultante.

## Testar e empacotar

```sh
./mvnw test
./mvnw package
```

A suíte tem dois grupos. Os testes de domínio, casos de uso e controladores rodam sempre, sem banco. Os testes de integração aplicam as migrações Flyway, validam o mapeamento JPA e exercitam a API com o servidor real. Eles precisam de um PostgreSQL e são **ignorados** quando não encontram nenhum, em vez de falhar. Há duas formas de fornecê-lo:

```sh
# 1. Docker disponível: os testes sobem o PostgreSQL sozinhos, via Testcontainers.
./mvnw test

# 2. Sem Docker: aponte para um PostgreSQL já em execução.
./mvnw test -Dsafeplace.test.datasource.url=jdbc:postgresql://localhost:5432/safeplace
```

A forma 1 funciona com o Docker 29, que exige a API 1.44 ou superior, a partir do Testcontainers 1.21.4. Versões anteriores não alcançam o daemon e ignoram os testes de integração.

Use `-Dsafeplace.test.datasource.username` e `-Dsafeplace.test.datasource.password` se as credenciais forem diferentes de `safeplace`. O banco indicado recebe as migrações, e os testes rodam em transações com rollback, sem deixar dados.

Com `SAFEPLACE_TEST_DATASOURCE_EXIGIR=true`, a falta de banco **derruba** a suíte em vez de ignorar os testes de integração. O CI usa essa variável. O piso de cobertura do JaCoCo é de 92% de linhas e 74% de ramos. Sem banco, os testes de integração ficam de fora e a cobertura cai abaixo do piso.

O relatório de cobertura fica em `target/site/jacoco/index.html` e o empacotamento gera `target/backend-0.0.1-SNAPSHOT.jar`.

## Git hooks

Depois de clonar o projeto, rode a partir da raiz:

```sh
./scripts/setup-git-hooks.sh
```

Antes de cada `git push`, o hook roda `./mvnw clean verify` em `backend/` e, onde o Flutter estiver instalado, `flutter analyze` e `flutter test` em `mobile/`. Se a compilação ou os testes falharem, o push é bloqueado. O hook não executa `docker build`.
