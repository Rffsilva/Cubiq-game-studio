"""The words, screens, quests, scenes and particle effects of Emberwick, as data."""
def N(id, who, text, *choices): return dict(id=id, speaker=who, text=text, choices=[dict(zip(('text', 'goto', 'if', 'set'), c)) for c in choices] or [])
def D(start, *nodes):
    for n in nodes:
        for c in n['choices']:
            for k in ('if', 'set'):
                if c.get(k) is None: c.pop(k, None)
    by = {n['id']: n for n in nodes}; seen = set(); starts = []     # scripts open a talk at other nodes too
    def walk(i):
        if i in seen or i not in by: return
        seen.add(i)
        for c in by[i]['choices']: walk(c.get('goto', 'end'))
    walk(start)
    for n in nodes:
        if n['id'] not in seen: starts.append(n['id']); walk(n['id'])
    return dict(start=start, starts=starts, nodes=list(nodes))
B, E, H, O, P, T, M = 'Bram', 'Etta', 'Hob', 'Sister Oda', 'Pip', 'Tam', 'Maren'
DIALOGUES = dict(
 bram=D('first',
  N('first', B, "Wick! By the tide, child, you fell past my window an hour ago. I had you down as a gull.", ("What happened to the light?", 'light'), ("Where is Maren?", 'maren')),
  N('light', B, "The Moth King came in off the reef and drank it. Three flames made that light, and his creatures carried them off: one to Low Wick, one to Rootdeep, one up to Windspire.", ("Then I will fetch them back.", 'plan'), ("Where is Maren?", 'maren')),
  N('maren', B, "Up there with him. She barred the keepers' gate behind her. It takes the three flames to open it again.", ("Then I need the flames.", 'plan')),
  N('plan', B, "Start with the tide flame. North to the standing stones, then west to Low Wick. The water is black tonight, so stay on the roofs. And light every lamp you pass. They remember you.", ("I will.", 'end')),
  N('again', B, "West from the standing stones, over the roofs of Low Wick. Listen for the bell, and then walk softly.", ("Any advice for a fight?", 'fight'), ("Goodbye.", 'end')),
  N('fight', B, "Three blows with the pole, the last one heavy. Roll out of the way when they rear up. And the lantern spits fire, if you ask it nicely.", ("Thanks, Bram.", 'end')),
  N('tide', B, "You are carrying the tide in a lantern. I have fished this harbour fifty years and never once been able to walk home over it. Rootdeep next: the east bridge is down, but that will not stop you now.", ("Tell me about the bellringer.", 'ringer'), ("I will go east.", 'end')),
  N('ringer', B, "Joss. My brother. He went back for the bell. Thank you for letting him put it down.", ("I am sorry, Bram.", 'end')),
  N('blast', B, "I felt that in the pier! Whatever you have in there, point it at the rocks on the cliff road and not at my boat.", ("To Windspire, then.", 'end')),
  N('gale', B, "Three flames. Look at you. The gate is north, under the lighthouse. Tell Maren the kettle is on.", ("I will tell her.", 'end')),
  N('gate', B, "The gate is open? Then why are you talking to an old man? Go on up.", ("On my way.", 'end')),
  N('dawn', B, "Would you look at that. Fifty years I have called it 'the light', as if there was only the one.", ("Good morning, Bram.", 'end'))),
 etta=D('first',
  N('first', E, "Shut the door, you are letting the dark in! Oh. There is no door on that side. Wick, love, when did you last eat?", ("Before the fall.", 'eat'), ("I have to go, Etta.", 'eat')),
  N('eat', E, "Then you will take these. Honey buns. Eat one when it hurts, and I will see that every lamp you rest at has more waiting. Do not ask how. Bakers have ways.", ("Thank you, Etta.", 'end')),
  N('again', E, "Still warm? Good. The oven is the last honest fire in this village.", ("Goodbye.", 'end')),
  N('tide', E, "You smell of the lagoon. My mother's house is under there, second roof from the mill. Did it still have the blue shutters?", ("It did.", 'shut'), ("I could not see.", 'end')),
  N('shut', E, "Well. Well, then. Have another bun.", ("Goodbye, Etta.", 'end')),
  N('blast', E, "Every tin in the place jumped off the shelf. Was that you? Do it again on Sunday, when the inspector comes.", ("Goodbye, Etta.", 'end')),
  N('gale', E, "Do up your coat. You will catch your death, or the wind will catch you, and I do not know which is worse.", ("Yes, Etta.", 'end')),
  N('dawn', E, "Breakfast! For everyone! I have made two hundred buns and I am not a bit sorry.", ("Good morning, Etta.", 'end'))),
 hob=D('first',
  N('first', H, "Hm. That pole is ash. Good for lamps. Bad for monsters.", ("Can you make it better?", 'shop', None, dict(met_hob=True)), ("It is all I have.", 'shop', None, dict(met_hob=True))),
  N('again', H, "Hm. Back.", ("Look at the pole again.", 'shop'), ("Just passing.", 'end')),
  N('shop', H, "You have {glimmers_now} glimmers. They melt into a metal I have never seen come from anywhere else.", ("Shoe the pole in iron (60 glimmers).", 'made', 'pole1', dict(buy_pole1=True)), ("What would it cost?", 'cost1', 'pole1_no'), ("Shoe it in lamp steel (140 glimmers).", 'made', 'pole2', dict(buy_pole2=True)), ("What is next?", 'cost2', 'pole2_no'), ("Another time.", 'end')),
  N('cost1', H, "Sixty glimmers for iron. They like to float where a path is worth walking.", ("I will find them.", 'end')),
  N('cost2', H, "Hundred and forty. Lamp steel. My grandfather made one such pole. It is up the tower, holding a window open.", ("I will find them.", 'end')),
  N('made', H, "Hm. There. Now it is bad for monsters in the other way.", ("Thank you, Hob.", 'end')),
  N('done', H, "Nothing left to teach that pole. It could teach me.", ("Thank you, Hob.", 'end')),
  N('dawn', H, "Hm. Sun. ...Good.", ("Good morning, Hob.", 'end'))),
 oda=D('first',
  N('first', O, "Come in out of it, Wick. I have one candle and a great deal of opinion.", ("What are these creatures?", 'dark', None, dict(met_oda=True)), ("Can you help?", 'help', None, dict(met_oda=True))),
  N('dark', O, "Gloom. What a room is full of when you shut the door on it. They were never evil, only unlit. Burn them kindly.", ("Can you help?", 'help'), ("Kindly. I will try.", 'end')),
  N('help', O, "I can tell you what I see from this hill. Seven lamps between here and the stones, if you count the ones people forget. Light them and the island will hold its breath for you.", ("Thank you, Sister.", 'end')),
  N('again', O, "The dark is not the opposite of the light, you know. It is only its waiting room.", ("Goodbye, Sister.", 'end')),
  N('tide', O, "So Joss is quiet at last. I rang for him every winter, so he would have something to answer. I shall have to find another hobby.", ("Goodbye, Sister.", 'end')),
  N('blast', O, "There is a cellar under this chapel with a wall I have never trusted. If you were to be careless near it, I would be looking the other way.", ("I can be careless.", 'end')),
  N('gale', O, "I can hear all three of them in there, humming. They have missed one another. The tower is waiting, Wick.", ("Will I be able to do it?", 'able'), ("Goodbye, Sister.", 'end')),
  N('able', O, "Maren asked me the same thing about you once. She did not wait for the answer either.", ("Goodbye, Sister.", 'end')),
  N('dawn', O, "I blew out my candle this morning. First time in nine years. Do not tell anyone I cried.", ("Good morning, Sister.", 'end'))),
 pip=D('first',
  N('first', P, "I am not scared. I am LOOKING for something. It is different.", ("What are you looking for?", 'cat'), ("Good luck.", 'end')),
  N('cat', P, "Soot! He is black and it is night so it is really unfair. He likes high places and the smell of bread.", ("I will find him.", 'yes', None, dict(quest_cat='active')), ("I cannot right now.", 'end')),
  N('yes', P, "You have to say 'Soot, you are a duke.' Otherwise he does not come.", ("Soot, you are a duke.", 'end')),
  N('waiting', P, "High places. Bread. Duke. Have you got all that?", ("I have got all that.", 'end')),
  N('found', P, "You have a lump in your coat. The lump is PURRING.", ("Here is your duke.", 'thanks', None, dict(cat_home=True))),
  N('thanks', P, "SOOT! You are in so much trouble. Here, these floated into my room. You can have them, I have named them all but they do not mind.", ("Look after him.", 'end')),
  N('after', P, "Soot says you walk too loud. He means it nicely.", ("Goodbye, Pip. Goodbye, Soot.", 'end')),
  N('dawn', P, "I stayed up ALL night. I saw all of it. When I am big I am going to be the lamp.", ("Good morning, Pip.", 'end'))),
 tam=D('first',
  N('first', T, "Do not mind the leg. A mountain fell on it. Different mountain. You are not going in there, are you?", ("What is down there?", 'down', None, dict(met_tam=True)), ("I have to.", 'down', None, dict(met_tam=True))),
  N('down', T, "Old Cinder. Coal and timber and temper. His plates turn a pick like butter turns a spoon. But he throws burning coal, see, and coal does not care whose side it is on.", ("Throw it back at him?", 'back'), ("Which way?", 'way')),
  N('back', T, "Hit it back at him. I never had the nerve. You look as if nerve is all you had for supper.", ("Which way?", 'way'), ("Thanks, Tam.", 'end')),
  N('way', T, "Down the first hall, through the flooded gallery, and light three fires in the lamp room or the door will not let you by. Company rule. Company is dead, rule is not.", ("Thanks, Tam.", 'end')),
  N('again', T, "Three fires in the lamp room. Then down, and down again, till it gets warm.", ("Thanks, Tam.", 'end')),
  N('after', T, "I heard him stop. Forty years he has been grumbling under my feet. I will have to learn to sleep without it. Mind, that blast flame opens any cracked wall. There is one in the first hall I always wondered about.", ("Rest easy, Tam.", 'end')),
  N('dawn', T, "Warm, that. On the face. I had forgotten it came from up there as well.", ("Good morning, Tam.", 'end'))),
 maren=D('first',
  N('first', M, "You took the stairs, then. All hundred and ninety-two?", ("I flew some of it.", 'flew'), ("Are you hurt?", 'hurt')),
  N('flew', M, "Show off. I taught you that. ...I did not teach you that.", ("Are you hurt?", 'hurt')),
  N('hurt', M, "I argued with a moth for a whole night. I am hoarse. Wick, listen: he only ever wanted to be near it. When you light it, light it for him as well.", ("You should be the one to light it.", 'you')),
  N('you', M, "My arms are tired and it has been your lamp for some time. I was only waiting for you to notice. Go on. Before the bread burns.", ("Yes, Keeper.", 'end')),
  N('after', M, "Good morning, Keeper.", ("Good morning, Maren.", 'end'))))

QUESTS = dict(
 main=dict(title='The great light', description='The Moth King has put out the great lamp of Emberwick. Bring home its three flames and light it again.', steps=[
  dict(id='lamp', goal='flag', target='q_lamp', text='Light the lamp on the beach (walk up to it, press E)'),
  dict(id='bram', goal='flag', target='q_bram', text='Talk to Bram at the harbour in Wickhaven, up the path'),
  dict(id='tide', goal='flag', target='q_tide', text='Win back the tide flame: north to the standing stones, then west to Low Wick'),
  dict(id='ford', goal='flag', target='q_ford', text='Go east from the stones. Freeze the water at the broken bridge, and light the lamp at the mine'),
  dict(id='blast', goal='flag', target='q_blast', text='Win back the blast flame, deep in Rootdeep mine'),
  dict(id='pass', goal='flag', target='q_pass', text='Blow open the rockfall on the cliff road, north-east of the stones'),
  dict(id='gale', goal='flag', target='q_gale', text='Win back the gale flame, on top of Windspire'),
  dict(id='gate', goal='flag', target='q_gate', text="Bring the three flames to the keepers' gate, north of the stones"),
  dict(id='climb', goal='flag', target='q_climb', text='Climb the lighthouse'),
  dict(id='king', goal='flag', target='q_king', text='Face the Moth King at the top of the tower'),
  dict(id='maren', goal='flag', target='q_maren', text='Talk to Maren, behind the lamp'),
  dict(id='dawn', goal='flag', target='q_dawn', text='Light the great lamp')]),
 cat=dict(title='A duke is missing', description="Pip's cat Soot likes high places and the smell of bread.", steps=[
  dict(id='find', goal='flag', target='q_cat_found', text='Find Soot, a black cat who likes high places and bread'),
  dict(id='home', goal='flag', target='cat_home', text='Bring Soot home to Pip in the square')]))

def cut(keys, caps, **k): return dict(keys=[dict(zip(('t', 'pos', 'look_at'), q[:3]), **(q[3] if len(q) > 3 else {})) for q in keys], captions=[dict(t=t, seconds=s, text=x) for t, s, x in caps], **k)
C = dict(cut=True)
CUTSCENES = dict(
 intro=cut([(0, [60, 30, 190], [0, 46, -60]), (6, [34, 26, 150], [0, 52, -80]), (6.01, [16, 74, -98], [0, 71, -122], C), (11.5, [-10, 73, -100], [0, 68, -122]), (11.51, [-24, 7, 138], [-36, 1.2, 122.6], C), (18, [-32.4, 2.6, 127.6], [-36.9, .9, 122.5])],
  [(.6, 5, 'For three hundred years the light of Emberwick has never gone out.'), (6.6, 4.6, 'Tonight the Moth King came in off the sea, and drank it.'), (12.2, 5.2, 'Maren the keeper went up to stop him. You are her apprentice. You came down rather faster.')]),
 won_tide=cut([(0, [-119, 3.6, 10], [-125.9, 3.0, 4]), (3, [-121, 3.4, 7.6], [-125.9, 3.4, 4]), (6, [-122.4, 5.4, -1], [-125.9, 3.2, 4])], [(.4, 5, 'The tide flame. It smells of salt and long evenings.')]),
 won_blast=cut([(0, [87, -3.2, 17.4], [84, -3.6, 20.2]), (3, [86.2, -3.4, 18.6], [84, -3.4, 20.2]), (6, [84, -2.6, 17.4], [84, -3.6, 20.2])], [(.4, 5, 'The blast flame. It has been waiting for somebody to say: go on, then.')]),
 won_gale=cut([(0, [106, 51.6, -116], [100, 50.4, -119.7]), (3, [104, 52, -122.6], [100, 50.8, -119.7]), (3.01, [112, 58, -104], [0, 70, -122], C), (8, [104, 60, -108], [0, 70, -122])], [(.4, 3, 'The gale flame. It cannot sit still.'), (3.6, 4.2, 'Three flames. And over there, one dark tower.')]),
 gate=cut([(0, [6, 9.5, -62], [0, 11, -77]), (4, [2, 9, -63.5], [0, 14, -77]), (8.5, [0, 8, -66], [0, 9, -80])], [(.5, 4, 'Three flames kept the dark from Emberwick.'), (5, 3.2, 'The keepers let you by.')]),
 ending=cut([(0, [6, 74, -114], [0, 72, -122]), (4.5, [9, 76, -132], [0, 72, -122]), (4.51, [30, 82, -150], [0, 70, -122], C), (10, [-40, 74, -160], [0, 64, -110]), (10.01, [-30, 18, 176], [0, 40, -40], C), (17, [20, 26, 168], [0, 48, -80]), (17.01, [6, 7, 126], [-2, 5, 90], C), (23, [2, 6.6, 118], [0, 40, -60])],
  [(.6, 3.6, 'For a moment nothing happens.'), (5, 4.6, 'Then all three flames remember one another.'), (10.6, 5.6, 'They say you can see it from the far side of the sea. They say moths still come, and are let in.'), (17.8, 4.8, 'Good morning, Emberwick.')]))

def t(id, anchor, off, size, text, font=28, color='#F4E9D0', **k): return dict(dict(id=id, kind='text', anchor=anchor, offset=off, size=size, text=text, font=font, color=color), **k)
def panel(id, anchor, off, size, bg='#0B1420C8', **k): return dict(dict(id=id, kind='panel', anchor=anchor, offset=off, size=size, background=bg), **k)
def bar(id, anchor, off, size, value, color, **k): return dict(dict(id=id, kind='bar', anchor=anchor, offset=off, size=size, value=value, max='100', color=color, background='#0B1420B0', text='', font=20), **k)
on = dict(show_if='hud_on')
HUD = dict(description='Emberwick: health, lantern, flames, objective, boss, notes, journal', elements=[
 panel('hurt_p', 'center', [0, 0], [4000, 1080], '#8C1A1230', show_if='hurt', catch_clicks=False),
 bar('hp', 'bottom_left', [44, -84], [380, 26], 'hp', '#D9573F', text='{hp_text}', **on), bar('fuel', 'bottom_left', [44, -52], [380, 18], 'fuel', '{flame_color}', **on),
 t('hp_i', 'bottom_left', [44, -114], [600, 32], '{flame_name}: {flame_what}', 22, '{flame_color}', align='left', **on),
 *[dict(id=f's{i}', kind='slot', anchor='bottom', offset=[(i-2.5)*84, -44], size=[74, 74], value=f'slot{i}', background='#0B1420B0', show_if=f'slot{i}') for i in range(1, 5)],
 *[t(f'k{i}', 'bottom', [(i-2.5)*84, -14], [74, 26], str(i), 20, '#C9BFA8', show_if=f'slot{i}') for i in range(1, 5)],
 t('glim', 'top_right', [-44, 34], [420, 40], '{glimmers} glimmers', 30, '#FFE2A0', align='right', **on), t('lamps', 'top_right', [-44, 74], [420, 34], 'lamps {lamps}', 24, '#C9BFA8', align='right', **on),
 t('buns', 'bottom_right', [-44, -52], [360, 36], '5   honey buns: {buns}', 26, '#FFD9A0', align='right', show_if='buns_show'),
 t('obj_t', 'top_left', [44, 34], [760, 30], 'THE GREAT LIGHT', 20, '#FFB765', align='left', show_if='objective'), t('obj', 'top_left', [44, 62], [540, 96], '{objective}', 26, align='left', show_if='objective'), t('side', 'top_left', [44, 166], [540, 60], '{side}', 22, '#C9BFA8', align='left', show_if='side'),
 panel('boss_p', 'top', [0, 40], [720, 74], '#0B142090', show_if='boss'), t('boss_n', 'top', [0, 46], [700, 34], '{boss}', 26, '#F4E9D0', show_if='boss'), bar('boss_b', 'top', [0, 84], [680, 18], 'boss_hp', '#3BE0C8', show_if='boss'),
 t('banner', 'center', [0, -210], [1700, 90], '{banner}', 64, '#FFE2A0', show_if='banner'), t('banner_s', 'center', [0, -146], [1700, 44], '{banner_sub}', 30, '#F4E9D0', show_if='banner_sub'),
 t('note', 'bottom', [0, -196], [1500, 44], '{note}', 30, '#F4E9D0', background='#0B1420A0', show_if='note'), t('prompt', 'bottom', [0, -146], [640, 42], '{prompt}', 30, '#FFE2A0', background='#0B1420C8', show_if='prompt'),
 t('help', 'bottom', [0, -250], [1420, 40], '{help}', 21, '#C9BFA8', background='#0B142090', show_if='help'),
 panel('page_p', 'center', [0, 120], [1080, 240], '#1B1710E6', show_if='page', catch_clicks=False), t('page_t', 'center', [0, 34], [1000, 40], '{page_title}', 26, '#FFB765', show_if='page'), t('page', 'center', [0, 136], [1000, 150], '{page}', 28, '#F4E9D0', show_if='page'),
 panel('j_p', 'center', [0, 0], [1400, 900], '#101824F2', show_if='journal'), t('j_t', 'center', [0, -400], [1300, 60], 'JOURNAL', 44, '#FFB765', show_if='journal'), t('j_o', 'center', [0, -334], [1300, 60], '{objective}', 26, show_if='journal'),
 t('j_l', 'center', [0, -280], [1300, 36], '{j_lamps}', 26, '#FFE2A0', show_if='journal'), t('j_h', 'center', [0, -242], [1300, 36], '{j_hearts}', 26, '#FFE2A0', show_if='journal'), t('j_f', 'center', [0, -150], [1300, 130], '{j_flames}', 24, '#A8E0FF', show_if='journal'),
 t('j_pg', 'center', [0, 130], [1300, 400], '{j_pages}', 21, '#D8CBAA', show_if='journal'), dict(id='to_lamp', kind='button', anchor='center', offset=[-200, 390], size=[380, 64], text='Back to the last lamp', font=28, background='#2C4A5EE6', color='#F4E9D0', show_if='journal'), dict(id='close', kind='button', anchor='center', offset=[200, 390], size=[300, 64], text='Close', font=28, background='#7A4630E6', color='#F4E9D0', show_if='journal'),
 panel('e_p', 'center', [0, 0], [1100, 640], '#101824E8', show_if='ended'), t('e_t', 'center', [0, -230], [1000, 90], 'EMBERWICK', 72, '#FFB765', show_if='ended'), t('e_s', 'center', [0, -160], [1000, 44], 'The light is lit. You win.', 30, show_if='ended'),
 t('e_1', 'center', [0, -80], [1000, 40], '{end_lamps}', 28, '#FFE2A0', show_if='ended'), t('e_2', 'center', [0, -36], [1000, 40], '{end_pages}', 28, '#FFE2A0', show_if='ended'), t('e_3', 'center', [0, 8], [1000, 40], '{end_glim}', 28, '#FFE2A0', show_if='ended'), t('e_4', 'center', [0, 52], [1000, 40], '{end_time}', 28, '#FFE2A0', show_if='ended'),
 dict(id='end_close', kind='button', anchor='center', offset=[0, 210], size=[460, 72], text='Walk into the morning', font=28, background='#7A4630E6', color='#F4E9D0', show_if='ended'),
 ], preview=dict(hud_on=True, hp=72, hp_text='72 / 100', fuel=60, flame_color='#58c8ff', flame_name='Tide', flame_what='freezes water and foes', slot1=dict(icon='flame_ember'), slot2=dict(icon='flame_tide', on=True), slot3=dict(icon='flame_blast'), slot4=dict(icon='flame_gale'), glimmers=48, lamps='7 / 31', buns=3, buns_show=True, objective='Win back the tide flame: north to the standing stones, then west to Low Wick', side='Find Soot, a black cat who likes high places and bread', boss='THE DROWNED BELLRINGER', boss_hp=64, note='All of them burn. Something heavy moves.', prompt='E   Light the lamp'))

def fx(materials, **k): return dict(dict(burst=0, rate=0, duration=0, life=[.3, .7], speed=[.5, 2], direction=[0, 1, 0], spread=180, radius=.1, gravity=0, drag=1, size=[.08, .01], materials=materials), **k)
MATS = dict(fx_gold=('#ffd27a', .9), fx_amber=('#ff9a3c', .9), fx_red=('#ff5a24', .9), fx_ice=('#a8e4ff', .5), fx_white=('#eaf6ff', .4), fx_teal=('#3be0c8', .8), fx_dark=('#141a22', 0), fx_smoke=('#3c4148', 0), fx_wind=('#c8ffe2', .45), fx_violet=('#8d7fb0', .1), ice_melt=('#a9dcf2', .04))
EFFECTS = dict(
 hit_spark=fx(['fx_gold', 'fx_amber'], burst=16, speed=[2, 6], life=[.12, .32], drag=3, size=[.09, .01]),
 ember_burst=fx(['fx_gold', 'fx_amber', 'fx_red'], burst=30, speed=[1, 5], life=[.2, .6], gravity=-3, drag=2, size=[.12, .01]),
 lamp_burst=fx(['fx_gold', 'fx_amber'], burst=46, speed=[.6, 3], life=[.6, 1.6], gravity=.8, drag=1.6, radius=.3, size=[.07, .01]),
 boom=fx(['fx_gold', 'fx_amber', 'fx_red', 'fx_smoke'], burst=130, speed=[3, 11], life=[.3, 1.1], gravity=1, drag=3, radius=.4, size=[.34, .04]),
 rock_burst=fx(['cracked_rock', 'rock_a', 'fx_smoke'], burst=90, speed=[2, 8], life=[.6, 1.5], gravity=-12, drag=.6, radius=1.0, size=[.26, .06]),
 ground_burst=fx(['rock_b', 'dirt_a', 'fx_smoke'], burst=50, speed=[1.5, 5], spread=70, life=[.3, .9], gravity=-9, drag=1, radius=.6, size=[.16, .03]),
 frost=fx(['fx_ice', 'fx_white'], burst=10, speed=[.1, .6], life=[.4, .9], radius=.5, size=[.07, .01]),
 frost_breath=fx(['fx_ice', 'fx_white'], burst=70, speed=[4, 10], spread=22, life=[.3, .8], gravity=-2, drag=2.4, radius=.15, size=[.12, .02]),
 gale_gust=fx(['fx_wind', 'fx_white'], burst=60, speed=[6, 14], spread=24, life=[.25, .6], drag=2, radius=.3, size=[.08, .01]),
 gale_puff=fx(['fx_wind', 'fx_white'], burst=36, speed=[2, 6], spread=60, life=[.25, .6], drag=2, radius=.3, size=[.09, .01]),
 updraft=fx(['fx_wind', 'fx_white'], burst=5, speed=[3, 6], spread=6, life=[.8, 1.5], drag=.2, radius=.5, size=[.055, .02]),
 gloom_rise=fx(['fx_teal', 'fx_dark', 'fx_smoke'], rate=40, duration=1, speed=[.3, 1.6], spread=30, life=[.4, 1], radius=.45, size=[.12, .02]),
 gloom_die=fx(['fx_teal', 'fx_dark', 'fx_smoke'], burst=60, speed=[.4, 2.4], life=[.5, 1.4], gravity=1.2, drag=1.4, radius=.4, size=[.14, .01]),
 gloom_splash=fx(['fx_teal', 'fx_dark'], burst=22, speed=[1, 4], life=[.2, .5], gravity=-6, drag=1, size=[.1, .02]),
 dust_cloud=fx(['fx_teal', 'fx_violet', 'fx_violet'], burst=44, speed=[.2, 1.2], life=[.7, 1.3], radius=1.2, drag=1, size=[.1, .03]),
 glimmer_pop=fx(['fx_gold', 'fx_white'], burst=12, speed=[.8, 2.4], life=[.2, .5], drag=2, size=[.05, .01]))
