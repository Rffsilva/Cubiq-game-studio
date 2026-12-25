"""Writes both fighters as Clay text into ../models: python3 bodies/build.py [FOLDER]"""
import os,sys
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from akari import akari
from toru import toru
out=sys.argv[1] if len(sys.argv)>1 else os.path.join(HERE,'..','models')
os.makedirs(out,exist_ok=True)
for name,make in (('akari',akari),('toru',toru)):
    for mood,end in (('set',''),('shout','_shout')):
        # the first line names the model: each face is one of its own
        text=make(mood).replace(f'model {name} ',f'model {name}{end} ',1)
        open(f'{out}/{name}{end}.clay','w').write(text)
        print(f'{name}{end}.clay',len(text.splitlines()),'lines')
