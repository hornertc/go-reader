"""Compile compact offline reference tables from public JSON files in .build."""
from pathlib import Path
import collections, json, re
def load(k):
    return json.loads(Path('.build',k+'.json').read_text())
gm=load('gm')
ranks=[{p['speciesId']:i for i,p in enumerate(load(k),1)} for k in ('1500','2500','10000')]
# Extract the numeric array as data. Never execute downloaded source.
source=Path('.build/pvpoke-levels.js').read_text()
levels=json.loads(re.search(r'var cpms\s*=\s*(\[[0-9.,\s]+\])',source).group(1))[:99]
assert len(levels)==99 and all(a<b for a,b in zip(levels,levels[1:]))
moves={m['name']:m for k in ('fast_moves','charged_moves') for m in load(k)}
pools={(p['pokemon_id'],p['form'].lower()):p for p in load('current_pokemon_moves')}
bytype=collections.defaultdict(list)
table={}
for p in gm['pokemon']:
    key=p['speciesId']
    if key.endswith('_shadow') or '_mega' in key or not p.get('released'):continue
    stats=[p['baseStats'][k] for k in ('atk','def','hp')]
    table[key]=dict(dex=p['dex'],name=p['speciesName'],stats=stats,
        next=p.get('family',{}).get('evolutions',[]),
        ranks=[r.get(key) for r in ranks],shadow=[r.get(key+'_shadow') for r in ranks],
        elite=p.get('eliteMoves',[]))
    pool=pools.get((p['dex'],key.partition('_')[2] or 'normal'))
    if not pool:continue
    best={}
    for f in pool['fast_moves']+pool['elite_fast_moves']:
        for c in pool['charged_moves']+pool['elite_charged_moves']:
            if f not in moves or c not in moves:continue
            x,y=moves[f],moves[c]
            t=x['type']
            if t!=y['type'] or t.lower() not in p['types'] or x['energy_delta']<=0:continue
            count=-y['energy_delta']/x['energy_delta']
            power=(x['power']*count+y['power'])/(x['duration']*count+y['duration'])
            best[t]=max(best.get(t,(0,'','')),(power*(stats[0]+15),f,c))
    for t,(power,f,c) in best.items():
        bytype[t].append((power,key,f,c))
for t,entries in bytype.items():
    for i,(_,key,f,c) in enumerate(sorted(entries,reverse=True)[:10],1):
        table[key].setdefault('raid',[]).append(f'{t} #{i}')
Path('data/battle.json').write_text(json.dumps(dict(date=gm['timestamp'],levels=levels,forms=table),separators=(',',':')))
