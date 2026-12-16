"""Разбивает постановку (Markdown) на файлы разделов и оглавление (process.md №88).

Исходный файл не меняется. Разделы режутся по заголовкам «## » и «### »
(вне блоков кода). Каждый файл раздела начинается с заголовка родительского
раздела «## », чтобы было понятно, откуда он. Оглавление `00-oglavlenie.md`
хранит SHA256 исходника: `--check` говорит, устарела ли разбивка.

Запуск:
  python razbit-postanovku.py <постановка.md> [--out <папка>]
  python razbit-postanovku.py <постановка.md> --check
Папка по умолчанию: <папка постановки>/razdely/<имя файла без .md>/
"""
import hashlib
import re
import sys
from pathlib import Path

TRANSLIT = dict(zip(
    "абвгдеёжзийклмнопрстуфхцчшщъыьэюя",
    ["a", "b", "v", "g", "d", "e", "e", "zh", "z", "i", "j", "k", "l", "m", "n", "o", "p",
     "r", "s", "t", "u", "f", "h", "c", "ch", "sh", "sch", "", "y", "", "e", "yu", "ya"]))
# Заголовки без номера раздела в конце постановки - поправки к другим разделам.
POPRAVKA = re.compile(r"^#{2,3} ([\d.]+ )?(Уточнени|Сведени|Стендов|Результаты П-Т|П-Т|Дополнени)", re.I)
INDEX = "00-oglavlenie.md"


def slug(text, limit=40):
    out = "".join(TRANSLIT.get(c, c) for c in text.lower())
    out = re.sub(r"[^a-z0-9]+", "-", out).strip("-")
    return out[:limit].rstrip("-") or "razdel"


def split(lines):
    """Возвращает список (заголовок, родительский ##, строки)."""
    parts, cur, parent, fence = [], ["Введение", None, []], None, False
    for line in lines:
        if line.lstrip().startswith(("```", "~~~")):
            fence = not fence
        m = None if fence else re.match(r"^(#{2,3}) ", line)
        if m:
            if m.group(1) == "###" and parent and cur[1] is None and cur[0] == parent.rstrip("\r\n"):
                # вступление «## » перед первым «### » идёт в первый подраздел
                cur = [line.rstrip("\r\n"), parent, cur[2] + [line]]
                continue
            if any(x.strip() for x in cur[2]):
                parts.append(tuple(cur))
            if m.group(1) == "##":
                parent = line
                cur = [line.rstrip("\r\n"), None, [line]]
            else:
                cur = [line.rstrip("\r\n"), parent, ([parent] if parent else []) + [line]]
            continue
        cur[2].append(line)
    if cur[2]:
        parts.append(tuple(cur))
    return parts


def main(argv):
    if not argv or argv[0].startswith("-"):
        print(__doc__)
        return 2
    src = Path(argv[0])
    data = src.read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    if "--out" in argv and argv.index("--out") + 1 >= len(argv):
        print("после --out нужна папка")
        return 2
    out = Path(argv[argv.index("--out") + 1]) if "--out" in argv else src.parent / "razdely" / src.stem
    if "--check" in argv:
        idx = out / INDEX
        ok = idx.exists() and sha in idx.read_text(encoding="utf-8")
        print("актуально" if ok else f"устарело: перезапустить без --check ({out})")
        return 0 if ok else 1
    lines = data.decode("utf-8-sig").splitlines(keepends=True)
    title = next((l.strip("# \n") for l in lines if l.startswith("# ")), src.stem)
    out.mkdir(parents=True, exist_ok=True)
    if any(out.glob("*.md")) and not (out / INDEX).exists():
        print(f"в {out} есть .md без {INDEX}: это не папка разбивки, ничего не удалено")
        return 2
    for old in out.glob("*.md"):
        old.unlink()
    rows = []
    for n, (head, _parent, body) in enumerate(split(lines), start=1):
        name = f"{n:02d}-{slug(head.lstrip('# '))}.md"
        text = f"<!-- из {src.name}, sha256 {sha[:12]}; не править, правится исходник -->\n" + "".join(body)
        (out / name).write_text(text, encoding="utf-8")
        kind = "поправка" if POPRAVKA.match(head) else "раздел"
        rows.append(f"| [{name}]({name}) | {head.lstrip('# ').replace('|', '/')} | {len(text.encode()) / 1024:.1f} | {kind} |")
    index = [
        f"# Оглавление: {title}\n\n",
        f"Исходник: `{src.name}`, {len(data) / 1024:.0f} КБ, sha256 `{sha}`.\n",
        "Разбивка — копия для чтения по частям (process.md №88): править только исходник и перезапускать скрипт.\n",
        "«поправка» — дописанные уточнения к другим разделам: читать вместе с нужными разделами, пока они не внесены в сами разделы (№89).\n\n",
        "| Файл | Раздел | КБ | Вид |\n|---|---|---|---|\n",
        "\n".join(rows) + "\n",
    ]
    (out / INDEX).write_text("".join(index), encoding="utf-8")
    print(f"{len(rows)} файлов в {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
