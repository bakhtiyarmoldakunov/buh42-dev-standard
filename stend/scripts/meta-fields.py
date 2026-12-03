# Поля конфигурации CRM, где могут лежать внешние адреса/секреты: строки с "говорящим" именем и все ХранилищеЗначения.
import os, re, sys
root = sys.argv[1]
name_rx = re.compile(r'(?i)http|ws|сервер|хост|host|url|адрес|port|порт|токен|token|парол|passw|логин|login|ключ|key|secret|секрет|webhook|вебхук|endpoint|api|smtp|pop|imap|chat|чат|бот|bot|sms|смс|прокси|proxy|client|клиент|guid|учетн|доступ|авториз|oauth|refresh|bearer|domain|домен|ftp|site|сайт|телеграм|telegram|почт|mail|ссылк|link|uri|path|путь|размещ')
out = []
def fields(xml):
    # (имя, типы) реквизитов/измерений/ресурсов/самого значения константы
    res = []
    for m in re.finditer(r'<(Attribute|Dimension|Resource)\b.*?</\1>', xml, re.S):
        blk = m.group(0)
        n = re.search(r'<Name>([^<]+)</Name>', blk)
        if not n or blk.count('<Name>') > 1 and '<TabularSection' in blk: continue
        types = re.findall(r'<v8:Type>([^<]+)</v8:Type>', blk.split('</Type>')[0]) if '<Type>' in blk else []
        res.append((n.group(1), types))
    return res
for kind, folder in (('Константа', 'Constants'), ('Справочник', 'Catalogs'), ('РегистрСведений', 'InformationRegisters')):
    d = os.path.join(root, folder)
    for f in sorted(os.listdir(d)):
        if not f.endswith('.xml'): continue
        xml = open(os.path.join(d, f), encoding='utf-8-sig').read()
        obj = f[:-4]
        if kind == 'Константа':
            types = re.findall(r'<v8:Type>([^<]+)</v8:Type>', xml)
            if any('ValueStorage' in t for t in types) or any(t == 'xs:string' for t in types):
                out.append(f'{kind}\t{obj}\t\t{"|".join(types)}')
            continue
        # табличные части пропускаем (вырезаем)
        xml2 = re.sub(r'<TabularSection\b.*?</TabularSection>', '', xml, flags=re.S)
        for n, types in fields(xml2):
            if any('ValueStorage' in t for t in types) or (any(t == 'xs:string' for t in types) and name_rx.search(n)):
                out.append(f'{kind}\t{obj}\t{n}\t{"|".join(types)}')
open(sys.argv[2], 'w', encoding='utf-8-sig').write('\n'.join(out))
