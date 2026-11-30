# Project Instructions

These rules apply to all work in this repository.

## Owner verification preference (2026-11-20)

Do not create, generate, modify, or delete test files, and do not run unit, integration, e2e, or other tests. The owner writes and runs tests. Agent verification is browser UI inspection only (layout, responsive behavior, navigation, real interactions, keyboard focus); do not run additional lint/build acceptance commands unless explicitly requested. A dev server for viewing UI is allowed. Preserve existing tests, report inspection limitations honestly, and apply this preference in future sessions unless the owner explicitly changes it.

## Core Behavior

When answering questions about the existing codebase:

1. Inspect the real project code before answering.
2. Prefer GitNexus graph intelligence over broad manual search.
3. Do not guess implementation details from filenames, conventions, or memory.
4. Read only the relevant source files after GitNexus identifies the likely symbols/files.
5. Keep changes minimal and consistent with the existing project style.

## DB Change Policy (QUY TẮC BẮT BUỘC VỀ THAY ĐỔI CƠ SỞ DỮ LIỆU)

**MỌI THAY ĐỔI SCHEMA HOẶC DỮ LIỆU CSDL ĐỀU PHẢI VIẾT VÀO FILE `.sql` TƯƠNG ỨNG TRONG THƯ MỤC `dbchangelog/`, TUYỆT ĐỐI KHÔNG VIẾT VÀO FILE `.md`.**

1. **Vị trí lưu trữ:**
   - Mọi script SQL phải nằm trong thư mục: `be-tnenglish/dbchangelog/` (hoặc `dbchangelog/`).
   - Mỗi thay đổi tạo một file `.sql` riêng biệt. Định dạng đặt tên:
     `<số_hoặc_CHG>_<mô_tả_ngắn>.sql` (Ví dụ: `001_fix_dictation_lessons_titles.sql`, `003_hard_delete_drop_revoked_at_and_add_fk_indexes.sql`,...).

2. **Quy định cấm:**
   - **CẤM TUYỆT ĐỐI** ghi script SQL hoặc nhật ký thay đổi CSDL vào `docs/db-changelog.md` hay bất kỳ file `.md` nào khác.
   - Không được ghi đè hoặc sửa đổi các file changelog `.sql` đã hoàn tất từ trước. Luôn tạo file `.sql` mới với số thứ tự tăng dần.

3. **Yêu cầu bắt buộc trong mỗi file `.sql`:**
   - **Comment chi tiết:** Mỗi khối lệnh/câu lệnh phải có comment tiếng Việt giải thích rõ mục đích, lý do, bảng/cột bị tác động.
   - **Transact-SQL thực thi an toàn:** Kiểm tra tồn tại (`IF OBJECT_ID`, `IF COL_LENGTH`, `IF NOT EXISTS`), dùng transaction (`BEGIN TRAN ... COMMIT TRAN`) cho các thay đổi quan trọng.
   - **Script xác minh (Verification Queries):** Chứa các câu lệnh SELECT kiểm tra lại cấu trúc hoặc dữ liệu ngay sau khi chạy.
   - **Kịch bản Rollback:** Có đầy đủ script SQL hoặc hướng dẫn rollback chi tiết khi cần hoàn tác.
   - Đánh dấu `BREAKING` nếu thay đổi phá vỡ tương thích (như DROP COLUMN, RENAME COLUMN).

4. **Quy trình thực thi:**
   `Sao lưu pre-image (nếu cần) → Áp dụng thay đổi → Xác minh kết quả → Tạo/hoàn thiện file .sql tương ứng`.
   Nhiệm vụ KHÔNG được xem là hoàn tất nếu file `.sql` tương ứng chưa tồn tại trong `dbchangelog/`.

## Docker Bootstrap Sync — yêu cầu chủ dự án (2026-11-30)

- Mọi thay đổi schema hoặc dữ liệu nền/catalog bài học phải đồng bộ bộ khởi tạo DB mới trong **cùng lần thay đổi**; không chỉ sửa DB local hoặc migration.
- Điểm vào: `docker/sqlserver/init-databases.sql` → dispatcher SQL hiện hành trong `dbchangelog/` → snapshot schema/catalog đủ 8 DB + manifest. Cập nhật đường dẫn/hash và tài liệu khi chuyển snapshot.
- Không sửa migration/snapshot SQL đã áp dụng hoặc phát hành. Tạo file có số mới và thư mục snapshot có version mới; dispatcher/init là con trỏ hiện hành được cập nhật.
- Bootstrap chỉ cho DB mới/rỗng hoặc nhận diện READY đúng gói. DB đang dùng phải có migration tăng dần; không DROP/reset/restore hoặc tự ghi đè để bootstrap chạy được.
- Giữ schema bảng tài khoản/lịch sử nhưng không seed tài khoản thật, hash mật khẩu, refresh token, thanh toán, bài làm/ghi âm cá nhân, audit người dùng hoặc secret/provider connection/binding. Chỉ seed allowlist catalog và dữ liệu nền sạch.
- Không hồi sinh nội dung đã xóa bằng snapshot cũ. Media cần manifest/quyền tái sử dụng và cấp riêng; không giả định có URL trong DB là đã có file.
- Khi bàn giao phân biệt kiểm tra tĩnh/hash với thực thi bootstrap trên SQL Server mới. Không tự chạy test/build hoặc bootstrap vào DB đang dùng để nghiệm thu.

## GitNexus Usage Policy

GitNexus is the default code-intelligence tool for this repository.

For repository-specific questions, use GitNexus before answering whenever the question involves:

* callers or usages;
* dependencies;
* imports;
* execution flow;
* API flow;
* symbol relationships;
* blast radius;
* architecture;
* debugging an existing flow;
* locating where a feature is implemented.

Use:

* Named symbol → `context({name: "symbolName"})`
* Concept / feature / flow → `query({search_query: "concept"})`
* Change impact / callers → `impact({target: "symbolName", direction: "upstream"})`

Prefer GitNexus MCP when available.

Use GitNexus CLI only when MCP is unavailable, fails, or cannot perform the required operation.

Do not use CLI merely because it is more convenient.

## Search Policy

**MUST use GitNexus graph tools BEFORE text/grep search when investigating existing project code.**

Do not start with:

* grep;
* ripgrep;
* Find in Files;
* broad manual file scanning;

when GitNexus can answer the relationship or execution-flow question.

Text search is a fallback and is appropriate when:

* GitNexus returns no useful result;
* GitNexus returns `risk: UNKNOWN`;
* searching string literals;
* searching endpoint URLs;
* searching annotations;
* searching configuration values;
* searching SQL fragments;
* searching comments;
* searching dynamically referenced values that are not represented reliably in the graph.

**Do NOT perform text search first and then use GitNexus merely to confirm the result.**

**Do NOT substitute raw text search for graph analysis when GitNexus can answer the question.**

## Existing-Code Questions

For questions such as:

* "Where is this API called?"
* "Who calls this method?"
* "Where is this field used?"
* "How does this flow work?"
* "Why does this fail?"
* "What depends on this class?"
* "What happens if this changes?"

use GitNexus first.

Do not answer repository-specific questions purely from memory or assumptions when GitNexus is available.

## Editing Policy

Before modifying an existing function, class, method, or significant symbol:

1. Identify the primary symbol being changed.

2. Run:

   `impact({target: "symbolName", direction: "upstream"})`

3. Review:

   * callers;
   * affected processes;
   * risk;
   * unresolved relationships.

4. Only then edit the code.

**Do not skip impact analysis because the change looks small, obvious, or local.**

Before invoking an editing tool on existing code, impact analysis for the primary symbol must already have been performed during the current task.

### Risk Handling

If impact reports:

* `LOW` → continue normally.
* `MEDIUM` → review affected callers before editing.
* `HIGH` → warn about the impact before editing.
* `CRITICAL` → warn clearly before editing.
* `UNKNOWN` → treat as unresolved.

For `risk: UNKNOWN`:

1. Do not treat an empty caller list as evidence that the symbol is unused.
2. Confirm with text search.
3. Check for:

   * dynamic dispatch;
   * plain-object property access;
   * reflection;
   * configuration-driven references;
   * cross-language calls;
   * string-based references.

Do not delete or materially alter a symbol based only on an unresolved graph result.

Never use `riskSharedAxes` to dismiss a `HIGH` or `CRITICAL` result.

## Refactoring Policy

Never rename symbols using find-and-replace.

Use GitNexus `rename` when available so the call graph and references are respected.

For rename / extract / split / major refactor:

1. Run `context`.
2. Run `impact`.
3. Perform the refactor.
4. Run `detect_changes`.
5. Review affected callers and execution processes.

## Change Validation

Before committing code changes, run:

`detect_changes({scope: "all"})`

For regression review against `main`:

`detect_changes({scope: "compare", base_ref: "main"})`

CLI fallback:

`node .gitnexus/run.cjs detect-changes --scope all --repo .`

or:

`node .gitnexus/run.cjs detect-changes --scope compare --base-ref "main" --repo .`

If the result contains:

* `partial: true`;
* `truncated: true`;

the analysis is incomplete.

Do not interpret a zero-result incomplete analysis as proof that nothing is affected.

Re-run when possible or clearly report the limitation.

## Security Review

For security-sensitive code review, use:

`explain({target: "fileOrSymbol"})`

when PDG analysis is available.

PDG requires:

`analyze --pdg`

## Never Do

* NEVER edit an existing function, class, or method before impact analysis.
* NEVER treat `risk: UNKNOWN` as safe.
* NEVER ignore `HIGH` or `CRITICAL` risk warnings.
* NEVER use grep as the first tool for code relationships or execution flow.
* NEVER rename symbols using find-and-replace.
* NEVER commit before graph change analysis.
* NEVER answer repository-specific code-flow questions from assumptions when GitNexus can inspect the project.

---

<!-- gitnexus:start -->
# GitNexus — Code Intelligence

This project is indexed by GitNexus as **tnenglish-be** (2836 symbols, 6559 relationships, 238 execution flows).

> Index stale? Run `node .gitnexus/run.cjs analyze --index-only` from the project root — it auto-selects an available runner. No `.gitnexus/run.cjs` yet? Bootstrap with `npx`, `bunx`, or `pnpm dlx` — e.g. `bunx gitnexus@latest analyze` (npm 11 npx crash; #1939).

## Always Do

- **MUST run impact before editing.** Use `impact({target: "symbolName", direction: "upstream"})` or `node .gitnexus/run.cjs impact "symbolName" --direction upstream --repo .`; report callers, processes, and risk. Never substitute grep for graph analysis.
- **MUST analyze graph changes before committing.** Use `detect_changes({scope: "all"})` (MCP) or `node .gitnexus/run.cjs detect-changes --scope all --repo .` (CLI fallback). `partial: true` or `truncated: true` is not a clean check — a zero means unseen, not unaffected; re-run it. For regression review: `detect_changes({scope: "compare", base_ref: "main"})` or `node .gitnexus/run.cjs detect-changes --scope compare --base-ref "main" --repo .`.
- MUST warn on HIGH/CRITICAL `risk` pre-edit; never use `riskSharedAxes` to waive a HIGH/CRITICAL `risk` warning. Compare File/symbol: MCP File omits axes; Graph-RAG expands File.
- **MUST treat `risk: UNKNOWN` as unresolved, not as low.** An empty caller set is not evidence the symbol is unused — it can also mean the callers are not resolvable by the index (plain-object property access, dynamic dispatch, cross-language calls). `impact` pairs `UNKNOWN` with a `riskNote` saying so. Confirm with a text search before treating the symbol as safe to change or delete; do not proceed on the strength of a zero.
- **MUST use `query({search_query: "concept"})` for concepts/flows, `context({name: "symbolName"})` for a named symbol, or `impact` for blast radius, on read-only callers, dependencies, imports, or execution flow.** Graph first; text search only for empty/`UNKNOWN`/literals.
- For security review, `explain({target: "fileOrSymbol"})` lists taint findings (source→sink flows; needs `analyze --pdg`).

## Never Do

- NEVER edit a function, class, or method before MCP/CLI impact analysis.
- NEVER ignore HIGH or CRITICAL risk warnings from impact analysis, and never read `UNKNOWN` as an all-clear — it means the walk could not answer, which is the one verdict that requires confirming by other means.
- NEVER rename symbols with find-and-replace — use `rename` which understands the call graph.
- NEVER commit before MCP/CLI graph change analysis.

## Resources

| Resource | Use for |
| --- | --- |
| `gitnexus://repo/tnenglish-be/context` | Codebase overview, check index freshness |
| `gitnexus://repo/tnenglish-be/clusters` | All functional areas |
| `gitnexus://repo/tnenglish-be/processes` | All execution flows |
| `gitnexus://repo/tnenglish-be/process/{name}` | Step-by-step execution trace |

## CLI

| Task | Read this skill file |
| --- | --- |
| Understand architecture / "How does X work?" | `.claude/skills/gitnexus-exploring/SKILL.md` |
| Blast radius / "What breaks if I change X?" | `.claude/skills/gitnexus-impact-analysis/SKILL.md` |
| Trace bugs / "Why is X failing?" | `.claude/skills/gitnexus-debugging/SKILL.md` |
| Rename / extract / split / refactor | `.claude/skills/gitnexus-refactoring/SKILL.md` |
| Tools, resources, schema reference | `.claude/skills/gitnexus-guide/SKILL.md` |
| Index, status, clean, wiki CLI commands | `.claude/skills/gitnexus-cli/SKILL.md` |

<!-- gitnexus:end -->
