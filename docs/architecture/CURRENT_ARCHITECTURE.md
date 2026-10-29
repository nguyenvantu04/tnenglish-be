# Current BE architecture

The backend is a Spring Boot multi-module monorepo (`be-tnenglish/`) with
five independently runnable applications:

```text
be-tnenglish/
├── common/                    shared technical library (JWT, security, WS, errors)
├── gateway/                   public edge, port 8080
├── services/
│   ├── api/                   core REST API, port 8081
│   ├── shadowing-service/     pronunciation practice, port 8082
│   ├── auth-service/          identity / OAuth2 / users, port 8083
│   └── dictation-service/     dictation REST + media worker, port 8084
├── docs/
├── dbchangelog/
├── pom.xml
├── mvnw
└── mvnw.cmd
```

## Request routing

The gateway owns public port `8080` so the frontend base URL stays unchanged.
It forwards HTTP and the WebSocket endpoints to the service that owns each
domain.

```text
Frontend :4200
    |
    v
Gateway :8080
    ├── /auth/**, /oauth2/**, /users/**, /admin/users/** .... auth-service :8083
    ├── /dictation-lessons/**, /admin/dictation-lessons/**, /ws
    │                                                        dictation-service :8084
    ├── /shadowing/**, /ws-shadow/** ........................ shadowing-service :8082
    └── /** (vocabulary, premium, categories, activity, admin) api :8081
```

Services never call each other through the gateway; they use direct internal
REST calls (`api → auth` with `X-Internal-Token`, `shadowing → dictation`) and
RabbitMQ for asynchronous jobs.

## Database ownership

Each service owns its database. There are no cross-database foreign keys;
identifiers are plain references.

| Service | Database | Notes |
| --- | --- | --- |
| `api` | `tnenglish` | vocabulary, categories, premium, activity, uploads |
| `auth-service` | `tnenglish_auth` | users, refresh tokens (dbchangelog 011) |
| `dictation-service` | `tnenglish_dictation` | lessons, sentences, results (dbchangelog 012/013) |
| `shadowing-service` | `tnenglish_shadowing` | `shadowing_attempts` (dbchangelog 017) |
| `gateway` | — | no datasource, routing only |

Old tables left in `tnenglish` are kept as `zz_migrated_*_backup` for
comparison/rollback.

## api service

`services/api` is the compatibility boundary. It keeps the remaining
application-facing domains (vocabulary, learning progress, premium payments,
administration, uploads, WebSocket) and does not own users or dictation data
anymore. It enriches user-facing responses with calls to auth-service.

## Working agreements

- Do not share JPA entities between services.
- Share only versioned integration contracts and the `common` technical library.
- A service owns its entities, repositories, migrations, and business rules.
- Cross-service references use identifiers, REST contracts, or messages.
- Every schema change goes into `dbchangelog/` as a new numbered `.sql` file.
