<!-- gitnexus:start -->
# GitNexus — Code Intelligence

This project is indexed by GitNexus as **tnenglish-be** (2811 symbols, 6525 relationships, 236 execution flows).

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

---

## DB Change Policy (QUY TẮC BẮT BUỘC VỀ THAY ĐỔI CƠ SỞ DỮ LIỆU)

**MỌI THAY ĐỔI SCHEMA HOẶC DỮ LIỆU CSDL ĐỀU PHẢI VIẾT VÀO FILE `.sql` TƯƠNG ỨNG TRONG THƯ MỤC `dbchangelog/`, TUYỆT ĐỐI KHÔNG VIẾT VÀO FILE `.md`.**

1. **Vị trí lưu trữ:**
   - Mọi script SQL phải nằm trong thư mục: `be-tnenglish/dbchangelog/` (hoặc `dbchangelog/`).
   - Mỗi thay đổi tạo một file `.sql` riêng biệt. Định dạng: `<số>_<mô_tả_ngắn>.sql`.
2. **Quy định cấm:**
   - **CẤM TUYỆT ĐỐI** ghi script SQL hoặc nhật ký thay đổi CSDL vào `docs/db-changelog.md` hay bất kỳ file `.md` nào khác.
   - Không được ghi đè hoặc sửa đổi các file changelog `.sql` đã hoàn tất từ trước. Luôn tạo file `.sql` mới với số thứ tự tăng dần.
3. **Yêu cầu trong mỗi file `.sql`:**
   - Có comment tiếng Việt chi tiết cho từng khối lệnh giải thích rõ mục đích, lý do, bảng/cột bị tác động.
   - Transact-SQL thực thi an toàn (kiểm tra tồn tại, transaction nếu cần).
   - Có script xác minh (Verification Queries) và kịch bản Rollback chi tiết ngay trong file.

