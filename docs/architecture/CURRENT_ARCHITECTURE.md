# Current backend architecture

## Target and source layout, 2026-12-03

Six application services own six databases. Gateway and the Node.js Speaking
worker remain separate deployments. Listening and Literacy each have one Spring
application/context/HTTP server. This is not a single backend monolith.

```text
common/                            shared library (no custom service launcher)
ai-core/                           AI ports/adapters
media-core/                        media/alignment library
gateway/                           public edge :8080
services/
  identity-service/                accounts, JWT, OAuth :8083
  platform-service/                shared platform/AI registry :8081
  listening-service/               one pom.xml, one context/server :8084
    src/main/java/.../listening/    Application + controller/service/repository/
                                   entity/dto/config/... (both capabilities)
    src/main/resources/            one application.yaml
  vocabulary-service/              collections, SRS, wordlist :8085
  literacy-service/                one pom.xml, one context/server :8087
    src/main/java/.../literacy/     Application + controller/service/repository/
                                   dto/config/... (both capabilities)
    src/main/resources/            one application.yaml
  speaking-service/                sessions/reports :8086
  speaking-agent/                  separate Node.js/LiveKit worker
```

Both entrypoints use ordinary `SpringApplication.run`. There is no nested
`application/` or `modules/` Maven project, feature-root package hierarchy or
custom `service-runtime` library (including in `common`). Service-local Spring
configuration verifies the bound datasource before exposing repositories and
provides readiness health. Removing launcher machinery does not remove another
JVM or establish RAM savings.

## Service-owned data

| Service | Canonical database | Application schemas |
| --- | --- | --- |
| Identity | `tnenglish_auth` | `dbo` |
| Platform | `tnenglish` | `dbo` |
| Listening | `tnenglish_listening` | `dictation`, `shadowing` |
| Vocabulary | `tnenglish_vocabulary` | `dbo` |
| Literacy | `tnenglish_literacy` | `reading`, `writing` |
| Speaking | `tnenglish_speaking` | `dbo` |

Listening has one Hikari pool, one JPA persistence unit `listening`, one entity
manager factory and one JPA transaction manager. Literacy has one Hikari pool,
one JDBC template and one JDBC transaction manager. Existing module-qualified
bean names are aliases to these same objects, not extra physical resources.
Schema-qualified SQL and JPA table mappings prevent collisions such as
`module_topics` or `audio_quality_reviews`. No default-schema switching occurs
on borrowed connections. Cross-module work in the same service can participate
in one local transaction; this does not prove every business operation uses it.

`SharedPracticeContent` now accesses Dictation and Shadowing schemas in the same
Listening database, rather than hardcoding the two old database names. Existing
media-storage coupling remains. AI registry identities, quotas, cache namespaces,
Rabbit topology and logical module authorization are not combined merely because
the database/pool is shared.

The clean v5 package under `dbchangelog/bootstrap_20261203_v5/` has six DBs,
139 application tables, 1,196 columns and 8,888 allowlisted seed rows. It preserves
catalog content from v4, with the four skill schemas relocated. Accounts,
refresh tokens, payments, attempts, recordings, personal audit and provider
credentials/bindings are not clean-install seed data. Media is supplied separately.
Docker init points to dispatcher189 and read-only fresh-install verifier190.

Existing eight-DB installations are **not upgraded by changing datasource URLs**.
Migration182, metadata verifier191 and schema includes192/193 prepare/copy the two new target databases
without dropping, resetting or updating the four source skill DBs. It requires
explicit instance/backup/quiescence acknowledgement and refuses used targets or
unsupported schema drift. Cutover, grants, secret provisioning, validation and
rollback after new writes require an operator decision. It has not been executed
on any existing owner database in this task. See [bootstrap guidance](../../database-bootstrap/DOCKER.md).

## Contracts retained

Gateway remains the public entry point; public API and WebSocket paths stay the
same. Only internal deployment destinations change:

| Logical route owner | Docker upstream |
| --- | --- |
| Platform/API | `platform-service:8081` |
| Identity/Auth | `identity-service:8083` |
| Dictation, Shadowing | `listening-service:8084` |
| Vocabulary | `vocabulary-service:8085` |
| Reading, Writing | `literacy-service:8087` |
| Speaking | `speaking-service:8086` |

`/internal/**` remains blocked at Gateway. Direct Shadowing8082/Writing8088
listeners are retired. Conflicting class names have capability prefixes in
shared layer packages. Bean overriding stays disabled. Shadowing resolves
trusted Dictation content through a local service call, not loopback HTTP. Endpoint-bound STOMP subscriptions,
client SEND denial, stateless JWT/account-state checks and module-specific AI
ownership remain. Category ownership stays local; there is no required central
taxonomy service. Compatibility Platform APIs/projections remain where needed.
Dictation/Vocabulary remote topic synchronization remains retired.

## Configuration and operational limits

Combined services use service-specific datasource credentials: `LISTENING_DATASOURCE_URL`/`LISTENING_DB_USERNAME`/
`LISTENING_DB_PASSWORD`, or the corresponding `LITERACY_*` variables. Pool maximum
is five per combined service by default, configurable1..32. Legacy module
credentials/URLs are rejected. Ports/addresses use `LISTENING_SERVICE_*` and
`LITERACY_SERVICE_*`. Standard Spring configuration binding applies, but the
actual bound datasource must pass canonical DB and schema-qualified sentinel
checks before repositories are exposed. SQL Server name pinning is no longer
required or performed; the datasource URL selects the target instance. Hibernate DDL must be `none`,
SQL initialization `never`, and bean overriding disabled. These checks do not
verify all permissions, schema versions, backups or data integrity.

No old and new workers may share databases/queues during cutover. Drain writers
and active sessions first. Never use bootstrap/reset, `down -v` or provider replay
to fix startup. Existing secrets/media require separate operator provisioning.
Pollers are enabled normally; `BACKGROUND_WORK_ENABLED=false` disables scheduled
work for controlled startup inspection. Rabbit listeners/auto-declaration and
AI must be disabled separately. An idle DB is not proof all writes are disabled. Shared pools do not imply measured RAM savings. Eight databases on
one SQL instance were not eight SQL Server processes either.

## Evidence and documentation

The final layer-layout source clean-packaged successfully on03/12: Listening152
and Literacy34Java files, all five reactor entries successful. Final-JAR startup
inspection completed at11:49:51Z in separate temporary internal-only containers:
one Tomcat/pool each, Listening JPA unit listening, health200, selected anonymous
protected routes401, runtime-health POST405 and graceful shutdown. The temporary
containers are stopped; existing images were only Java runtimes for mounted new
JARs, not rebuilt or cut over. Old image evidence below remains historical.
See [bounded results](service-consolidation-acceptance.md). No authenticated flow,
browser, queue/STOMP/media/AI or production acceptance is implied.

Existing tests were relocated byte-for-byte under service `src/test` with owner
permission, not adapted to new package imports or executed. All88historical test
and205SQL file hashes were preserved. Package commands skip test compilation/
execution with `-Dmaven.test.skip=true`; future test compilation is unverified.
GitNexus whole-worktree change review remains CRITICAL/incomplete, not clearance.

The owner authorized source/migration/bootstrap work plus Docker image builds
with test compilation/execution skipped, fresh isolated initialization and
startup inspection. No existing DB/container changes, tests, paid AI, browser
login or production cutover are authorized. The new isolated v5 instance was initialized and verified with six DBs,139
application tables,1,196columns and8,888seed rows. All eight production images
(six services, Gateway and worker) built successfully with tests skipped. Startup
completed at2026-12-03T08:10:12Z; Listening/Literacy each reported one Tomcat and
actuator/runtime readiness UP. Read-only inspection at08:29Z confirmed six DBs
ONLINE, the four module schemas, one Java/Tomcat/pool per combined service and
Listening persistence unit `listening`. Listening/Literacy/Vocabulary/Speaking
and Gateway health were200 UP; Identity/Platform anonymous health remained401.
The worker was registered with zero rooms/participants, without inference.
The isolated Gateway is `http://127.0.0.1:19180`; no old traffic was cut over.
The audit preserved58 prior container identities/images/start times/states,
88 test-file hashes and historical SQL bytes at the observation timestamp.
These are bounded observations, not business, recovery or production acceptance.
Detailed bounded observations and exclusions are recorded in
[acceptance boundaries](service-consolidation-acceptance.md).

The [2026-12-02 startup receipt](all-services-isolated-startup-20261202.md) proves
only its dated eight-DB v4 architecture. It does not prove six-DB startup,
used-data migration, business/security/recovery acceptance or production safety.
Private evidence/checkpoints are retained outside Git, never publish env,
Docker inspections, JWTs, credentials or source archives.

Retained architecture documents are this overview,
[single-context details](single-context-structure.md),
[consolidation plan](service-consolidation-plan.md),
[acceptance boundaries](service-consolidation-acceptance.md) and the dated
[startup receipt](all-services-isolated-startup-20261202.md). Root
[DEV-SETUP.md](../../DEV-SETUP.md) contains launch guidance. The old `scripts/`
helpers were removed by the owner's earlier cleanup; historical commands using
them are not current runnable instructions.
