#!/usr/bin/env python3
"""
fill_images.py — Điền image_url cho bộ từ vựng open_dataset.json từ
Wikimedia Commons (license mở, cho phép hotlink upload.wikimedia.org).

Chiến lược match: chỉ nhận kết quả có headword xuất hiện như token riêng
trong tên file -> tránh ảnh không liên quan (verb/adj thường bị loại tự nhiên).
Không ra kết quả -> imageUrl = NULL (FE fallback).

Output:
  - Cập nhật trường imageUrl trong open_dataset.json
  - tools/vocab_open/images_map.json  (word -> {url, title, license}) để audit/phụ attribution
"""
import concurrent.futures
import http.client
import json
import pathlib
import re
import time
import urllib.parse

ROOT = pathlib.Path(__file__).parent
DATASET = ROOT / "open_dataset.json"
MAP_OUT = ROOT / "images_map.json"
CACHE = ROOT / "images_cache.json"

SAFE_WORD_RE = re.compile(r"[a-z0-9' -]{1,60}\Z")
BAD_EXT = (".svg", ".gif", ".pdf", ".djvu", ".tif", ".tiff", ".webm", ".ogv",
           ".ogg", ".oga", ".wav", ".mid", ".midi", ".flac", ".opus")


def load_json(path, default):
    if path.exists():
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as ex:
            print(f"[warn] {path.name} hỏng, tạo mới: {ex}")
    return default


def commons_search(word):
    """Trả về list (title, thumburl, license) cho headword."""
    clean = word.lower().strip()
    if not SAFE_WORD_RE.match(clean):
        return []
    params = (
        "/w/api.php?action=query&generator=search&gsrsearch=" + urllib.parse.quote(clean)
        + "&gsrnamespace=6&gsrlimit=5&prop=imageinfo&iiprop=url%7Cextmetadata"
        + "&iiurlwidth=400&format=json"
    )
    headers = {
        "User-Agent": "tnenglish-builder/1.0 (contact: vantu30122004@gmail.com)",
        "Accept": "application/json",
    }
    data = None
    for attempt in range(3):
        conn = http.client.HTTPSConnection("commons.wikimedia.org", timeout=10)
        try:
            conn.request("GET", params, headers=headers)
            resp = conn.getresponse()
            body = resp.read()
            if resp.status == 200:
                data = json.loads(body.decode("utf-8"))
                break
            # 429/503 -> Backoff rồi thử lại; lỗi khác cũng thử thêm 1 lần
            if resp.status in (429, 503):
                time.sleep(2 + attempt * 2)
        except (OSError, ValueError, http.client.HTTPException):
            time.sleep(1 + attempt)
        finally:
            conn.close()
    if data is None:
        return []
    pages = (data.get("query") or {}).get("pages") or {}
    out = []
    for p in pages.values():
        title = (p.get("title") or "").lower()
        for ii in p.get("imageinfo", []):
            thumb = ii.get("thumburl") or ii.get("url") or ""
            if (not thumb or any(ext in title for ext in BAD_EXT)
                    or "file-type-icons" in thumb):
                continue
            meta = ii.get("extmetadata") or {}
            license_name = (meta.get("LicenseShortName") or {}).get("value", "")
            out.append((p.get("title", ""), thumb, license_name))
    return out


def pick(results, word):
    """Ưu tiên kết quả có word là token riêng trong tên file."""
    w = word.lower()
    token_re = re.compile(r"[^a-z0-9]" + re.escape(w) + r"[^a-z0-9]|^" + re.escape(w) + r"[^a-z0-9]|[^a-z0-9]" + re.escape(w) + r"$")
    for title, thumb, lic in results:
        if token_re.search(title):
            return title, thumb, lic
    return (results[0] if results else (None, None, None))


def main():
    dataset = load_json(DATASET, None)
    if not dataset:
        print("Không đọc được open_dataset.json")
        return
    img_cache = load_json(CACHE, {})
    img_map = load_json(MAP_OUT, {})

    all_words = []
    for s in dataset["collections"][0]["sets"]:
        for wd in s["words"]:
            if not wd.get("imageUrl"):
                all_words.append(wd["text"])
    words = sorted(set(all_words))
    print(f"Cần tìm ảnh: {len(words)} từ (cache: {len(img_cache)})")

    # Reset các entry None (lần trước Fail do rate-limit) để thử lại
    reset = [w for w in words if img_cache.get(w) is None]
    for w in reset:
        del img_cache[w]
    if reset:
        print(f"Reset {len(reset)} từ thiếu ảnh (retry pass mới)", flush=True)
    todo = [w for w in words if w not in img_cache]
    print(f"Còn cần gọi API: {len(todo)} từ (cache hit: {len(words) - len(todo)})", flush=True)

    def worker(word):
        try:
            results = commons_search(word)
            title, thumb, lic = pick(results, word)
            return word, ({"url": thumb, "title": title, "license": lic} if thumb else None)
        except (OSError, ValueError, http.client.HTTPException) as ex:
            print(f"  [warn] {word}: {type(ex).__name__} {ex}", flush=True)
            return word, None

    filled = sum(1 for w in words if img_cache.get(w))
    done = len(words) - len(todo)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        futures = {pool.submit(worker, w): w for w in todo}
        for k, fut in enumerate(concurrent.futures.as_completed(futures), 1):
            word, entry = fut.result()
            if entry:
                img_cache[word] = entry
                img_map[word] = entry
                filled += 1
            else:
                img_cache[word] = None  # không tìm thấy -> đừng query lại lần sau
            done += 1
            if done % 200 == 0:
                print(f"  ...{done}/{len(words)} (có ảnh: {filled})", flush=True)
                CACHE.write_text(json.dumps(img_cache, ensure_ascii=False, indent=1), encoding="utf-8")

    CACHE.write_text(json.dumps(img_cache, ensure_ascii=False, indent=1), encoding="utf-8")
    MAP_OUT.write_text(json.dumps(img_map, ensure_ascii=False, indent=1), encoding="utf-8")

    # inject vào dataset
    for s in dataset["collections"][0]["sets"]:
        for wd in s["words"]:
            entry = img_cache.get(wd["text"])
            wd["imageUrl"] = entry["url"] if entry else None
    DATASET.write_text(json.dumps(dataset, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"XONG: {filled}/{len(words)} từ có ảnh -> {DATASET.name} + {MAP_OUT.name}")


if __name__ == "__main__":
    main()
