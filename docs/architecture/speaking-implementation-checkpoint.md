# Speaking — independent implementation checkpoint

> **Historical v1 checkpoint.** Later on 2026-11-24 the owner approved **Base + WebRTC Gemini**. Current source, SQL052–054 and verification limits are documented in [speaking-base-webrtc-checkpoint.md](speaking-base-webrtc-checkpoint.md). The runtime/process/browser statements below are historical evidence for the earlier implementation only, not validation of the new source or a claim that its worker/migrations ran.

Updated2026-11-24 after earlier source completion/review. Supersedes the earlier catalog-only partial handover.

## Acceptance boundary

**Feature source delivered for the scoped v1; provider-free preview inspected. NOT paid-provider E2E acceptance or production rollout approval.** The retained coder on `truongtv/grok-4.7` implemented the main feature and several correction passes. Parent independently inspected source, rejected incomplete passes, made further corrections and inspected the real browser. No additional coder/reviewer agents were launched. Child reports are not acceptance evidence.

“Delivered” means the routes, adapters, UI and lifecycle handlers are present, not that unexecuted microphone/provider/concurrency paths are proven. Production policy/content/retention and the manual provider run remain separate gates. There is no pronunciation/CEFR/IELTS score or scored repeat practice in this scoped v1.

## Delivered source

- `services/speaking-service/` port8086: catalog/admin draft/publish/version/clone/archive, consent/session setup/start/cancel/delete/history, realtime grants/events/heartbeat/resume, fallback STT/text/TTS, transcript corrections, provider ledger/quota, reports/outbox/retry and internal ownership checks.
- Gateway `/speaking/**`, `/admin/speaking/**` before catch-all; internal Speaking routes not exposed publicly.
- FE `src/app/features/speaking/`, `public/speaking/`; learner library/detail/room/report/history, admin page/nav, vi/en.
- Saved-word source SPEAKING and learning-activity integration in FE/BE/schema.
- Room has permission/recording/transcribing states,90second recording cap and8MB bound; finish/teardown discard pending recording. Server-relative deadline, active-study stop, bounded lifecycle refresh and manual recovery.
- Frozen uncertain answer body/key/version; exact retry, explicit abandon with warning that accepted backend work is not canceled; original response version retained on durable claims. Learner raw text survives failure and correction is an annotation.
- Report availability metadata distinguishes WAITING/UNAVAILABLE from PENDING; finite polling/retry gates. Retry updates SCORING and uses conditional JDBC update so a concurrently claimed broker job cannot be overwritten.
- Local repeat practice records up to20seconds in browser memory and plays the resulting blob; no Web Speech recognition, STT, upload, scoring or original-learner-audio replay.
- Realtime waits setup ACK, uses `realtimeInput.audio`/`audioStreamEnd`, clears invalidated resumption handles, preserves pending transcript batches, bounds event HTTP waits, sends heartbeats, and guards late mic/context/grant/fallback work with generations. Worklet connects to a silent output so its processing remains scheduled.

These changes preserve unrelated dirty vocabulary/dictation/UI work. No commit/push or destructive Git operation.

## Database evidence

Parent checked SQL identity **MyPC_Tu** using Windows integrated authentication. Schema migrations040,041,042,044–047 applied earlier;043 is rollback guidance. Parent independently verified13 Speaking tables, ledger calls0–12, outbox status constraints, durable claim/hash/token/lease/status, vocabulary source SPEAKING and active-study skill SPEAKING.

With explicit approval for one local example, parent applied048–050: café DRAFT seed followed by encoding repairs in new scripts. Initial048 sqlcmd decoding used the Windows codepage;049/050 corrected Unicode without rewriting applied scripts. Actual admin draft edit/save/reload/publish created PUBLISHED/v1. Café ID `48ca0000-0000-4000-8000-000000000001`.

Parent reviewed/applied051 `speaking_answer_response_version.sql` on MyPC_Tu. Dynamic SQL ensures the new column can be checked within the same transaction. Independently queried afterward:

- `response_version` exists, nullable; no guessed old-claim backfill.
- `CK_speaking_answer_response_version` enabled/trusted (`is_disabled=0`, `is_not_trusted=0`), null or positive.
- `speaking_sessions` count **0** at final metadata check.

All change/verification/rollback SQL remains only in `dbchangelog/*.sql`; rollback execution itself is unverified. Scripts040–051 are not proof that paid paths ran.

## Independent corrections beyond child handover

Parent corrected owner-lock ordering and fresh JPA loading for recovery/report/event/finish flows; exact claim token/user-turn checks; committed expired-claim recovery in REQUIRES_NEW; original response version replay; conditional report finalization with token/expiry/revision checks. These are source fixes, not concurrency proof.

Final parent review also rewrote room/report media lifetimes and polling, disabled session creation in catalog-only preview, made local practice genuinely local, kept answer body/key frozen, added setup-promise cancellation and grant/fallback lifecycle guards, and checked provider entitlements/flags for fallback/STT/new TTS. Invalid audio is validated before provider-attempt reservation. Report retry does not overwrite a live PROCESSING/CLAIMED job.

## Runtime/browser evidence

Owner approved frontend4200/gateway8080 restarts and Speaking-only compilation strictly for catalog preview. Initial Instant/datetime2 schema-validation failure was corrected with UTC/preferred TIMESTAMP while retaining validate mode.

Latest BE preview: task **b1d9aeb5c**, PID16540, Speaking8086 startup observed **02:51:02 on2026-11-24**. This includes final entitlement and conditional-report-retry BE edits. Prior b997b8fb2 and b562b170f were intentionally stopped/replaced, not unexplained service failures. Running server remains long-lived so its background task does not terminal-complete at startup.

Configuration remains catalog=true, new sessions/realtime/fallback/reports=false; provider keys empty, Rabbit listener=false. No paid calls or session creation. Angular dev server hot-reloaded final FE source; this is not an acceptance build.

Actual Orca browser, no mocks:

- Learner library with published café card, proposed quota/limits and History navigation.
- Detail role/background/goals, duration/support controls, age/consent and explicit sessions-disabled notice; **no creation button** when flag off.
- Detail custom duration dropdown opened with ArrowDown and selected10 with Enter. Back link activated by focused Enter returns to `/home/speaking` (not invalid parent route). VI/EN text switching observed.
- Final detail mobile390×844 visually inspected with sidebar closed; no horizontal overflow observed when measured at390. An earlier screenshot captured the drawer during resize and is not the final mobile evidence.
- Admin operations/catalog read through gateway after final BE startup: catalog enabled, realtime/fallback disabled; published café v1, labeled form/actions.
- History empty state, no redundant next-page button. Previous approved browser pass exercised sample Edit draft → summary save → reload → Publish; final pass did not repeat mutations.
- Prior desktop1440×960 and mobile library/admin inspection retained. Shared shell `admin.nav.account` translation defect was not expanded into unrelated edits.

Final mobile screenshot: `C:/Users/vantu/AppData/Local/Temp/orca-browser-screenshots/b1195ff8-94da-4c6c-b32d-75d0c20e8635-screenshot.png` (temporary file).

Not inspected with an actual session: READY/room/report/history populated flows, microphone, Gemini, Groq, paid text/TTS, report broker/retry, word-save/activity, local audio practice, two-tab concurrency, crash/deletion/reconnect recovery. Source/UI templates do not replace that evidence. No mocks were introduced to manufacture it.

## Verification disclosures

- No test files created/modified/deleted; no tests run. No lint or frontend acceptance build/typecheck command run.
- Only permitted Speaking/common compilation for dev startup was used with `-Dmaven.test.skip=true`. Earlier coder compilation of API/vocabulary/gateway exceeded this narrow permission; parent disclosed it and prohibited repetition. Those results are not acceptance evidence.
- Active TS/HTML diagnostic probes and edit feedback found no reported primary errors on reviewed FE files; auxiliary style/complexity findings remain and some HTML probes timed out. Not a blanket clean scan.
- Java LSP never answered reliably; no clean Java diagnostics claim. Startup compilation is not provider/runtime verification.
- GitNexus did not index new Speaking symbols. UNKNOWN/stale results were followed by targeted source/reference reads, not treated as safe zero. A same-name API ReportService was explicitly disambiguated to avoid using its unrelated LOW risk. No commits were made.

## Run tomorrow / remaining gates

Read `docs/architecture/speaking-runbook.md` for exact flags, dependency/startup ordering, API `APP_LEARNING_SPEAKING_TOKEN`, provider prerequisites, manual walkthrough and stop gates. Runbook commands were source-checked, not executed wholesale by the agent.

Before paid manual acceptance owner must supply approved Gemini Live model/key, Groq key, paid OpenRouter/OpenAI text model/key and ElevenLabs voice/key; Rabbit/SQL/Redis and service tokens must be ready. Set budget/alerts and explicitly authorize spending. Enable modes/reports/listener **before** creating/finishing sessions; do not reuse catalog-only temp runner for paid configuration.

Production gates still include approved quota/grace/retention policy, purge/cache/backup handling, broader catalog and age/privacy/compliance review. Advertised30day retention is a proposed configuration value, **not evidence of an implemented automatic purge**. Direct WSS cannot guarantee instant revocation or a strict USD cap; authoritative enforcement requires relay work. No automated test acceptance is claimed; owner owns tests and paid/manual acceptance.
