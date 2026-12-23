"""recast.py PROJECT: takes the colours of the old voxel cast out of a project's materials.toml, before the cast is made again.
Needs an engine that hands freed ids out again (see README)."""
import re, sys
f = sys.argv[1]+'/materials.toml'; s = open(f).read(); parts = re.split(r'(?m)^(?=\[\[material\]\])', s)
C = 'wick etta oda maren pip hob bram tam soot mothking husk vane bellringer cinder moth spitter gloomling'.split()
rx = re.compile(r'description = "a colour of the model (%s)(_x\d|_fine)?"' % '|'.join(C)); keep = [p for p in parts if not rx.search(p)]
open(f, 'w').write(''.join(keep)); print(len(parts), 'to', len(keep))
