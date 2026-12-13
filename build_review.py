"""Bundle an offline review with the Mac app or build a separate local report."""
import csv,json,sys,html
from pathlib import Path
from criteria import special_tags, REGIONAL

def database():
    d=json.loads(Path('data/battle.json').read_text())
    dex={}
    for p in csv.DictReader(Path('data/pokemon_species.csv').read_text().splitlines()):
        n=int(p['id'])
        area='Hisui' if 899<=n<=905 else 'Kanto Johto Hoenn Sinnoh Unova Kalos Alola Galar Paldea'.split()[int(p['generation_id'])-1]
        dex[n]=dict(name=p['identifier'].replace('-',' ').title(),region=area,
            family=p['evolution_chain_id'],parent=int(p['evolves_from_species_id'] or 0),
            tags=special_tags(p),regional=n in REGIONAL)
    d['dex']=dex
    return d

def build(target,inputs=()):
    page=Path('cleanup.html').read_text()
    for token,value in [('/*ENGINE*/',Path('cleanup.js').read_text()),('/*UI*/',Path('cleanup_ui.js').read_text()),
                        ('LICENSE_TEXT',html.escape(Path('data/PvPoke-LICENSE.txt').read_text() + '\n\n' + Path('data/PokeAPI-LICENSE.txt').read_text())),
                        ('REFERENCE_DATA',json.dumps(database(),separators=(',',':')).replace('<',r'\u003c')),
                        ('INITIAL_CSV',json.dumps([Path(f).read_text(encoding='utf-8-sig') for f in inputs]).replace('<',r'\u003c'))]:
        page=page.replace(token,value)
    Path(target).write_text(page)

if __name__=='__main__':
    build(sys.argv[1],sys.argv[2:])
