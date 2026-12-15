/* =============================================================================
 * gen_seed_sql.js — Sinh file .sql seed từ vựng từ harvest JSON cho tnenglish.
 *
 * Input mặc định : tools/vocab_harvest/harvest_<date>.json (sila_vocab_harvest.js)
 * Output mặc định: be-tnenglish/dbchangelog/012_seed_vocabulary_senglish_free_sets.sql
 *
 * CLI (tuỳ chọn):
 *   --in=<file.json>          dùng trực tiếp file JSON này
 *   --out=<file.sql>          ghi output ra file này
 *   --file-id=< tên file>     id file nằm trong comment header (vd: 012_xxx.sql)
 *   --source-note="..."       ghi chú nguồn trong header (mặc định: senglish.net)
 *
 * Tuân thủ AGENTS.md: idempotent, transaction, guard NOT EXISTS, verification
 * queries, ghi chú tiếng Việt, không đụng schema.
 * ========================================================================== */
const fs = require("fs");
const path = require("path");

const HARVEST_DIR = path.join(__dirname, "vocab_harvest");
const DEFAULT_OUT = path.join(__dirname, "..", "be-tnenglish", "dbchangelog",
  "012_seed_vocabulary_senglish_free_sets.sql");

function cliArg(name) {
  const pfx = `--${name}=`;
  const a = process.argv.find(x => x.startsWith(pfx));
  return a ? a.slice(pfx.length) : null;
}

const CLI_IN = cliArg("in");
const CLI_OUT = cliArg("out");
const CLI_FILE_ID = cliArg("file-id");
const CLI_SOURCE_NOTE = cliArg("source-note");
const OUT_FILE = CLI_OUT || DEFAULT_OUT;
const FILE_ID = (CLI_FILE_ID || path.basename(OUT_FILE)).replace(/\\/g, "");

// ---- Mapping PartOfSpeech enum BE: NOUN|VERB|ADJECTIVE|ADVERB|PREPOSITION|
//      CONJUNCTION|PRONOUN|DETERMINER|INTERJECTION|PHRASAL_VERB
const POS_MAP = {
  noun: "NOUN", verb: "VERB", adjective: "ADJECTIVE", adverb: "ADVERB",
  preposition: "PREPOSITION", conjunction: "CONJUNCTION", pronoun: "PRONOUN",
  determiner: "DETERMINER", interjection: "INTERJECTION",
  "phrasal verb": "PHRASAL_VERB", phrasal_verb: "PHRASAL_VERB", "phrasal-verb": "PHRASAL_VERB",
};
function mapPos(raw) {
  const k = (raw || "").trim().toLowerCase();
  if (!k) return null;
  if (POS_MAP[k]) return POS_MAP[k];
  // số nhiều / biến thể gần đúng: "nouns", "idiom"...
  return POS_MAP[k.replace(/s$/, "")] || null; // không nhận diện được -> NULL
}

const esc = (s) => (s == null ? "" : String(s).replace(/'/g, "''"));
const N = (s) => (s ? `N'${esc(s)}'` : "NULL");

function main() {
  const inPath = CLI_IN || (HARVEST_DIR && (() => {
    const files = fs.readdirSync(HARVEST_DIR).filter(f => f.endsWith(".json")).sort();
    if (!files.length) { console.error("Không có harvest JSON!"); process.exit(1); }
    return path.join(HARVEST_DIR, files[files.length - 1]);
  })());
  let j;
  try { j = JSON.parse(fs.readFileSync(inPath, "utf8")); }
  catch (e) { console.error(`Harvest JSON hỏng/không đọc được: ${e.message}`); process.exit(1); }
  const cols = j.collections.filter(c => c.sets && c.sets.length > 0);
  const totalWords = cols.reduce((s, c) => s + c.sets.reduce((x, y) => x + y.words.length, 0), 0);
  console.log(`Nguồn: ${path.basename(inPath)} — ${cols.length} collections, ${totalWords} từ`);

  const sourceNoteLines = CLI_SOURCE_NOTE
    ? CLI_SOURCE_NOTE.split("\\n").map(line => `              ${line}`)
    : [
        "Dữ liệu lấy từ tài khoản đăng nhập của chủ dự án tại senglish.net",
        "(API api.silaflow.com, các bộ FREE). ⚠️ Nội dung nghĩa/ví dụ thuộc bên",
        "biên soạn — chỉ dùng nội bộ dự án, KHÔNG phát hành công khai nguyên trạng.",
      ];

  const L = [];
  const w = (s = "") => L.push(s);

  w(`/* =====================================================================================`);
  w(`   FILE     : ${FILE_ID}`);
  w(`   MỤC ĐÍCH : Nạp ${totalWords} từ vựng cho chức năng luyện từ vựng.`);
  w(`   NGUỒN    : ${sourceNoteLines[0]}`);
  for (const line of sourceNoteLines.slice(1)) {
    w(line);
  }
  w(`              Ngày tạo dataset: ${j.harvestedAt}`);
  w(``);
  w(`   BẢNG BỊ TÁC ĐỘNG (thứ tự chèn, tôn trọng FK):`);
  w(`     1. categories                – 1 tag phân loại cho mỗi collection`);
  w(`     2. vocabulary_sets           – 1 bộ (sách) cho mỗi collection`);
  w(`     3. vocabulary_set_categories – bảng trung gian M2M`);
  w(`     4. word_sets                 – các unit (tương ứng "set" của nguồn)`);
  w(`     5. vocabularies              – các từ, mỗi từ thuộc 1 word_set`);
  w(``);
  w(`   ĐẶC ĐIỂM:`);
  w(`     - Idempotent: mọi INSERT có guard NOT EXISTS theo slug / (word_set_id, word).`);
  w(`     - KHÔNG đổi schema => không BREAKING.`);
  w(`     - audio_url NULL (FE có fallback TTS); image_url được giữ từ dataset khi nguồn cung cấp.`);
  w(`     - Chạy trong 1 transaction, lỗi tự rollback.`);
  w(`   ===================================================================================== */`);
  w();
  w(`SET NOCOUNT ON;`);
  w(`SET XACT_ABORT ON;`);
  w();
  w(`BEGIN TRAN;`);
  w();

  for (const col of cols) {
    const setSlug = col.slug;
    const catSlug = `tu-vung-${col.slug}`;
    const catName = `Từ vựng ${col.title}`;
    // Level đại diện cho vocabulary_set: CEFR phổ biến nhất trong các từ
    const lvlCount = {};
    for (const s of col.sets) for (const _wd of s.words) {
      const l = s.cefrLevel; if (l) { lvlCount[l] = (lvlCount[l] || 0) + 1; }
    }
    const repLvl = Object.entries(lvlCount).sort((a, b) => b[1] - a[1])[0]?.[0] || "B1";
    const colWords = col.sets.reduce((s, x) => s + x.words.length, 0);
    const cefrs = [...new Set(col.sets.map(s => s.cefrLevel).filter(Boolean))].join(", ") || "không rõ";

    w(`/* =================================================================================`);
    w(`   COLLECTION: ${col.title} — ${colWords} từ / ${col.sets.length} unit (CEFR: ${cefrs})`);
    w(`   ================================================================================= */`);
    w(`DECLARE @catId_${col.slug.replace(/-/g, "_")} BIGINT, @setId_${col.slug.replace(/-/g, "_")} BIGINT;`);
    w();
    w(`-- 1) Category (guard theo slug UNIQUE)`);
    w(`IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = '${catSlug}')`);
    w(`BEGIN`);
    w(`    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)`);
    w(`    VALUES (${N(catName)}, '${catSlug}',`);
    w(`            ${N(`Bộ từ vựng "${col.title}" — ${colWords} từ theo chủ đề (nguồn: senglish.net, bộ FREE).`)},`);
    w(`            10, SYSDATETIME(), SYSDATETIME());`);
    w(`END`);
    w(`SELECT @catId_${col.slug.replace(/-/g, "_")} = id FROM categories WHERE slug = '${catSlug}';`);
    w();
    w(`-- 2) Vocabulary set (guard theo slug UNIQUE)`);
    w(`IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = '${setSlug}')`);
    w(`BEGIN`);
    w(`    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,`);
    w(`                                 access_level, display_order, is_published, created_at, updated_at)`);
    w(`    VALUES (${N(col.title)}, '${setSlug}',`);
    w(`            ${N(col.title + " — " + (col.totalPool || colWords) + " từ, các mức CEFR: " + cefrs + ".")},`);
    w(`            NULL, '${repLvl}', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());`);
    w(`END`);
    w(`SELECT @setId_${col.slug.replace(/-/g, "_")} = id FROM vocabulary_sets WHERE slug = '${setSlug}';`);
    w();
    w(`-- 3) Nối set <-> category`);
    w(`IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories`);
    w(`               WHERE vocabulary_set_id = @setId_${col.slug.replace(/-/g, "_")} AND category_id = @catId_${col.slug.replace(/-/g, "_")})`);
    w(`    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)`);
    w(`    VALUES (@setId_${col.slug.replace(/-/g, "_")}, @catId_${col.slug.replace(/-/g, "_")});`);
    w();

    col.sets.forEach((s, idx) => {
      const order = idx + 1;
      const wsVar = `@ws_${col.slug.replace(/-/g, "_")}_${order}`;
      const unitName = s.title.startsWith("Unit") ? s.title : `Unit ${order} – ${s.title}`;
      w(`-- Unit ${order}: ${s.title} (${s.words.length} từ, CEFR ${s.cefrLevel || "?"}) ${s.isPremium ? "[PREMIUM]" : ""}`);
      w(`IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_${col.slug.replace(/-/g, "_")} AND display_order = ${order})`);
      w(`    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)`);
      w(`    VALUES (${N(unitName)}, ${N(`${s.title} — CEFR ${s.cefrLevel || "n/a"}.`)}, @setId_${col.slug.replace(/-/g, "_")}, ${order}, SYSDATETIME(), SYSDATETIME());`);
      w(`DECLARE ${wsVar} BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_${col.slug.replace(/-/g, "_")} AND display_order = ${order});`);
      w();
      w(`INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,`);
      w(`                          part_of_speech, level, word_set_id, created_at, updated_at)`);
      w(`SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, ${wsVar}, SYSDATETIME(), SYSDATETIME()`);
      w(`FROM (VALUES`);
      const rows = s.words
        .filter(x => (x.text || "").trim())
        .map(x => {
          const pron = x.ipa ? `/` + x.ipa.replace(/^\/|\/$/g, "") + `/` : null;
          const pos = mapPos(x.partOfSpeech);
          const lvl = (s.cefrLevel && /^[A-C][12]$/.test(s.cefrLevel)) ? s.cefrLevel : null;
          return `    (${N(x.text.trim())}, ${N(x.translation || null)}, ${N(pron)}, ${N(x.example || null)}, ${N(x.imageUrl || null)}, ${pos ? `'${pos}'` : "NULL"}, ${lvl ? `'${lvl}'` : "NULL"})`;
        });
      w(rows.join(",\n"));
      w(`) v(word, meaning, pron, example, img, pos, lvl)`);
      w(`WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL`);
      w(`  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = ${wsVar} AND vv.word = v.word COLLATE DATABASE_DEFAULT);`);
      w();
    });
  }

  // ---- Verification queries
  w(`/* ------------------------------- VERIFICATION ------------------------------- */`);
  w(`-- Kiểm tra số liệu sau khi seed:`);
  w(`SELECT vs.slug AS set_slug, COUNT(DISTINCT ws.id) AS unit_count, COUNT(v.id) AS word_count`);
  w(`FROM vocabulary_sets vs`);
  w(`LEFT JOIN word_sets ws ON ws.vocabulary_set_id = vs.id`);
  w(`LEFT JOIN vocabularies v ON v.word_set_id = ws.id`);
  w(`WHERE vs.slug IN (${cols.map(c => `'${c.slug}'`).join(", ")})`);
  w(`GROUP BY vs.slug ORDER BY vs.slug;`);
  w();
  w(`-- Không được có unit trùng display_order trong cùng 1 bộ:`);
  w(`SELECT vocabulary_set_id, display_order, COUNT(*) c FROM word_sets`);
  w(`GROUP BY vocabulary_set_id, display_order HAVING COUNT(*) > 1;`);
  w();
  w(`COMMIT TRAN;`);
  w(`-- ROLLBACK TRAN;  -- nếu cần hoàn tác khi chạy thử (chỉ rollback phần chưa COMMIT)`);
  w();
  w(`/* =====================================================================================`);
  w(`   ROLLBACK (hoàn tác toàn bộ dữ liệu đã seed của file này — KHÔNG đụng schema):`);
  w(``);
  w(`   BEGIN TRAN;`);
  w(`     DELETE v FROM vocabularies v`);
  w(`       JOIN word_sets ws ON ws.id = v.word_set_id`);
  w(`       JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id`);
  w(`      WHERE vs.slug IN (${cols.map(c => `'${c.slug}'`).join(", ")});`);
  w(`     DELETE ws FROM word_sets ws`);
  w(`       JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id`);
  w(`      WHERE vs.slug IN (${cols.map(c => `'${c.slug}'`).join(", ")});`);
  w(`     DELETE vsc FROM vocabulary_set_categories vsc`);
  w(`       JOIN vocabulary_sets vs ON vs.id = vsc.vocabulary_set_id`);
  w(`      WHERE vs.slug IN (${cols.map(c => `'${c.slug}'`).join(", ")});`);
  w(`     DELETE FROM vocabulary_sets WHERE slug IN (${cols.map(c => `'${c.slug}'`).join(", ")});`);
  w(`     DELETE FROM categories WHERE slug IN (${cols.map(c => `'tu-vung-${c.slug}'`).join(", ")});`);
  w(`   COMMIT TRAN;`);
  w(`   ===================================================================================== */`);

  fs.writeFileSync(OUT_FILE, L.join("\r\n"), "utf8");
  console.log(`Đã ghi: ${OUT_FILE}`);
  // Thống kê theo collection
  for (const c of cols) {
    const n = c.sets.reduce((s, x) => s + x.words.length, 0);
    const noPos = c.sets.reduce((s, x) => s + x.words.filter(y => !mapPos(y.partOfSpeech)).length, 0);
    const noTr = c.sets.reduce((s, x) => s + x.words.filter(y => !(y.translation || "").trim()).length, 0);
    console.log(`  ${c.slug.padEnd(28)} ${String(n).padStart(4)} từ | thiếu POS: ${noPos} | thiếu nghĩa: ${noTr}`);
  }
}

main();
