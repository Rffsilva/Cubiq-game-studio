"""The original's Glossary (next/src/ui/data/glossary.json) as paragraphs for the reading screen -> scripts/menu_glossary.luau."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); KF = os.environ.get('KF', '/home/user/kingdomfighters')
g = json.load(open(KF+'/next/src/ui/data/glossary.json')); plain = lambda t: re.sub(r'  +', ' ', re.sub(r'\[/?[a-z_]+([ =][^\]]*)?\]', '', re.sub(r'\[img[^\]]*\].*?\[/img\]', ' ', t or ''))).strip()
def icon(s):
    if not s: return ''
    if s.startswith('stat:'): return 'stat/'+dict(strength='stat_str', intelligence='stat_int', dexterity='stat_pre', spirit='stat_spi').get(s[5:], 'stat_str')
    if s.startswith('status:'): return 'status/'+s[7:]
    return {'art/castle/map_table': 'menu/kingdom'}.get(s, 'cards/mark_up' if s.startswith('ui/') else s)
def words(p):
    out = []
    for b in p['blocks']:
        k = b['kind']; t = plain(b.get('text')); h = plain(b.get('title'))
        if k == 'heading': h and out.append('#'+h)
        elif k == 'buff_rows': out += [f"{r['name']}: {' / '.join(r['chips'])}" for r in g['buffs']]
        elif k == 'attribute_rows':
            for a in g['attributes']: out.append('#'+a['name']); out += [f"{r['name']}: {plain(r['text'])} ({' / '.join(r['chips'])})" for r in a['rows']]
        elif k == 'lands': out += [f"{l['name']}, levels {l['levels'][0]} to {l['levels'][1]}. Field bosses: {', '.join(x['name'] for x in l['bosses'])}. God: {l['god'] or 'none'}." for l in g['lands']]
        elif t or h: out.append(f'{h}: {t}' if h and t else h or t)
    return out
q = lambda s: json.dumps(s, ensure_ascii=False)
out = ['-- world: none', "-- Made by sources/kingdom-fighters/ui/glossary.py. Do not edit.", 'return {']
for gr in g['groups']:
    out.append('{name=%s, parts={' % q(gr['name']))
    for i in gr['parts']: p = g['parts'][i]; out.append('{title=%s, icon=%s, text={%s}},' % (q(p['title']), q(icon(p['icon'])), ',\n'.join(q(t) for t in words(p))))
    out.append('}},')
open(HERE+'/../../../games/kingdom-fighters/scripts/menu_glossary.luau', 'w').write('\n'.join(out)+'\n}\n')
