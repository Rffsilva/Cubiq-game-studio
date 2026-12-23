"""Writes the game's saved play tests (games/kingdom-fighters/tests/play/*.json); `tools/cubiq check games/kingdom-fighters` plays them."""
import json, os
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../../games/kingdom-fighters/tests/play/'
def w(ticks, *inputs): return dict(ticks=ticks, inputs=list(inputs)) if inputs else dict(ticks=ticks)
def click(bot, *ids): return [w(5, dict(bot=bot, click=i)) for i in ids]
def tap(bot, control, ticks=8): return [w(3, dict(bot=bot, controls={control: True})), w(ticks, dict(bot=bot, controls={control: False}))]
def to(bot, x, z, ticks=10): return [w(ticks, dict(bot=bot, cheat=dict(teleport=[x, .1, z])))]
def fighter(bot, letters='Al', tile=1): return click(bot, 'm1', f't{tile}', *['go'] * 5, 'key_clear', *['key_' + c for c in letters.upper()], 'go') + [w(30)]
def shows(bot, text): return dict(expect='hud', bot=bot, contains=text)
def clicked(bot, id): return dict(expect='event', event='ui_click', trigger=id, bot=bot)
FINE = dict(expect='no_errors')
START = [w(60)]
def save(name, text, bots, steps, *expect):
    os.makedirs(OUT, exist_ok=True)
    json.dump(dict(description=text, world='kingdom', bots=bots, steps=steps, expect=[FINE, *expect]), open(OUT + name + '.json', 'w'), indent=1)
save('first-fighter', 'A new player makes a fighter by the title\'s buttons and stands in the courtyard with the first quest', ['ana'], START + fighter('ana', 'Alda') + [w(60)] + tap('ana', 'character'),
     clicked('ana', 'go'), clicked('ana', 'key_A'), shows('ana', 'Alda'))
save('stops', 'Walk up to the Armory, the Trainer and the Dungeon gate and open them with the use key', ['ana'],
     START + fighter('ana') + to('ana', -29.8, 7.4) + tap('ana', 'use') + click('ana', 'close') + to('ana', -16.6, 8.6) + tap('ana', 'use') + click('ana', 'close') + to('ana', 24.4, 29.4) + tap('ana', 'use'),
     clicked('ana', 'close'), shows('ana', 'The Descent'))
save('crypt', 'Go down into Crypt 1 by the gate and fight the first room with the real buttons', ['ana'],
     START + fighter('ana') + to('ana', 24.4, 29.4) + tap('ana', 'use') + click('ana', 'k1', 'k1') + [w(150)] + [s for _ in range(12) for s in tap('ana', 'combo', 12)],
     shows('ana', 'Champions'), shows('ana', 'Reach the exit gate'))
save('survivor', 'Take the Survive door and stay a while', ['ana'],
     START + fighter('ana', tile=2) + to('ana', -29.6, 25) + tap('ana', 'use') + click('ana', 'k1') + [w(150)] * 3,
     clicked('ana', 'k1'), shows('ana', 'Kills'))
save('party', 'Ana asks Ben along by the party menu, Ben says yes, both go down together', ['ana', 'ben'],
     START + fighter('ana', 'Ana') + fighter('ben', 'Ben', 2) + [w(8, dict(bot='ana', act='menu'))] + click('ana', 'm_party', 'r2x') + click('ben', 'a_b1') + [w(8, dict(bot='ana', act='menu'))] * 2 + to('ana', 24.4, 29.4) + tap('ana', 'use') + click('ana', 'k1', 'k1') + [w(150)],
     clicked('ben', 'a_b1'), shows('ana', 'Champions'), shows('ben', 'Champions'))
