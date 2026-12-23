"""The original's looks (art/style/effects.tres, docs/content/skill-stages.md) as scripts/fx_looks.luau: python3 looks.py [KF]"""
import os, re, sys
KF = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('KF', '/home/user/kingdomfighters')
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE+'/../../../games/kingdom-fighters/scripts/fx_looks.luau'
t = open(KF+'/art/style/effects.tres').read(); D = {}
for m in re.finditer(r'^([a-z_]+) = \{(.*?)^\}', t, re.S | re.M): D[m[1]] = dict(re.findall(r'&"([a-z0-9_]+)": &"([a-z0-9_]+)"', m[2]))
arche, stage = {}, {}
for l in open(KF+'/docs/content/skill-stages.md'):
    c = [x.strip() for x in l.split('|')]; i = re.search(r'\(`([a-z0-9_]+)`\)', l)
    if len(c) > 8 and i:
        k = [x for x in c if re.fullmatch(r'(might|arcane|hunt|faith|wild)_\w+|hourglass|constellation|tempest|quarry|new_moon', x)]
        if k: stage[i[1]] = k[0]
        if c[2] in 'barbarian wizard ranger cleric gladiator crusader druid assassin scholar monk'.split(): arche[i[1]] = c[2]
S = dict(el=D['elements'], shot=D['projectile_shapes'], area=D['area_shapes'], melee=D['melee_shapes'], reach=D['reach_shapes'], buff=D['buff_types'], status=D['status_types'], arche=arche, stage=stage)
q = lambda d: '{'+','.join(f'{k}="{v}"' if re.match(r'[a-z_]\w*$', k) and k not in ('end', 'and', 'or', 'not', 'do', 'in') else f'["{k}"]="{v}"' for k, v in sorted(d.items()))+'}'
open(OUT, 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/effects/looks.py from the original\'s effect looks. Do not edit.\nreturn {\n'+''.join(f'{k}={q(v)},\n' for k, v in S.items())+'}\n')
print({k: len(v) for k, v in S.items()})
