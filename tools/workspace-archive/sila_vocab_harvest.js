/* =============================================================================
 * sila_vocab_harvest.js — Harvest từ vựng từ api.silaflow.com (S English)
 * cho dự án tnenglish. Dùng token + session của chính user, giải mã payload
 * /v2/ bằng WASM decryptor chính thức của client (giống hệt trình duyệt).
 *
 * Input : /tmp/seng_token.txt (Bearer token)
 *         /tmp/transcript.wasm (decryptor client-side)
 * Output: tools/vocab_harvest/harvest_<date>.json
 * ========================================================================== */
const fs = require("fs");
const path = require("path");

const WASM_PATH = "C:\\Users\\vantu\\AppData\\Local\\Temp\\transcript.wasm";
const TOKEN_PATH = "C:\\Users\\vantu\\AppData\\Local\\Temp\\seng_token.txt";
const OUT_DIR = path.join(__dirname, "vocab_harvest");
const API = "https://api.silaflow.com";
const TOKEN = fs.readFileSync(TOKEN_PATH, "utf8").trim();

// ~2000 từ: các bộ FREE, mỗi bộ lấy một phần
const QUOTAS = [
  { slug: "oxford-5000", maxWords: 800 },
  { slug: "destination-b1", maxWords: 300 },
  { slug: "destination-b2", maxWords: 300 },
  { slug: "toeic-600-essential-words", maxWords: 300 },
  { slug: "ielts-cambridge-11", maxWords: 160 },
  { slug: "ielts-cambridge-10", maxWords: 160 },
];
// Cho phép chạy nốt riêng 1 collection + MERGE vào file JSON có sẵn:
//   node tools/sila_vocab_harvest.js --only=ielts-cambridge-10 --max=160
const argOnly = (() => { const a = process.argv.find(x => x.startsWith("--only=")); return a ? a.split("=")[1] : null; })();
const argMax = (() => { const a = process.argv.find(x => x.startsWith("--max=")); return a ? parseInt(a.split("=")[1], 10) : null; })();
const QUOTAS_ACTIVE = argOnly ? QUOTAS.filter(q => q.slug === argOnly).map(q => ({ ...q, maxWords: argMax || q.maxWords })) : QUOTAS;

const SLEEP_MS = 900; // lịch sự với server (tránh 429 rate_limited/window=minute)

const enc = new TextEncoder();
const dec = new TextDecoder("utf-8");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function apiCall(pathname, opts = {}, sessionToken = null) {
  const headers = { Authorization: `Bearer ${TOKEN}`, Origin: "https://senglish.net", ...(opts.headers || {}) };
  if (sessionToken) headers["x-vocab-session"] = sessionToken;
  const res = await fetch(API + pathname, { method: opts.method || "GET", headers, body: opts.body ? JSON.stringify(opts.body) : undefined });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) { const e = new Error(`${res.status} ${JSON.stringify(json).slice(0, 200)}`); e.status = res.status; e.body = json; throw e; }
  return json;
}

async function main() {
  // 1. WASM
  const { instance } = await WebAssembly.instantiate(fs.readFileSync(WASM_PATH), { __proto__: null, "./transcript_wasm_crypto_bg.js": { __proto__: null,
    __wbg___wbindgen_throw_9c31b086c2b26051: (p, l) => { throw new Error(`wasm throw @${p}/${l}: ` + readStr(p, l)); },
    __wbindgen_cast_0000000000000001: () => 0 } });
  const exp = instance.exports;
  function readStr(ptr, len) { return dec.decode(new Uint8Array(exp.memory.buffer).subarray(ptr, ptr + len)); }
  function writeStr(s) {
    const bytes = enc.encode(s);
    const ptr = exp.__wbindgen_export(bytes.length, 1) >>> 0;
    new Uint8Array(exp.memory.buffer).set(bytes, ptr);
    return [ptr, bytes.length];
  }
  const objPtr = exp.transcriptsession_new() >>> 0;
  let sess = null;

  async function ensureSession(force = false) {
    if (!force && sess) return sess;
    sess = (await apiCall("/v2/vocabulary/session", { method: "POST" })).data;
    const p = exp.__wbindgen_add_to_stack_pointer(-16);
    try {
      const a = writeStr(sess.wasmKeyMaterial), b = writeStr(sess.sessionToken);
      exp.transcriptsession_init(p, objPtr, a[0], a[1], b[0], b[1]);
      const dv = new DataView(exp.memory.buffer);
      if (dv.getInt32(p + 4, true)) throw new Error("wasm init failed code=" + dv.getInt32(p, true));
    } finally { exp.__wbindgen_add_to_stack_pointer(16); }
    console.error(`[session] ok -> ${sess.expiresAt}`);
    return sess;
  }
  await ensureSession(true);

  function decrypt(index, ciphertext, iv, tag) {
    const p = exp.__wbindgen_add_to_stack_pointer(-16);
    try {
      const b = writeStr(ciphertext), c = writeStr(iv), d = writeStr(tag);
      exp.transcriptsession_decrypt_batch(p, objPtr, index | 0, b[0], b[1], c[0], c[1], d[0], d[1]);
      const dv = new DataView(exp.memory.buffer);
      const ptr = dv.getInt32(p, true) >>> 0, len = dv.getInt32(p + 4, true) >>> 0, err = dv.getInt32(p + 8, true);
      if (err) throw new Error("decrypt failed: " + readStr(ptr, len));
      const out = readStr(ptr, len);
      exp.__wbindgen_export3(ptr, len, 1);
      return JSON.parse(out);
    } finally { exp.__wbindgen_add_to_stack_pointer(16); }
  }

  // 2. Harvest
  const OUT = path.join(OUT_DIR, `harvest_${new Date().toISOString().slice(0, 10)}.json`);
  fs.mkdirSync(OUT_DIR, { recursive: true });
  // Nạp file hiện có nếu có, để resume: collection đã đủ quota sẽ được SKIP
  let result = null;
  if (fs.existsSync(OUT)) {
    try { const j = JSON.parse(fs.readFileSync(OUT, "utf8")); if (Array.isArray(j.collections)) result = j; } catch { /* file hỏng -> tạo mới */ }
  }
  if (!result) result = { harvestedAt: new Date().toISOString(), collections: [] };
  const prevBySlug = new Map(result.collections.map(c => [c.slug, c]));
  const saveFile = () => {
    result.harvestedAt = new Date().toISOString();
    fs.writeFileSync(OUT, JSON.stringify(result, null, 1), "utf8");
  };
  let grandTotal = 0, setCount = 0;

  for (const { slug, maxWords } of QUOTAS_ACTIVE) {
    const prev = prevBySlug.get(slug);
    if (!argOnly && prev && prev.sets.length > 0 && (prev.takenWords || 0) >= maxWords) {
      const w = prev.sets.reduce((s, x) => s + x.words.length, 0);
      grandTotal += w; setCount += prev.sets.length;
      console.error(`== ${slug}: đã có sẵn ${w} từ / ${prev.sets.length} sets -> SKIP (resume)`);
      continue;
    }
    const col = (await apiCall(`/v1/vocabulary/collections/${slug}`)).data;
    console.error(`\n== ${col.title} (${col.wordSetCount} sets / ${col.totalWordCount} từ, lấy tối đa ${maxWords})`);
    const entry = { slug: col.slug, title: col.title, category: col.category, isPremium: col.isPremium, totalPool: col.totalWordCount, sets: [] };
    let taken = 0, skippedLocked = 0;

    for (const ws of col.wordSets) {
      if (taken >= maxWords) break;
      if (!ws.isUnlocked) { skippedLocked++; continue; }
      if (ws.wordCount <= 0) continue;
      let done = false;
      for (let attempt = 1; attempt <= 3 && !done; attempt++) {
        try {
          const payload = (await apiCall(`/v2/vocabulary/collections/${col.slug}/sets/${ws.slug}`, {}, sess.sessionToken)).data;
          const data = decrypt(payload.index, payload.ciphertext, payload.iv, payload.tag);
          const words = (data.words || []).map(w => ({
            text: (w.text || "").trim(), translation: (w.translation || "").trim(),
            ipa: (w.ipa || "").trim(), partOfSpeech: (w.partOfSpeech || "").trim(),
            example: (w.exampleSentence || "").trim(), exampleTranslation: (w.exampleTranslation || "").trim(),
            definitions: w.definitions ?? null, imageUrl: w.imageUrl ?? null,
          }));
          if (!words.length) break;
          entry.sets.push({ slug: ws.slug, title: ws.title, cefrLevel: ws.cefrLevel, isPremium: ws.isPremium, words });
          taken += words.length; setCount++; done = true;
          saveFile(); // LƯU SAU MỖI SET: tránh mất dữ liệu khi mạng/server đứt giữa chừng
          console.error(`   + ${ws.title.padEnd(24)} +${words.length} (tổng ${taken}/${maxWords})`);
        } catch (e) {
          if (e.status === 401 && attempt < 3) { console.error(`   ! ${ws.slug}: hết phiên -> cấp lại session`); await ensureSession(true); }
          else if (e.status === 429 && attempt < 3) {
            const wait = ((e.body && e.body.retryAfterSeconds) ? e.body.retryAfterSeconds : 10) * 1000 + 250;
            console.error(`   ! ${ws.slug}: rate-limit, chờ ${wait / 1000}s rồi thử lại`); await sleep(wait);
          } else if (e.status === 404) { console.error(`   ! ${ws.slug}: 404, bỏ qua`); break; }
          else { console.error(`   ! ${ws.slug}: ${e.message}`); break; }
        }
        if (!done) await sleep(SLEEP_MS);
      }
      await sleep(SLEEP_MS);
    }
    entry.takenWords = taken; entry.skippedLockedSets = skippedLocked;
    const i = result.collections.findIndex(c => c.slug === entry.slug);
    if (i >= 0) result.collections[i] = entry; else result.collections.push(entry);
    saveFile();
    grandTotal += taken;
    console.error(`--> ${col.title}: ${taken} từ`);
  }

  const grand = result.collections.reduce((s, c) => s + (c.takenWords || 0), 0);
  const sets = result.collections.reduce((s, c) => s + c.sets.length, 0);
  console.error(`\nXONG: file tổng có ${grand} từ, ${sets} sets -> ${OUT}`);
}

main().catch(e => { console.error("FATAL:", e.message); process.exit(1); });
