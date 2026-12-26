#!/usr/bin/env python3
"""Parse halaman Fragrantica "Notes" yang disimpan manual (Ctrl+S) menjadi
katalog JSON lokal.

Pemakaian:
    python3 tool/notes/parse_notes.py [assets/datas/Notes.html] [assets/notes/notes.json]

Output: daftar grup -> notes, masing-masing dengan id, nama, slug, URL gambar
sumber, dan path aset lokal (assets/notes/img/<id>.jpg).
"""
import html
import json
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/datas/Notes.html")
OUT = Path(sys.argv[2] if len(sys.argv) > 2 else "assets/notes/notes.json")

GROUP_RE = re.compile(
    r'id="groupnotes_group_(\d+)_title".*?<h2[^>]*>(.*?)</h2>', re.S
)
NOTE_RE = re.compile(
    r'<a\s+href="(?:https://www\.fragrantica\.com)?/notes/([^"]+?)-(\d+)\.html"'
    r'[^>]*>\s*<img\s+src="([^"]+)"[^>]*?alt="([^"]*)"',
    re.S,
)


def clean(text: str) -> str:
    text = re.sub(r"<[^>]+>", "", text)
    return re.sub(r"\s+", " ", html.unescape(text)).strip()


def main() -> None:
    source = SRC.read_text(encoding="utf-8")
    groups = [(m.start(), int(m.group(1)), clean(m.group(2)))
              for m in GROUP_RE.finditer(source)]
    if not groups:
        sys.exit("Tidak ada grup notes ditemukan. Apakah file HTML benar?")

    result = []
    seen = set()
    for i, (start, number, title) in enumerate(groups):
        end = groups[i + 1][0] if i + 1 < len(groups) else len(source)
        chunk = source[start:end]
        notes = []
        for m in NOTE_RE.finditer(chunk):
            slug, note_id, img, alt = m.groups()
            note_id = int(note_id)
            if note_id in seen:
                continue
            seen.add(note_id)
            notes.append({
                "id": note_id,
                "name": clean(alt) or clean(slug.replace("-", " ")),
                "slug": slug,
                "image": f"assets/notes/img/{note_id}.jpg",
                "sourceImage": img.split("?")[0],
            })
        result.append({
            "id": number,
            "name": title.title(),
            "notes": notes,
        })

    OUT.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "source": "https://www.fragrantica.com/ingredients-search/?display=old",
        "groups": result,
    }
    OUT.write_text(json.dumps(payload, ensure_ascii=False, indent=1),
                   encoding="utf-8")
    total = sum(len(g["notes"]) for g in result)
    for g in result:
        print(f"  {g['id']:>2}. {g['name']:<45} {len(g['notes']):>4} notes")
    print(f"Total {total} notes -> {OUT}")


if __name__ == "__main__":
    main()
