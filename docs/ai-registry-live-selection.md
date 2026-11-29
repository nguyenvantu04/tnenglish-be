# AI connection selection without per-change restarts

## Source implementation

- API owns registry tables and encryption. Consumers use the direct owner URL, not the gateway.
- Internal resolve and telemetry endpoints authenticate independent module tokens; a token cannot read another module's tasks.
- Owner transport permits HTTPS or loopback HTTP; Docker local opts into one exact owner origin through `app.ai-registry.owner-trusted-http-origin`. Redirects stay disabled, with bounded connect/read timeouts and no-store responses.
- Request, scheduled and Rabbit invocations have operation scopes. Each scope resolves one coherent module snapshot; no process-lifetime provider cache is used for execution.
- Persisted Speaking connection IDs are restored for session work, including teacher reports and objective evaluation. Empty IDs keep module configuration rather than selecting a new shared connection.
- Writing records a connection ID when reserving an evaluation. The worker restores that ID both when claiming and on its executor thread; the existing configuration fingerprint remains checked.
- Telemetry from consumers goes through the owner API rather than writing registry tables directly. A heartbeat describes recently observed selection, not proof every in-flight operation uses the same version.
- Registry integration remains opt-in. This change does not enable any provider or business feature.

## One-time rollout required

The running services do not receive Java changes automatically. Before enabling this implementation, apply `dbchangelog/135_pin_writing_ai_connection.sql` with the normal backup/change approval process, then deploy compatible API and consumer binaries/configuration together. On 2026-11-30 migration 135 was applied to the Windows local Writing DB after the COPY_ONLY/CHECKSUM backup and RESTORE VERIFYONLY in migration 136. This does not migrate the separate Docker SQL volume. The unused ADMIN_TEST Speaking READY session was cancelled through the supported UI with owner approval; the following drain inspection showed no active jobs.

Keep registry disabled until the owner endpoint and each consumer token/URL are configured. Drain active work before the initial upgrade. Subsequent admin binding changes do not require service restarts.

Outside the explicitly trusted local Docker bridge, use an HTTPS owner URL and restrict the owner port at the network boundary. The public gateway already blocks internal routes. Do not publish configuration/JARs/images containing inline keys or tokens. No credentials are included in this document. See `DOCKER_GUIDE.md` for Docker packaging, owner DNS, separate SQL volumes and local-only networking.

## Limits and verification

The first authorized Maven package of seven services plus shared libraries completed successfully (task `bc15f85c4`, JDK 21, test compilation/execution skipped). The fresh package after Docker transport changes also completed successfully: task `bbca9dfbb`, all nine Java applications plus three shared libraries, JDK 21, 29.075 seconds, test compilation/execution skipped. No Docker image build or container rollout has been performed by this update. No lint or unit/integration/e2e tests were run. Java LSP did not confirm compilation. Browser inspection covered opening the admin assignment confirmation and cancelling it without saving a binding or making an AI call, and cancelling the unused Speaking ADMIN_TEST session. This is not live validation of the new backend.

Unassigned/legacy module configurations are not immutable registry versions; their historical values cannot be reconstructed if separately edited. Existing Speaking safeguards still reject model changes. Preserve module settings during active sessions. Old Writing rows without a connection ID keep the legacy path and existing fingerprint safeguards; they may fail closed if their old configuration cannot be reproduced.

Owner unavailability fails closed for shared configuration: no automatic provider fallback and no automatic replay of chargeable work. Existing streams already connected to a provider are not migrated. A new request or reconnection that needs the owner may fail while it is unavailable.
