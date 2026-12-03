import json, sys, os
sys.stdout.reconfigure(encoding='utf-8')
d = sys.argv[1]; sp = sys.argv[2]

def names(path):
    t = open(path, encoding='utf-8-sig').read()
    j = json.loads(t)
    r = j.get('result', j)
    return sorted(x['name'] for x in r.get('tools', []))

sets = {}
for k, p in [('bp_cloud', os.path.join(sp, 'tools-list-1119.json')), ('zup_cloud', os.path.join(sp, 'tools-zup.json')),
             ('ut', os.path.join(d, 'tools-ut.json')), ('unf', os.path.join(d, 'tools-unf.json')), ('zup', os.path.join(d, 'tools-zup.json'))]:
    try:
        sets[k] = set(names(p))
    except Exception as e:
        print(k, 'ERR', e); sets[k] = set()
    print(k, len(sets[k]))
bp = sets['bp_cloud']
for k in ['ut', 'unf', 'zup']:
    print(f'== {k}: нет из БП ({len(bp - sets[k])}):', ', '.join(sorted(bp - sets[k])))
    print(f'   {k}: нет в БП:', ', '.join(sorted(sets[k] - bp)))
print('== zup local vs zup cloud: только локально:', ', '.join(sorted(sets['zup'] - sets['zup_cloud'])), '| только облако:', ', '.join(sorted(sets['zup_cloud'] - sets['zup'])))
need = ['get_objects_by_filters', 'get_object_by_uid', 'run_report']
for k in ['ut', 'unf', 'zup']:
    print(k, {n: (n in sets[k]) for n in need})
