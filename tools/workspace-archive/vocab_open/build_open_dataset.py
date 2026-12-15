#!/usr/bin/env python3
"""
build_open_dataset.py — Dựng bộ từ vựng ~2000 từ cho tnenglish từ NGUỒN MỞ:

  - Headword + CEFR level + POS : Oxford 3000/5000 wordlist (nalgeon/words, oxford-5k.csv)
  - Nghĩa tiếng Việt           : Free Vietnamese Dictionary Project / Hồ Ngọc Đức
                                 (anhviet109K, GPL — kèm ghi chú attribution)
  - IPA                        : open-dict-data/ipa-dict (en_US)
  - Câu ví dụ tiếng Anh        : dictionaryapi.dev (Wiktionary, CC-BY-SA)

Output: tools/vocab_open/open_dataset.json (schema giống sila harvest =>
        dùng tiếp gen_seed_sql.js để sinh file seed .sql)
"""
import csv
import http.client
import json
import pathlib
import re
import time
import urllib.parse

ROOT = pathlib.Path(__file__).parent
RAW = ROOT / "raw"
OUT = ROOT / "open_dataset.json"

POS_MAP = {
    "noun": "NOUN", "verb": "VERB", "adjective": "ADJECTIVE", "adverb": "ADVERB",
    "preposition": "PREPOSITION", "conjunction": "CONJUNCTION", "pronoun": "PRONOUN",
    "determiner": "DETERMINER", "indefinite article": "DETERMINER",
    "definite article": "DETERMINER", "article": "DETERMINER",
    "exclamation": "INTERJECTION", "interjection": "INTERJECTION",
    "auxiliary verb": "VERB", "modal verb": "VERB", "phrasal verb": "PHRASAL_VERB",
    "linking verb": "VERB", "infinitive marker": None,
    "number": None, "ordinal number": None, "prefix": None, "suffix": None,
    "combining form": None, "contraction": None, "abbreviation": None,
}
LEVELS = {"a1": "A1", "a2": "A2", "b1": "B1", "b2": "B2", "c1": "C1", "c2": "C2"}
WORD_TARGET = 2100  # cap tổng số từ unique (A1 + A2 + bổ sung B1)

STEM_SUFFIXES = (("s", ""), ("es", ""), ("ed", ""), ("d", ""),
                 ("ing", ""), ("ing", "e"), ("ied", "y"), ("ies", "y"))


def strip_tags(text):
    return re.sub(r"<[^>]+>", "", text)


def parse_entry(body):
    """Trả về (glosses VN list, examples list[(en, vi)])."""
    glosses, examples = [], []
    for raw_line in body.splitlines():
        line = strip_tags(raw_line.strip())
        if line.startswith("- "):
            g = line[2:].strip()
            g = re.split(r"\s+=\s", g)[0].strip(" ,;")
            if g and re.search(r"[aăâbcdđeêghiklmnoôơpqrstuưvxy]", g.lower(), re.IGNORECASE):
                glosses.append(g)
        elif line.startswith("="):
            # định dạng FVDP: "=english phrase+ nghĩa tiếng Việt" (separator là '+')
            m = re.match(r"(.+?)\+\s*(.+)", line[1:].strip())
            if m:
                examples.append((m.group(1).strip(), m.group(2).strip()))
            else:
                m2 = re.match(r"=\s*(.+?)\s{2,}(.+)", line[1:].strip())
                if m2:
                    examples.append((m2.group(1).strip(), m2.group(2).strip()))
    return glosses, examples


def load_oxford_words():
    """Đọc oxford-5k.csv, chọn A1 + A2 full + bổ sung B1 tới WORD_TARGET."""
    with open(RAW / "oxford-5k.csv", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    picked = {}
    # pass 1: A1 + A2
    for r in rows:
        lvl = LEVELS.get(r["level"].strip().lower())
        if lvl is None or not (r["word"] or "").strip():
            continue
        if lvl not in ("A1", "A2"):
            continue
        w = r["word"].strip().lower()
        pos = POS_MAP.get(r["pos"].strip().lower())
        if w not in picked or (pos and not picked[w]["pos"]):
            picked[w] = {"word": w, "level": lvl, "pos": pos}
    # pass 2: bổ sung B1 tới WORD_TARGET
    b1 = {}
    for r in rows:
        lvl = LEVELS.get(r["level"].strip().lower())
        if lvl != "B1" or not (r["word"] or "").strip():
            continue
        w = r["word"].strip().lower()
        pos = POS_MAP.get(r["pos"].strip().lower())
        if w not in picked:
            b1.setdefault(w, {"word": w, "level": "B1", "pos": pos})
    for w in sorted(b1):
        if len(picked) >= WORD_TARGET:
            break
        picked[w] = b1[w]
    return list(picked.values())


def load_dict_entries():
    """Nạp FVDP dict.txt -> {headword: body}; headword đã tách IPA/POS gắn cuối."""
    with open(RAW / "data" / "EV" / "dict.txt", encoding="utf-8") as f:
        d = f.read()
    entries = {}
    for blk in d.split("\n@"):
        head, _, body = blk.partition("\n")
        head = head.strip().lower()
        head = re.split(r"\s+/", head)[0].strip()
        head = re.sub(r"\s+(n|v|adj|adv|vi|vt|a|ad|pl)\.\s*$", "", head)
        if head:
            entries.setdefault(head, body)
    return entries


def lookup(entries, word):
    """Tra nguyên mẫu; nếu không thấy thì thử các biến thể stem phổ thông."""
    if word in entries:
        return entries[word]
    for suf, rep in STEM_SUFFIXES:
        if word.endswith(suf) and len(word) > len(suf) + 2:
            cand = word[: -len(suf)] + rep
            if cand in entries:
                return entries[cand]
    return None


def load_ipa():
    ipa = {}
    with open(RAW / "ipa_en_US.txt", encoding="utf-8") as f:
        for line in f:
            if "\t" not in line:
                continue
            w, _, prons = line.partition("\t")
            ipa.setdefault(w.strip().lower(), prons.strip())
    return ipa


SAFE_WORD_RE = re.compile(r"[a-z0-9'\- ]{1,60}\Z")


CACHE_FILE = ROOT / "examples_cache.json"


def load_example_cache():
    if CACHE_FILE.exists():
        try:
            return json.loads(CACHE_FILE.read_text(encoding="utf-8"))
        except (OSError, ValueError) as ex:
            print(f"[warn] cache hỏng, tạo mới: {ex}")
    return {}


def save_example_cache(cache):
    CACHE_FILE.write_text(json.dumps(cache, ensure_ascii=False, indent=1), encoding="utf-8")


def fetch_dictionary_entry(word):
    """GET JSON từ dictionaryapi.dev qua HTTPSConnection.

    URL được build từ word đã sanitize (chỉ [a-z0-9' -]) => không thể inject
    scheme (tel:, file:, ftp:) hay ký tự lạ vào request-line; HTTPSConnection
    không tự follow redirect nên không có nguy cơ cross-scheme redirect.
    """
    clean = word.lower().strip()
    if not SAFE_WORD_RE.match(clean):
        return None
    path = "/api/v2/entries/en/" + urllib.parse.quote(clean)
    conn = http.client.HTTPSConnection("api.dictionaryapi.dev", timeout=6)
    try:
        conn.request("GET", path, headers={"User-Agent": "tnenglish-builder/1.0", "Accept": "application/json"})
        resp = conn.getresponse()
        body = resp.read()
        if resp.status != 200:
            return None
        return json.loads(body.decode("utf-8"))
    finally:
        conn.close()


def fetch_examples(words_missing_example):
    """Điền câu ví dụ còn thiếu từ dictionaryapi.dev (Wiktionary, CC-BY-SA).

    Trả về list từ VẪN thiếu ví dụ (để caller chạy pass tiếp theo nếu muốn).
    Gặp 429 (rate-limit) thì nghỉ lâu rồi để caller thử lại sau.
    """
    still_missing = []
    ok = 0
    for i, wd in enumerate(words_missing_example):
        if wd["example"]:
            continue
        entry_data = None
        try:
            entry_data = fetch_dictionary_entry(wd["text"])
        except (OSError, ValueError, http.client.HTTPException) as ex:
            print(f"  [warn] {wd['text']}: {type(ex).__name__} {ex}")
            still_missing.append(wd)
            time.sleep(15)
            continue
        filled = False
        if entry_data:
            for entry in entry_data:
                for meaning in entry.get("meanings", []):
                    pos = meaning.get("partOfSpeech", "")
                    for dd in meaning.get("definitions", []):
                        example = dd.get("example")
                        if example:
                            if not wd["example"]:
                                wd["example"] = example
                            if not wd["partOfSpeech"] and pos:
                                wd["partOfSpeech"] = pos.upper().replace(" ", "_")
                            ok += 1
                            filled = True
                            break
                    if wd["example"]:
                        break
                if wd["example"]:
                    break
        if not filled:
            still_missing.append(wd)
        time.sleep(0.35)
        if (i + 1) % 200 == 0:
            print(f"  ...{i + 1}/{len(words_missing_example)} (thêm được {ok} ví dụ)", flush=True)
    return still_missing


def build_sets(out_words):
    """Gom theo level, chunk ~100 từ theo alphabet -> list of word_sets."""
    level2words = {}
    for wd in out_words:
        level2words.setdefault(wd["level"], []).append(wd)

    sets, order_n = [], 1
    keep_fields = ("text", "translation", "ipa", "partOfSpeech",
                   "example", "exampleTranslation")
    for lvl in ("A1", "A2", "B1"):
        ws = sorted(level2words.get(lvl, []), key=lambda x: x["text"])
        for c in range(0, len(ws), 100):
            chunk = ws[c:c + 100]
            letter_a = chunk[0]["text"][0].upper()
            letter_b = chunk[-1]["text"][0].upper()
            sets.append({
                "slug": f"open-{lvl.lower()}-part-{order_n:02d}",
                "title": f"{lvl} – Part {order_n:02d} ({letter_a}–{letter_b})",
                "cefrLevel": lvl,
                "isPremium": False,
                "words": [{k: wd[k] for k in keep_fields} for wd in chunk],
            })
            order_n += 1
    return sets


def main():
    # 1. Oxford wordlist (headword + level + POS)
    words_list = load_oxford_words()
    print(f"Oxford A1+A2: {len(words_list)} từ (unique)")

    # 2. Từ điển Anh–Việt FVDP
    entries = load_dict_entries()
    print(f"FVDP entries: {len(entries)}")

    # 3. IPA
    ipa = load_ipa()

    # 4. Ghép
    out_words = []
    stats = {"vi": 0, "ipa": 0, "example_dict": 0, "skip": []}
    for item in words_list:
        w = item["word"]
        body = lookup(entries, w)
        translation = None
        example = None
        example_vi = None
        if body:
            glosses, examples = parse_entry(body)
            if glosses:
                translation = "; ".join(glosses[:2])[:250]
            if examples:
                example, example_vi = examples[0]
        if not translation:
            stats["skip"].append(w)
            continue
        stats["vi"] += 1
        p = ipa.get(w)
        pronunciation = f"/{p.strip('/')}/" if p else None
        if pronunciation:
            stats["ipa"] += 1
        if example:
            stats["example_dict"] += 1
        out_words.append({
            "text": w,
            "translation": translation,
            "ipa": pronunciation,
            "partOfSpeech": item["pos"],
            "example": example,
            "exampleTranslation": example_vi,
            "level": item["level"],
        })

    print(f"Ghép xong: {len(out_words)} từ | có VI: {stats['vi']} | "
          f"có IPA: {stats['ipa']} | có VD (dict): {stats['example_dict']} | "
          f"skip: {len(stats['skip'])}")
    print("skip sample:", stats["skip"][:15])

    # 5. Điền ví dụ còn thiếu (dictionaryapi.dev, có cache; tối đa 3 pass)
    cache = load_example_cache()
    need = [wd for wd in out_words if not wd["example"]]
    # dùng cache trước để khỏi gọi lại API
    still = []
    for wd in need:
        if wd["text"] in cache:
            wd["example"] = cache[wd["text"]]
        else:
            still.append(wd)
    print(f"Cần ví dụ: {len(need)} | cache hit: {len(need) - len(still)} | gọi API: {len(still)}", flush=True)
    for attempt in range(1, 4):
        if not still:
            break
        print(f"Pass {attempt}: {len(still)} từ còn thiếu ví dụ", flush=True)
        if attempt > 1:
            time.sleep(120)  # nghỉ 2 phút giữa các pass, tránh Cloudflare 429/1015
        still = fetch_examples(still)
        # cache update: ghi lại toàn bộ từ đã có ví dụ
        for wd in out_words:
            if wd["example"] and wd["text"] not in cache:
                cache[wd["text"]] = wd["example"]
    save_example_cache(cache)
    print(f"Còn thiếu ví dụ sau 3 pass: {len(still)} từ (để NULL, FE fallback)", flush=True)

    # 6. Gom schema harvest + ghi file
    sets = build_sets(out_words)
    dataset = {
        "harvestedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "source": ("open-data: Oxford 3000/5000 wordlist (nalgeon/words) + "
                    "FVDP Anh-Viet (Ho Ngoc Duc, GPL) + ipa-dict (open-dict-data) + "
                    "dictionaryapi.dev (Wiktionary, CC-BY-SA)"),
        "collections": [{
            "slug": "oxford-core-open",
            "title": "Oxford Core A1–B1 (Open Data)",
            "category": "academic",
            "isPremium": False,
            "totalPool": len(out_words),
            "takenWords": len(out_words),
            "sets": sets,
        }],
    }
    OUT.write_text(json.dumps(dataset, ensure_ascii=False, indent=1), encoding="utf-8")
    total = sum(len(s["words"]) for s in sets)
    print(f"\nXONG: {total} từ / {len(sets)} unit -> {OUT}")


if __name__ == "__main__":
    main()
