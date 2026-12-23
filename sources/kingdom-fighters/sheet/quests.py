"""Writes scripts/quests_data.luau (the quest log's story and lists, tips, names of stops, the Kingdom tour's words, what opens a stop) from the original's client: python3 quests.py KF_FOLDER"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE+'/../../../games/kingdom-fighters/scripts/quests_data.luau'
def lua(v):
    if isinstance(v, bool): return str(v).lower()
    if isinstance(v, (int, float)): return str(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list): return '{'+', '.join(map(lua, v))+'}'
    return '{'+', '.join(f'{k if re.fullmatch(r"[a-z_]+[0-9]*", k) else "["+json.dumps(k)+"]"} = {lua(x)}' for k, x in v.items() if x not in ('', None))+'}'
def obj(s): return json.loads(re.sub(r',\s*}', '}', re.sub(r'([{,]\s*)([a-z_]+):', r'\1"\2":', s)))
# Here a friend joins the game itself, not a web link.
OWN = dict(s_herald=dict(text='Friends who join your game share this Kingdom. The Herald shows who is here and gathers a party.'),
    f_link=dict(title='Ask a friend along', text='Ask a friend who is in your Kingdom into your party. You then go out together.'))
def main(kf):
    src = open(kf+'/next/src/modes/quest_data.ts').read(); guide = open(kf+'/next/src/modes/guidance.ts').read(); lists = []
    for l in src.split('\n'):
        l = l.strip()
        if m := re.search(r'id: ("[a-z]+"), name: ("[^"]+"), blurb: ("[^"]+")', l): lists.append(dict(id=json.loads(m[1]), name=json.loads(m[2]), blurb=json.loads(m[3]), quests=[]))
        elif l.startswith('q("'):
            a = json.loads('['+re.sub(r'\{.*\}', lambda m: json.dumps(obj(m[0])), l[2:l.rindex(')')])+']'); k = 'id title text hint goal key target spot gold'.split()
            lists[-1]['quests'].append({**dict(zip(k, a)), **(a[9] if len(a) > 9 else {}), **OWN.get(a[0], {})})
    names = obj('{'+re.search(r'NAMES: Record<string, string> = \{(.*?)\};', guide, re.S)[1]+'}'); tips = obj('{'+re.search(r'TIPS: Record<string, string> = \{(.*?)\};', guide, re.S)[1]+'}')
    tour = {k.lower(): json.loads('"'+v.replace("\\'", "'").replace('"', '\\"')+'"') for k, v in re.findall(r"static readonly ((?:WELCOME|FINISH|FIRST|SKIPPED)\w*): any = '((?:[^'\\]|\\.)*)';", open(kf+'/next/src/game/kingdom_tour.ts').read())}
    rules = {m[0]: dict(quest=m[1], level=5 if m[2] == 'OPEN_ALL_LEVEL' else int(m[2]), hint=m[3]) for m in re.findall(r'(\w+): \{ quest: "(\w*)", level: (\w+), hint: "([^"]+)"', open(kf+'/next/src/modes/stop_reveal.ts').read())}; assert len(tour) == 10 and len(rules) == 7, (len(tour), len(rules))
    n = [len(l['quests']) for l in lists]; assert n[0] == 21 and len(n) == 8, n
    with open(OUT, 'w') as f:
        f.write('-- world: none\n-- Made by sources/kingdom-fighters/sheet/quests.py. Do not edit.\nreturn {lists = {\n')
        for l in lists: f.write(f'{{id = "{l["id"]}", name = {lua(l["name"])}, blurb = {lua(l["blurb"])}, quests = {{\n'+''.join('    '+lua(q)+',\n' for q in l['quests'])+'}},\n')
        f.write('},\nnames = '+lua(names)+',\ntips = '+lua(tips)+',\ntour = '+lua(tour)+',\nclosed = '+lua(rules)+'}\n')
    print('quests', n)
if __name__ == '__main__': main(sys.argv[1])
