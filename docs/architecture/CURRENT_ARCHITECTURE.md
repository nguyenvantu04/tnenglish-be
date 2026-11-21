# Current BE architecture

The backend is a Spring Boot multi-module monorepo (`be-tnenglish/`) with
six independently runnable applications:

```text
be-tnenglish/
├── common/                    shared technical library (JWT, security, WS, errors)
├── gateway/                   public edge, port 8080
├── services/
│   ├── api/                   core REST API, port 8081
│   ├── shadowing-service/     pronunciation practice, port 8082
│   ├── auth-service/          identity / OAuth2 / users, port 8083
│   ├── dictation-service/     dictation REST + media worker, port 8084
│   └── vocabulary-service/    vocabulary catalog, sessions, SRS, wordlist, port 8085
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
    ├── /vocabulary, /vocabulary/** ......................... vocabulary-service :8085
    ├── /internal, /internal/** ............................. blocked (404)
    └── /** (premium, legacy categories, topics, activity) .. api :8081
```

Services never call each other through the gateway; they use direct internal
REST calls (`api → auth` with `X-Internal-Token`, `shadowing → dictation`) and
RabbitMQ for asynchronous jobs.

## Database ownership

Each service owns its database. There are no cross-database foreign keys;
identifiers are plain references.

| Service | Database | Notes |
| --- | --- | --- |
| `api` | `tnenglish` | canonical shared topics, legacy listening categories, premium, activity, uploads |
| `vocabulary-service` | `tnenglish_vocabulary` | collections, units, words, sessions, SRS, saved words, local topic projection and collection/topic links |
| `auth-service` | `tnenglish_auth` | users, refresh tokens (dbchangelog 011) |
| `dictation-service` | `tnenglish_dictation` | lessons, sentences, results (dbchangelog 012/013) |
| `shadowing-service` | `tnenglish_shadowing` | `shadowing_attempts` (dbchangelog 017) |
| `gateway` | — | no datasource, routing only |

Old tables left in `tnenglish` are kept as `zz_migrated_*_backup` for
comparison/rollback.

## api service

`services/api` is the compatibility boundary. It keeps the remaining
application-facing domains (canonical topics, legacy listening groups, premium
payments, activity, administration and uploads). Vocabulary and learning progress
are owned by vocabulary-service, users by auth-service, and dictation by
dictation-service. Remaining API responses may be enriched through auth-service.

## Shared topics and vocabulary browsing

The curriculum stays **Collection → Unit → Word**. Legacy vocabulary categories
remain book/series groupings; they are not automatically matched to API categories
or shared topics by ID, name or slug. Topic, level and book are independent filters.

API owns the canonical topic identity, stable slug, active/retired lifecycle and
revision. Vocabulary and dictation own local projections plus their own content
associations. Versioned HTTP snapshots run in the background and can be requested
by an administrator. Failed synchronization retains the last good projection.
New topic assignments validate active IDs against the owner; preserved retired
links remain valid. Topic updates never rebuild dictation sentences or media.
Internal owner endpoints require a service token and are blocked at the gateway.

Public metadata is read locally at `/vocabulary/topics` and
`/dictation-lessons/topics`, limited to topics linked to published content.
Vocabulary catalog accepts additive `topicId` and `level` parameters alongside
legacy `categoryId`/`categorySlug`; omitted parameters preserve existing behavior.
The learner UI uses query `topic`, `level` and legacy `category`, and links each
nonempty unit to its existing study setup. Browsing does not create sessions or
invent collection-specific progress. SRS and Wordlist remain separate domains.

## Working agreements

- Do not share JPA entities between services.
- Share only versioned integration contracts and the `common` technical library.
- A service owns its entities, repositories, migrations, and business rules.
- Cross-service references use identifiers, REST contracts, or messages.
- Every schema change goes into `dbchangelog/` as a new numbered `.sql` file.
