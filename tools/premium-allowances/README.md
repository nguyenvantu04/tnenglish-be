# Premium allowance regression

Owner explicitly requested tests for this change; this opt-in runner does not change the repository's default no-test preference.

## Approved policy

Speaking uses seconds: Premium 3600/day. Writing 15, Reading explanations 90, Context Reading 15 and AI word lookup 60 operations/day. Free inherits unchanged module baselines. Prices, timezones, safety/provider/global caps, individual bonuses and consumption are unchanged.

## Isolated verification

Requirements: Docker, an existing SQL Server 2022 image, JDK 21+ and extracted runtime dependencies. The runner compiles the current `AiAllowanceService` and `PlanCatalogService` source with Java 21 compatibility. Identity renewal is exercised using the deployed Identity classes and an in-memory repository, not a real account.

For this verification, the deployed Platform/Identity JARs were copied locally (read-only Docker copy) and extracted into ignored `.local/premium-runtime/` and `.local/premium-identity/`. No dependencies or runtime archives are committed. Provide compatible dependency/class directories there before rerunning.

Set `JAVA_HOME`, `RUN_DISPOSABLE_SQL_TESTS=YES`, then run `node tools/premium-allowances/run-regression.cjs` from the backend root.

The runner creates **only** `tnenglish-premium-policy-test` with hostname `premium-policy-test`, no persistent volume, bound to localhost port 11434, a random password, 3 GiB RAM and 2 CPUs. It refuses to adopt an existing container. It removes only the container it created, including on failure.

The startup probe requires master/tempdb/model/msdb ONLINE and a successful temporary-table write/read in three consecutive sessions. A successful login or `SELECT 1` alone is not treated as SQL readiness.

Coverage:
- Fresh v6 fixture; actual source policy decisions and published catalog before/after migration.
- Exact five Premium values, unchanged Free values, prices, durations and feature timezones.
- Upgrade/downgrade, retained consumption, over-Free exhaustion, bonuses, block and cap.
- Active renewal/expired reactivation add calendar duration without clearing usage.
- Actual COPY_ONLY/CHECKSUM backup plus VERIFYONLY on the test instance; instance/backup guards, migration replay, administrator revision conflicts and policy-only rollback.
- Fresh v7 schema/catalog bootstrap, verification and safe repeated initialization; refusal to overwrite a v6 DB.

All synthetic SQL statements are kept in `dbchangelog/`; the fixture has a hard guard against execution on the serving SQL instance. No AI provider, payment, grant endpoint or real account mutation is used. This is focused regression coverage, **not the complete backend test suite**.

## Verification evidence

The final isolated run completed with exit 0: 72 backend assertions, verified backup, migration replay/guards, administrator conflict rejection, policy-only rollback with usage preserved, and fresh v7 bootstrap/verifier/repeated initialization across all six canonical databases. The test container was removed. Earlier resource-limit and SQL startup-readiness failures were fixed in the runner before this final successful run.

## Deployment boundaries

Existing databases use migration 214 after verified backup 225 and preflight 213, then read-only verifier 226. Do not run clean bootstrap 221/222 on a serving DB. Scripts require the explicitly observed `ExpectedServer`. Rollback 223 requires separate approval and refuses to overwrite later administrator changes. Runtime policy/catalog readers do not cache these rows, so no service/tunnel restart is needed.

Fresh installation uses `docker/sqlserver/init-databases.sql` → dispatcher 221 → immutable `bootstrap_20261205_v7/` snapshots and SHA-256 manifest. Existing v6 installations remain upgrade-managed; never reset them to make clean bootstrap pass.
