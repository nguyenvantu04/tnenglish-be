#!/usr/bin/env python3
"""
Export danh mục từ vựng từ S English (api.silaflow.com) -> dataset cho tnenglish.

NGUYÊN TẮC:
  - Script CHỈ gọi các endpoint trả JSON thường (/v1/...) — đúng những endpoint mà
    chính trang /app/vocabulary gọi khi bạn đã đăng nhập. Không có thủ thuật gì thêm.
  - Dùng token đăng nhập của chính bạn. Không lưu mật khẩu, không gửi dữ liệu đi đâu.
  - Script KHÔNG giải mã payload của nhóm /v2/ (sets, practice, game-words, due, learned).
    Nhóm đó bọc {ciphertext, iv, tag} và thuộc luồng phiên luyện tập -> script bỏ qua,
    chỉ ghi nhận "encrypted" để báo cáo.

CÁCH LẤY TOKEN:
  1. Đăng nhập https://senglish.net
  2. F12 -> tab Network -> lọc "collections"
  3. Mở request /v1/vocabulary/collections -> Headers -> Request Headers
  4. Copy giá trị sau "Authorization:" (dạng "Bearer eyJ...")

CÁCH CHẠY:
  Windows CMD      : set SILA_TOKEN=eyJ... & python tools\\sila_export.py
  PowerShell       : $env:SILA_TOKEN="eyJ..."; python tools\\sila_export.py
  Git Bash / macOS : export SILA_TOKEN=eyJ... && python tools/sila_export.py

  Tuỳ chọn: SILA_CATEGORY=ielts (lọc theo category), SILA_MAX_COLLECTIONS=200,
            SILA_TOKEN_HEADER / SILA_TOKEN_SCHEME nếu header không phải Bearer.

KẾT QUẢ:
  .pi/sila-crawl/raw/*.json        <- response nguyên bản
  .pi/sila-crawl/report.txt        <- cấu trúc dữ liệu lấy được (để viết transform)
"""

from __future__ import annotations

import contextlib
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

# Console Windows mặc định là cp1252 -> in tiếng Việt sẽ ném UnicodeEncodeError.
# Ép stdout/stderr sang UTF-8 (Python 3.7+). Không hỗ trợ thì bỏ qua, không chặn script.
for _stream in (sys.stdout, sys.stderr):
    with contextlib.suppress(AttributeError, ValueError):
        _stream.reconfigure(encoding="utf-8", errors="replace")  # type: ignore[attr-defined]

API = os.environ.get("SILA_API", "https://api.silaflow.com").rstrip("/")
TOKEN = os.environ.get("SILA_TOKEN", "").strip()
TOKEN_HEADER = os.environ.get("SILA_TOKEN_HEADER", "Authorization")
TOKEN_SCHEME = os.environ.get("SILA_TOKEN_SCHEME", "Bearer")
DELAY = float(os.environ.get("SILA_DELAY", "0.4"))  # nghỉ giữa các request cho lịch sự
PAGE_LIMIT = int(os.environ.get("SILA_PAGE_LIMIT", "50"))  # FE dùng limit=50
MAX_COLLECTIONS = int(os.environ.get("SILA_MAX_COLLECTIONS", "500"))
CATEGORY = os.environ.get("SILA_CATEGORY", "").strip()

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / ".pi" / "sila-crawl"
RAW = OUT / "raw"

# Khoá nhận dạng payload đã bị mã hoá -> không đụng vào
ENCRYPTED_KEYS = {"ciphertext", "iv", "tag"}

report_lines: list[str] = []


def log(msg: str) -> None:
    print(msg)
    report_lines.append(msg)


def is_encrypted(payload) -> bool:
    """Payload mã hoá AES-GCM có dạng {index, ciphertext, iv, tag}."""
    if isinstance(payload, dict):
        if ENCRYPTED_KEYS.issubset({k for k in payload if isinstance(k, str)}):
            return True
        return any(is_encrypted(v) for v in payload.values())
    if isinstance(payload, list):
        return any(is_encrypted(v) for v in payload)
    return False


def api_get(path: str, params: dict | None = None, label: str = "") -> tuple[int, object]:
    """GET JSON. Trả (status_code, payload). Không raise với 4xx."""
    url = f"{API}{path}"
    if params:
        query = "&".join(f"{k}={urllib.parse.quote(str(v))}" for k, v in params.items())
        url = f"{url}?{query}"

    # Chỉ cho phép http/https: chặn scheme lạ (file:, ftp:, data:) lọt vào urlopen.
    scheme = urllib.parse.urlsplit(url).scheme.lower()
    if scheme not in ("http", "https"):
        return 0, {"error": f"scheme không được phép: {scheme!r}"}

    headers = {
        "Accept": "application/json",
        "User-Agent": "tnenglish-exporter/1.0 (personal data export)",
        TOKEN_HEADER: f"{TOKEN_SCHEME} {TOKEN}",
    }
    req = urllib.request.Request(url, headers=headers, method="GET")

    retries = 3
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                body = resp.read().decode("utf-8", errors="replace")
                return resp.status, _safe_json(body)
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")
            if e.code in (429, 500, 502, 503, 504) and attempt < retries - 1:
                time.sleep(1.5 * (attempt + 1))
                continue
            return e.code, _safe_json(body)
        except Exception as e:  # noqa: BLE001 - mạng lỗi thì báo gọn
            return 0, {"error": f"{type(e).__name__}: {e}"}
    return 0, {"error": "unreachable"}


def _safe_json(body: str):
    try:
        return json.loads(body)
    except json.JSONDecodeError:
        return {"_raw": body[:2000]}


def save_raw(name: str, payload) -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    safe = "".join(c if c.isalnum() or c in "-_." else "_" for c in name)
    (RAW / f"{safe}.json").write_text(
        json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8"
    )


def unwrap_list(payload) -> list:
    """Tìm list bản ghi trong response: {data:[...]}, {data:{data:[...]}} hoặc [...]."""
    if isinstance(payload, list):
        return payload
    if isinstance(payload, dict):
        for key in ("data", "items", "results", "collections"):
            if key in payload:
                inner = payload[key]
                if isinstance(inner, list):
                    return inner
                if isinstance(inner, dict):
                    return unwrap_list(inner)
    return []


def unwrap_total(payload):
    """Lấy tổng số bản ghi để biết còn trang nào nữa không."""
    if isinstance(payload, dict):
        if isinstance(payload.get("total"), int):
            return payload["total"]
        for key in ("data", "meta", "pagination"):
            if key in payload:
                found = unwrap_total(payload[key])
                if found is not None:
                    return found
    return None


def shape_of(obj, depth: int = 0, max_depth: int = 3, prefix: str = "") -> list[str]:
    """Mô tả cấu trúc object để biết field nào dùng được cho transform."""
    lines: list[str] = []
    if depth > max_depth:
        return lines
    if isinstance(obj, dict):
        for k, v in obj.items():
            t = type(v).__name__
            if isinstance(v, (dict, list)):
                lines.append(f"{'  ' * depth}{prefix}{k}: {t}")
                lines.extend(shape_of(v, depth + 1, max_depth))
            else:
                sample = str(v)
                if len(sample) > 70:
                    sample = sample[:70] + "…"
                lines.append(f"{'  ' * depth}{prefix}{k}: {t} = {sample}")
    elif isinstance(obj, list) and obj:
        lines.append(f"{'  ' * depth}[0] của list {len(obj)} phần tử:")
        lines.extend(shape_of(obj[0], depth + 1, max_depth))
    return lines


def main() -> int:
    if not TOKEN:
        print("THIẾU TOKEN.\n")
        print("Đặt biến môi trường SILA_TOKEN trước khi chạy. Ví dụ PowerShell:")
        print('  $env:SILA_TOKEN="eyJ..."; python tools\\sila_export.py')
        print("\nXem hướng dẫn lấy token ở đầu file này.")
        return 2

    log(f"API       : {API}")
    log(f"Token     : ...{TOKEN[-12:] if len(TOKEN) > 12 else '(ngắn)'}")
    log("")

    # --- Bước 1: danh mục collections, có phân trang (JSON thường) -----------
    collections: list = []
    page = 1
    total = None

    while page <= 100:
        params: dict[str, object] = {"page": page, "limit": PAGE_LIMIT}
        if CATEGORY:
            params["category"] = CATEGORY
        if page > 1:
            time.sleep(DELAY)

        status, payload = api_get("/v1/vocabulary/collections", params=params)
        log(f"[1] GET /v1/vocabulary/collections?page={page}&limit={PAGE_LIMIT}"
            + (f"&category={CATEGORY}" if CATEGORY else "")
            + f" -> HTTP {status}")

        if status == 401:
            log("    401 Unauthorized: token sai hoặc đã hết hạn. Lấy lại token rồi chạy lại.")
            _write_report()
            return 1
        if status != 200:
            log(f"    Không lấy được danh mục. Payload: {json.dumps(payload, ensure_ascii=False)[:400]}")
            _write_report()
            return 1

        save_raw(f"collections-page-{page}", payload)

        if is_encrypted(payload):
            log("    Payload mã hoá (AES-GCM) -> script không giải mã, dừng ở đây.")
            _write_report()
            return 3

        batch = unwrap_list(payload)
        if total is None:
            total = unwrap_total(payload)
        log(f"    trang {page}: {len(batch)} collection" + (f" | total={total}" if total is not None else ""))
        collections.extend(batch)

        if not batch:
            break
        if total is not None and len(collections) >= total:
            break
        if len(batch) < PAGE_LIMIT:
            break
        if len(collections) >= MAX_COLLECTIONS:
            log(f"    dừng: đạt giới hạn SILA_MAX_COLLECTIONS={MAX_COLLECTIONS}")
            break
        page += 1

    log("")
    log(f"Tổng collections lấy được: {len(collections)}")
    if collections:
        log("Cấu trúc 1 collection:")
        for line in shape_of(collections[0]):
            log("  " + line)
    log("")

    total_sets = 0
    for idx, col in enumerate(collections, 1):
        cid = col.get("id") or col.get("_id") or col.get("collectionId")
        slug = col.get("slug")
        detail_key = slug or cid
        name = col.get("name") or col.get("title") or f"collection-{detail_key}"
        log(f"[2.{idx}] {name} (slug={slug}, id={cid})")

        if detail_key is None:
            log("       bỏ qua: không xác định được slug hoặc id")
            continue

        status, detail = api_get(f"/v1/vocabulary/collections/{detail_key}", label=f"collection-{detail_key}")
        log(f"      GET /v1/vocabulary/collections/{detail_key} -> HTTP {status}")
        if status != 200:
            continue

        save_raw(f"collection-{detail_key}", detail)

        if is_encrypted(detail):
            log("      payload mã hoá -> bỏ qua (không giải mã)")
            continue

        inner = detail.get("data", detail) if isinstance(detail, dict) else detail
        sets = []
        if isinstance(inner, dict):
            for key in ("sets", "wordSets", "units", "lessons", "words", "vocabularies"):
                if isinstance(inner.get(key), list):
                    sets = inner[key]
                    log(f"      -> thấy mảng '{key}': {len(sets)} phần tử")
                    log("      cấu trúc phần tử đầu:")
                    for line in shape_of(sets[0]):
                        log("        " + line)
                    total_sets += len(sets)
                    break
        if not sets:
            log("      -> không thấy mảng set/word nào trong response")

        time.sleep(DELAY)

    log("")
    log("=== KẾT LUẬN ===")
    log(f"Collections: {len(collections)} | Sets: {total_sets}")
    if total_sets:
        log("Nội dung set là JSON thường -> gửi file trong .pi/sila-crawl/raw/ cho tôi,")
        log("tôi viết transform -> seed .sql + .json theo schema VocabularySet/WordSet/Vocabulary.")
    else:
        log("Không thấy mảng set/word trong response của /v1/vocabulary/collections/{id}.")
        log("Nghĩa là danh mục v1 chỉ trả metadata; nội dung từ nằm ở nhóm /v2/ đã mã hoá")
        log("(luồng phiên luyện tập) -> mình dừng ở đó, không viết code giải mã.")
    log(f"File thô: {RAW}")

    _write_report()
    return 0


def _write_report() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "report.txt").write_text("\n".join(report_lines), encoding="utf-8")
    print(f"\n[report] {OUT / 'report.txt'}")


if __name__ == "__main__":
    sys.exit(main())
