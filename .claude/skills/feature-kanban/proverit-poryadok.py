#!/usr/bin/env python3
# Проверка порядка строк Бахтияра в канбане (process №165): по каждому пункту целиком - даты по возрастанию,
# нет строк без срока, веха сразу после своих задач (задача после вехи не раньше её срока). Строки с чипом даты
# помечаются: Docs API их не переносит, двигать вручную пользователю.
# Вход: файл read_doc (JSON Docs API, вкладка t.0) или выгрузка Drive read_file_content (текст). Только чтение.
# Запуск: python3 -I proverit-poryadok.py <файл> [--year 2026] [--block "Канбан. Develop / Максим"]
import json, re, sys, argparse, datetime

MON = {'янв': 1, 'фев': 2, 'мар': 3, 'апр': 4, 'мая': 5, 'май': 5, 'июн': 6, 'июл': 7, 'авг': 8, 'сен': 9, 'окт': 10, 'ноя': 11, 'дек': 12}
RX_NUM = re.compile(r'(?<![\d.])(\d{1,2})\.(\d{2})(?:\.(\d{2,4}))?(?![\d.]*\d)')
RX_TXT = re.compile(r'(?<!\d)(\d{1,2})\s+(янв|фев|мар|апр|мая|май|июн|июл|авг|сен|окт|ноя|дек)[а-я]*\.?(?:\s+(\d{4}))?', re.I)

def dates_in(text):
    out = []
    for m in RX_NUM.finditer(text):
        d, mo = int(m.group(1)), int(m.group(2))
        if 1 <= d <= 31 and 1 <= mo <= 12: out.append((m.start(), d, mo, m.group(3)))
    for m in RX_TXT.finditer(text):
        out.append((m.start(), int(m.group(1)), MON[m.group(2).lower()[:3] if m.group(2).lower() != 'мая' else 'мая'], m.group(3)))
    return sorted(out)

def to_date(d, mo, y, base):
    if y: y = int(y); y = y + 2000 if y < 100 else y
    else: y = base.year + (1 if mo < base.month - 6 else 0) - (1 if mo > base.month + 6 else 0)
    try: return datetime.date(y, mo, d)
    except ValueError: return None

def para_from_json(p):
    """(текст, уровень, [(текст_куска, зачёркнут, чип)])"""
    parts = []
    for e in p.get('elements', []):
        if 'textRun' in e:
            tr = e['textRun']; parts.append((tr.get('content', ''), bool(tr.get('textStyle', {}).get('strikethrough')), False))
        elif 'dateElement' in e:
            de = e['dateElement']; pr = de.get('dateElementProperties', {})
            t = pr.get('displayText') or ''
            if not t and pr.get('timestamp'):
                ts = datetime.datetime.fromisoformat(pr['timestamp'].replace('Z', '+00:00')); t = ts.strftime('%d.%m.%Y')
            parts.append((t, bool(de.get('textStyle', {}).get('strikethrough')), True))
        elif 'richLink' in e:
            parts.append((e['richLink'].get('richLinkProperties', {}).get('title', ''), False, False))
    lvl = (p.get('bullet') or {}).get('nestingLevel', 0) if p.get('bullet') else -1
    return ''.join(x[0] for x in parts).strip(), lvl, parts

def walk_json(doc):
    if isinstance(doc.get('content'), dict): doc = doc['content']   # сохранённый ответ read_doc: {"content": {documentId, tabs…}}
    content = []
    def body_of(t):
        return t.get('documentTab', {}).get('body', {}).get('content', [])
    if 'tabs' in doc:
        tabs = doc['tabs']; t0 = next((t for t in tabs if t.get('tabProperties', {}).get('tabId') == 't.0'), tabs[0])
        content = body_of(t0)
    else:
        content = doc.get('body', {}).get('content', [])
    def rec(items):
        for c in items:
            if 'paragraph' in c: yield para_from_json(c['paragraph'])
            elif 'table' in c:
                for row in c['table'].get('tableRows', []):
                    for cell in row.get('tableCells', []): yield from rec(cell.get('content', []))
    return list(rec(content))

def walk_text(text):
    out = []
    for raw in text.splitlines():
        if not raw.strip(): continue
        ind = len(raw) - len(raw.lstrip(' \t'))
        s = raw.strip(); bullet = re.match(r'^([*\-+]|\d+\.)\s+(\[[ xX]\]\s+)?', s)
        lvl = (ind // 2 if bullet else -1)
        s2 = s[bullet.end():] if bullet else s
        # зачёркнутые куски ~~...~~ (экранированные \~ внутри не закрывают)
        parts = []; pos = 0
        for m in re.finditer(r'~~(.+?)~~', s2):
            parts.append((s2[pos:m.start()], False, False)); parts.append((m.group(1), True, False)); pos = m.end()
        parts.append((s2[pos:], False, False))
        out.append((re.sub(r'[*~\\]', '', s2).strip(), lvl, parts))
    return out

def clean(t): return re.sub(r'[*~\\]', '', t)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('file'); ap.add_argument('--year', type=int); ap.add_argument('--today')
    ap.add_argument('--block', default='Канбан. Develop / Максим'); a = ap.parse_args()
    base = datetime.date.fromisoformat(a.today) if a.today else datetime.date.today()
    raw = open(a.file, encoding='utf-8').read()
    try: doc = json.loads(raw); paras = walk_json(doc if isinstance(doc, dict) else {'body': {'content': doc}})
    except ValueError: paras = walk_text(raw)
    start = next((i for i, p in enumerate(paras) if a.block in clean(p[0])), None)
    if start is None: print(f'НЕ РАЗОБРАНО: нет блока «{a.block}»'); return 2
    # Пункт: абзац верхнего уровня (уровень 0 или не список) с последующими вложенными. Пункт Бахтияра - есть строка «Бахтияр.».
    items, cur = [], None
    for text, lvl, parts in paras[start + 1:]:
        is_head = re.match(r'^Бахтияр\.\s*\{.*\}\s*$', clean(text)) is not None   # заголовок пункта «Бахтияр. { ссылка }»
        is_line = not is_head and (clean(text).startswith('Бахтияр.') or clean(text).lstrip().startswith('['))
        if is_head or (lvl <= 0 and not is_line):
            cur = {'title': clean(text)[:70], 'lines': []}; items.append(cur); continue
        if cur is None: continue
        cur['lines'].append((text, lvl, parts))
    problems = 0; seen = 0
    for it in items:
        lines = [l for l in it['lines'] if clean(l[0]).startswith('Бахтияр.') or clean(l[0]).lstrip().startswith('[')]
        if not any(clean(l[0]).startswith('Бахтияр.') for l in lines) and not it['title'].startswith('Бахтияр.'): continue
        seen += 1; print(f'== {it["title"]}')
        prev = None; prev_txt = ''; prev_chip = False
        for text, lvl, parts in lines:
            t = clean(text); kind = 'веха' if t.lstrip().startswith('[') else 'задача'
            if parts and all(s for x, s, c in parts if x.strip()): continue   # строка закрыта (вся зачёркнута)
            live = [(x, c) for x, s, c in parts if not s]
            ds = []; chip = any(c for x, s, c in parts)
            for x, c in live:
                for _, d, mo, y in dates_in(clean(x)): ds.append(to_date(d, mo, y, base))
            ds = [d for d in ds if d]
            short = t[:80]
            if not ds:
                problems += 1; print(f'  БЕЗ СРОКА ({kind}): {short}'); continue
            d = ds[-1]
            if prev and d < prev:
                problems += 1
                print(f'  ПОРЯДОК: {d:%d.%m} раньше предыдущей {prev:%d.%m} ({prev_txt[:40]}): {short}' + (' [строка с чипом даты: API не переносит, двигать пользователю вручную]' if chip or prev_chip else ''))
            if not prev or d >= prev: prev, prev_txt, prev_chip = d, t, chip
    if not seen: print('НЕ РАЗОБРАНО: строк «Бахтияр.» не найдено'); return 2
    print(f'итог: пунктов {seen}, нарушений {problems}'); return 1 if problems else 0

if __name__ == '__main__': sys.exit(main())
