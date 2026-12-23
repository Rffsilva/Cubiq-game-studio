"""Tests goblins, skeletons and orcs in a copy: python3 test.py [clips] [fight] [line OUT_DIR]. clips: every unit gets its own rig and
every action a clip it has; fight: bosses that lose what they hold; line: a picture of each race at its real size."""
import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE+'/../test', HERE+'/../lib']
from pt import Play
copy = subprocess.check_output([HERE+'/../test/copy.sh', 'beasts1'], text=True).strip(); open(copy+'/scripts/b1_test.luau', 'w').write(open(HERE+'/test.luau').read())
p = Play(copy)
try:
    if 'clips' in sys.argv: p.say('b1 clips', 240)
    if 'fight' in sys.argv: p.say('b1 fight', 300)
    if 'line' in sys.argv:
        out = sys.argv[sys.argv.index('line')+1]; os.makedirs(out, exist_ok=True)
        for i, r in enumerate(('goblin', 'skeleton', 'orc')):
            p.m.call('play_step', dict(ticks=2, inputs=[dict(bot=p.bot, chat='b1 line '+r)])); p.step(130)
            p.view(f'{out}/{r}s.jpg', 1280, 720, dict(position=[200, 7.5, 1489], look_at=[200, 1.3, 1504]) if r == 'goblin' else dict(position=[200, 8.5, 1486], look_at=[200, 2, 1504])); p.say('b1 clear', 5)
finally: p.close(); os.remove(copy+'/scripts/b1_test.luau')
