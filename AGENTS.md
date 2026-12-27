# AGENTS.md

Guidance for AI coding agents working in this repository. Humans should read [README.md](README.md) and [CONTRIBUTING.md](CONTRIBUTING.md).

## Project

{{APP_NAME_PASCAL}} is a Java 21, Spring Boot 4, Maven multi-module application using hexagonal architecture (ports and adapters).

Detailed context lives in `.kiro/steering/` and applies to every agent, not only Kiro:

- `product.md`: what the application is and its current state
- `structure.md`: modules, package convention, key patterns
- `tech.md`: tech stack and commands
- `testing.md`: test style and conventions
- `outcome.md`: `Outcome<T>` result type and `Validator` usage

Read the relevant file before making changes in that area.

## Commands

```bash
./mvnw clean verify                    # build and run all tests (what CI runs)
./mvnw clean install -DskipTests       # build without tests
./mvnw clean install -pl <module> -am  # build one module and its dependencies
docker compose up postgres -d          # local database, if the db module is present
./mvnw spring-boot:run -pl application # run the app
```

Run `./mvnw clean verify` before reporting a task as done.

## Architecture rules

- Dependencies point inward: adapters (`api`, `db`, `ui`, `filestore`, `ai`, `worker`) depend on `usecase` and `domain`. Never the reverse.
- `domain` and `usecase` modules are pure Java. Do not add Spring dependencies to them. The only exception is the Jakarta Transaction API in `usecase`.
- Ports (interfaces) live in `domain`. Adapters implement them.
- ArchUnit tests in `application` enforce these rules. Do not weaken or delete a rule to make a build pass. Fix the dependency instead.
- Package convention: `{{BASE_PACKAGE}}.{bounded-context}.{layer}`.
- Classes ending in `UseCase` are registered as Spring beans automatically.
- Use records for value objects and sealed interfaces for algebraic types.
- Return expected failures (such as validation) as `Outcome<T>`, not exceptions. See `.kiro/steering/outcome.md`.
- Return errors as RFC 7807 `ProblemDetail` through `GlobalExceptionHandler`.

## Conventions

- Tests: JUnit 5, AssertJ (no `assertEquals`/`assertTrue`), Mockito, Instancio. Name them `givenX_whenY_thenZ` with a matching `@DisplayName("GIVEN ... WHEN ... THEN ...")`. Put reusable builders in a `testdata` subpackage. See `.kiro/steering/testing.md`.
- Database changes: add a new Flyway migration in the db module under `src/main/resources/db/migration/`. Never edit a migration that has already been committed.
- REST API: change the OpenAPI spec first. Controllers are generated from it.
- Commits: [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`). `feat!:` marks a breaking change.
- Use Lombok for boilerplate, consistent with existing code.

## Boundaries

- Do not commit secrets, API keys, or `.env` files. Configure them through environment variables.
- Do not edit `.github/workflows/` or `pom.xml` dependency versions unless the task requires it. Renovate manages dependency updates.
- Do not create git tags. Tags trigger deployment.
- Keep changes scoped to the task. Do not refactor unrelated code.
