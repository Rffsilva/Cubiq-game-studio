"""go(project, [steps]) plays a list of steps: '=lua' runs a line of Luau (p is the player), a number waits ticks, 'x.jpg' takes a picture, a function gets the Play."""
import os, sys, time; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../ui', HERE+'/../lib']
import see
from pt import Play
def go(project, steps, bot='ana'):
    lua=[s for s in steps if isinstance(s,str) and s[0]=='=']; see.write(project,[l[1:] for l in lua]); p=Play(project); k=0; p.step(10); time.sleep(2.2); p.step(20)
    for s in steps:
        if isinstance(s,str) and s[0]=='=': k+=1; p.say(f'/run {k}',3)
        elif isinstance(s,int): p.step(s)
        elif isinstance(s,str): p.view(s)
        else: s(p)
    return p
