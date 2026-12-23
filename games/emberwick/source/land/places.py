"""Collects every part's PLACES into out/places.json (the game's things and where they stand)."""
import sys, json, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import terrain
from canvas import World
class Quiet(World):
    def put(s, *a, **k): pass
def get(part):
    M = __import__(part)
    if part in ('cliffs', 'tower'): M.build(Quiet())
    if part == 'nature': return json.load(open('/tmp/nature-places.json'))
    return M.PLACES
if __name__ == '__main__':
    part = sys.argv[1]; json.dump(get(part), open(f'{os.path.dirname(os.path.abspath(__file__))}/../out/places_{part}.json', 'w'), default=float, indent=0); print(part, 'ok')
