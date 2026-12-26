#!/usr/bin/env python3
"""Mengunduh gambar notes (120x120, varian "t.") ke assets/notes/img/<id>.jpg
berdasarkan katalog assets/notes/notes.json.

Pemakaian:
    python3 tool/notes/download_images.py

- File yang sudah ada dilewati, jadi aman dijalankan ulang.
- Pakai jumlah koneksi kecil + jeda supaya tidak membebani server.
"""
import json
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

CATALOG = Path("assets/notes/notes.json")
WORKERS = 4
DELAY = 0.15
UA = "Mozilla/5.0 (X11; Linux x86_64) FragranticaMerge-personal/1.0"


def candidates(note):
    base = "https://fimgs.net/mdimg/sastojci"
    return [f"{base}/t.{note['id']}.jpg", f"{base}/m.{note['id']}.jpg"]


def is_jpeg_or_png(data: bytes) -> bool:
    return data[:3] == b"\xff\xd8\xff" or data[:4] == b"\x89PNG"


def fetch(note):
    dest = Path(note["image"])
    if dest.exists() and dest.stat().st_size > 0:
        return note["id"], "skip"
    for url in candidates(note):
        for attempt in range(3):
            try:
                req = urllib.request.Request(url, headers={"User-Agent": UA})
                with urllib.request.urlopen(req, timeout=20) as resp:
                    data = resp.read()
                if not is_jpeg_or_png(data):
                    break  # bukan gambar (mis. halaman challenge) -> varian lain
                dest.write_bytes(data)
                time.sleep(DELAY)
                return note["id"], "ok"
            except urllib.error.HTTPError as e:
                if e.code == 404:
                    break
                if e.code in (403, 429):
                    return note["id"], f"blocked {e.code}"
                time.sleep(1 + attempt)
            except Exception:  # noqa: BLE001
                time.sleep(1 + attempt)
    return note["id"], "fail"


def main():
    data = json.loads(CATALOG.read_text(encoding="utf-8"))
    notes = [n for g in data["groups"] for n in g["notes"]]
    Path("assets/notes/img").mkdir(parents=True, exist_ok=True)

    stats = {"ok": 0, "skip": 0, "fail": 0, "blocked": 0}
    failed = []
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = [pool.submit(fetch, n) for n in notes]
        for i, fut in enumerate(as_completed(futures), 1):
            note_id, status = fut.result()
            key = status.split()[0]
            stats[key] = stats.get(key, 0) + 1
            if key in ("fail", "blocked"):
                failed.append((note_id, status))
            if key == "blocked" and stats["blocked"] >= 5:
                print("Server menolak permintaan (403/429). Berhenti.")
                pool.shutdown(cancel_futures=True)
                break
            if i % 200 == 0:
                print(f"{i}/{len(notes)} {stats}", flush=True)

    print(f"Selesai: {stats}")
    if failed:
        print("Gagal:", failed[:30])
        sys.exit(1)


if __name__ == "__main__":
    main()
