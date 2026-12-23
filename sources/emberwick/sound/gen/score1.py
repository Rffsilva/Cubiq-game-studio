from compose import *
H=lambda key,t=108,mt='4/4',rv=0: f'tempo {t}\nmeter {mt}\nkey {key}'+(f'\nreverb {rv}' if rv else '')
# ---------------------------------------------------------------- m_night
nk=H('D minor'); 
p1=['0 . 1? 2? 3 . 2? .','0? . 1? 2? 3 2? 1? .']
piece('m_night_a',nk,{
'tune':('box',0,'| A4 - D5 - | . E5 F5 - | Bb5! - - A5 | F5 - C5 - | D5 - (G5 F5) - | - E5 D5? - | E5 - - G5 | (E5 -) (C#5 -) - . |'),
'low':('celli',-5,'| D3 | D3 - - C3 | Bb2 | F2 | G2 - - D3 | A2 - - F2 | E2 | A2 |'),
'inner':('vio',-13,'| . . A3 - | A3 | [Bb3 D4] | [A3 C4] | [Bb3 D4] | [A3 D4] | [G3 Bb3] - - - | [E3 A3] |'),
'broken':('harp',-7,arp('Dm Dm Bb F Gm Dm Em7b5 A'.split(),['0 . 1? 2? 3 . 2? .','0? . 2? . 0 . 2? 3?','1 . 0? 1? 3? . 1? .','0? . 1? 2? 3 2? 1? .','0 . 1? 2? 3 . 2? .','0? . 2? . 0 2? 3? .'],lo=61)),
},'music calm','The box alone on the beach: the call A D E F Bb, small and unsure, over low strings.')
piece('m_night_b',nk,{
'tune':('solo',0,'| D4 - F4 - | E4 - - G4 | A4 - - F4 | D4 - - . | D4 - G4 - | (G4 Bb4) D5! - - | Bb4 - G4 - | A4 - - - |'),
'low':('celli',-6,'| Bb2 | C3 | F2 - - C3 | D3 | G2 - - D3 | Bb2 - - F2 | G2 | A2 |'),
'inner':('vio',-9,'| [F3 Bb3] | [G3 C4] | [A3 C4] | [F3 A3] | [G3 Bb3] | [F3 D4] | [G3 D4] | [E3 C#4] |'),
'stars':('box',-6,'| . . D6? . Bb5? . F5 . | . . C6? . G5 . E5? . | . . A5? . C6 . F5? . | A5 . . F5? . D5? . F5 | . . D6? . Bb5 . G5? . | . . F5 . Bb5? . D6? . | . . E6? . D6 . Bb5? . | A5 . E5? . C#5 . E5? . |'),
'broken':('harp',-10,arp('Bb C F Dm Gm Bb Em7b5 A'.split(),['0 1? 2? . 3? 1? 2? .','0 1? 2? 3? 4? . 2? 1?'],lo=60)),
},'music calm','A cello takes the call up from G and the box answers it like stars.')
piece('m_night_c',nk,{
'tune':('box',0,'| A4 - D5 - - E5 F5 - | Bb5! - - - A5 - G5 - | E5 - - - G5 - C6 - | A5 - - - F5? - - - | D6! - - - Bb5 - F5 - | G5 - - A5 Bb5 - G5 - | A5 - - E5 - - C#5 - | D5 - - - - - - - |'),
'counter':('solo',-3,'| F4 - - - | D4 - G4 - | C4 - - E4 | F4 - - C4 | D4 - - F4 | Bb4 - - G4 | E4 - - - | F4 - - . |'),
'low':('celli',-6,'| D3 | G2 | C3 | F2 - - A2 | Bb2 | G2 - - Bb2 | A2 | D2 - - . |'),
'inner':('vio',-14,'| [A3 D4] | [Bb3 D4] | [G3 C4] | [A3 C4] | [F3 Bb3] | [G3 D4] | [A3 C#4] | [A3 D4] |'),
'broken':('harp',-8.5,arp('Dm Gm C F Bb Gm A Dm'.split(),['0 1? 2? 3 2? 1? 2? .','0 1? 2? 3? 4 3? 2? 1?'],lo=62)),
},'music calm','The whole call at last, box and cello together; it rests on D before it starts over.')
# ---------------------------------------------------------------- m_village: 16 bars of waltz each
vk=H('F major',160,'3/4')
def oom(ch3): # chord hits on 2 and 3
    return ch3
def waltz(chs,lo=55,hi=70):
    p=[x.strip().split('@')[0] for x in pads(chs,lo,hi).strip().strip('|').split('|')]
    return '| '+' | '.join(f'. {x}@{(.62,.55,.66,.5)[i%4]} {x}@{(.5,.42,.52,.58)[i%4]}' for i,x in enumerate(p))+' |'
def root(chs,alt=True,lo=36):
    o=[]
    for i,c in enumerate(chs):
        b=c.split('/')[1] if '/' in c else re.match(r'[A-G][#b]?',c)[0]
        m=midi(b+'2'); m=m if m<=48 else m-12
        if alt and i and c==chs[i-1]: m=m+7 if m+7<=50 else m-5
        o.append(f'{nm(m)}@{(.95,.75,.85,.7)[i%4]} . .')
    return '| '+' | '.join(o)+' |'
va='F F Bb F Gm C7 F C7 F Dm Bb F Gm C7 F C7'.split()
piece('m_village_a',vk,{
'tune':('acc',0,'| C4 F4 - | G4 - A4 | D5! - - | C5 - A4 | Bb4 - G4 | E4 - G4 | A4 - F4 | G4 - - | C4 F4 - | A4 - D5 | F5! - D5 | C5 - A4 | Bb4 C5 D5 | C5 - E4 | F4 - - | . . . |'),
'bass':('pizz',-5,root(va)),
'oompah':('guitar',-10,waltz(va)),
'taps':('brush',-22,'| . x? x? | . x? x | . x? x? | . x? (x x?) |'),
'box':('box',-12,'| . . . | . . . | . . (F5? Bb5?) | (A5? F5?) . . | . . . | . . . | . . (C6? A5?) | (Bb5? G5?) E5? . | . . . | . . . | . . (Bb5? D6?) | (C6? A5?) . . | . . . | . . . | (A5 C6?) F6? C6? | (Bb5? G5?) E5? C5? |'),
},'music village','The call becomes the opening of a small squeezebox waltz: C F G A D.')
vb='Dm A7 Dm F Gm C7 F A7 Dm Gm C7 F Bb Gm C7 C7'.split()
piece('m_village_b',vk,{
'tune':('clar',0,'| D5 - F5 | E5 - C#5 | D5 - A4 | C5 - - | Bb4 D5 G5 | E5 - Bb4 | A4 - C5 | C#5 E5 - | F5! - D5 | G5 - D5 | E5 G5 C5 | F5 - C5 | D5 - Bb4 | G4 Bb4 D5 | C5 - G4 | Bb4 - - |'),
'hum':('acc',-9,'| [F4 A4]? - - | [E4 G4]@0.6 - - | [F4 A4]? - - | [F4 A4] - - | [D4 G4] - - | [E4 G4] - - | [F4 A4] - - | [E4 A4] - - | [F4 A4] - - | [D4 Bb4] - - | [E4 G4] - - | [F4 A4] - - | [F4 Bb4] - - | [D4 G4] - - | [E4 G4] - - | [E4 G4] - - |'),
'bass':('pizz',-4,root(vb)),
'oompah':('guitar',-9,waltz(vb)),
'taps':('brush',-22,'| . x? x? | x? . x | . x? x? | . (x x?) x? |'),
},'music village','The middle of the waltz: a clarinet in the minor, still by the fire.')
vc='F F Bb F Gm C7 F F Bb Bbm F Dm Gm C7 F C7'.split()
piece('m_village_c',vk,{
'tune':('box',0,'| C5 F5 - | G5 - A5 | D6! - C6 | A5 - - | (Bb5 A5) G5 D5 | E5 - G5 | (A5 G5) F5 C5 | F5 - - | D6! - F5 | Db6 - F5 | C6 - A5 | F5 - A5 | G5 Bb5 D6 | C6 - E5 | F5 - C5 | (E5? G5?) C6? - |'),
'counter':('acc',-5,'| A4? - - | C5? - - | Bb4 - F4? | F4? - C5 | D5 - Bb4 | C5 - Bb4 | A4 - - | (A4 G4) F4 - | D4 - F4 | Db4 - F4 | F4 - - | A4 - F4 | D4 - G4 | G4 - Bb4 | A4 - - | G4 - . |'),
'bass':('pizz',-5,root(vc)),
'oompah':('guitar',-10,waltz(vc)),
'taps':('brush',-20,'| . x? x? | . x? (x x?) | . x? x? | x? x? x |'),
'warm':('celli',-12,'| F2 - - | - - - | Bb2 - - | F2 - - | G2 - - | C3 - - | F2 - - | - - - | Bb2 - - | - - - | F2 - - | D3 - - | G2 - - | C3 - - | F2 - - | C3 - - |'),
},'music village','The box plays the waltz over the squeezebox; one shy B flat minor, then home.')
# ---------------------------------------------------------------- m_lowwick
lk=H('G minor'); 
rp=['0 . 1? . 2? . 3? .','4 . 3? . 2? . 1? .']
la='Gm Eb F Gm Cm Gm Eb D'.split()
piece('m_lowwick_a',lk,{
'tune':('bells',0,'| D4 | G4 | A4 | Bb4 | Eb5 | D5 | Bb4? | A4 - - - |'),
'low':('celli',-4,'| G2 | Eb3 | F2 | G2 - - Bb2 | C3 | Bb2 | Eb2 - G2 - | D3 |'),
'drowned':('glass',-8,'| . . Bb3 - | - - G3 - | C4 - - - | D4 - - Bb3 | G4 - - Eb4 | D4 - - - | Eb4 - - G4 | F#4 - - . |'),
'ripples':('ripple',-5,arp(la,['0 2? 1? . 2? . 3? 1?','4 . 3? 1? 2? . 1? 0?'],lo=62)),
'deep':('deep',-14,'| x? . . . | . . . . | . . x? . | . . . . |'),
},'music sad','The call as a drowned church bell, one note a bar: D, G, A, B flat, E flat.')
lb='Eb Bb Cm Gm Ab Eb Cm D'.split()
piece('m_lowwick_b',lk,{
'voice':('glass',0,'| Bb5 - - G5 | F5 - D5 - | Eb5 - G5 C6 | Bb5 - - - | C6! - - Ab5 | Bb5 - G5 - | Eb5 - - G5 | F#5 - - A5 |'),
'toll':('bells',-4,'| G3 - - - | . . D4? - | G3 - - - | . . . . | Eb4 - - - | . . Bb3? - | G3 - - - | D4 - - - |'),
'low':('celli',-6,'| Eb2 | Bb2 - - D3 | C3 | G2 - - Bb2 | Ab2 | Eb2 - - G2 | C3 | D3 - - A2 |'),
'ripples':('ripple',-6,arp(lb,['0 1? . 2? . 3? . 1?','0 . 2? . 4? . 3? .'],lo=62)),
'choir':('low_choir',-17,'| [Eb3 Bb3] | [F3 Bb3] | [G3 Eb4] | [G3 D4] | [Ab3 Eb4] | [G3 Eb4] | [G3 C4] | [A3 D4] |'),
},'music sad','Someone sings under the water while the bell swings.')
lc='Gm Gm Cm Gm Eb F Gm D'.split()
piece('m_lowwick_c',lk,{
'tune':('bells',0,'| D4 - G4 - | A4 - Bb4 - | Eb5 - - - | D5 - - Bb4 | G4 - - - | A4 - F4 - | G4 - Bb4 - | A4 - F#4 - |'),
'echo':('ripple',-2,'| . . . . | D5 - G5 - | (A5? Bb5?) - C5? - | . . D5 - | (G5 Bb5?) - Eb5? - | . . C5 (F5? A5?) | . . D5 (G5? Bb5?) | . . A5? D5 |'),
'drowned':('glass',-7,'| Bb3 - - D4 | D4 - - - | C4 - Eb4 G4 | G4 - - - | Eb4 - Bb3 - | C4 - - F4 | D4 - - G4 | F#4 - D4 - |'),
'low':('celli',-6,'| G2 | G2 | C3 - - Eb3 | G2 - - D3 | Eb2 | F2 | G2 - - Bb2 | D3 |'),
'broken':('harp',-13,arp(lc,['0? . . 1? . . 2? .','. 0? . 2? . 1@0.4 . 3?'],lo=62)),
},'music sad','The bell and its echo in canon: the call goes down into the lagoon and something answers.')
# ---------------------------------------------------------------- m_mine
mk=H('E minor')
def pul(roots,pat='R! . R? r? . R . F?'):
    o=[]
    for r in roots:
        m=midi(r+'2'); m=m if m<48 else m-12
        o.append(re.sub('[RrF]',lambda q:nm(m+7 if m+7<48 else m-5,True) if q[0]=='F' else nm(m,True),pat))
    return '| '+' | '.join(o)+' |'
piece('m_mine_a',mk,{
'tune':('marimba',0,'| B3 - E4 - - F#4 G4 - | C5! - - - B4 - G4 - | A4 - - G4 E4 - C4 - | B3 - - - - - . . | B3 - E4 - - F#4 G4 - | E5! - - - C5 - G4 - | A4 - F4 - - - C5 - | B4 - - - F#4 - D#4 - |'),
'pulse':('pulse',-3,pul('E C A E E C F B'.split())),
'dark':('celli',-9,'| [E2 B2] | [C3 G3] | [A2 E3] | [E2 B2] | [E2 B2] | [C3 G3] | [F2 C3] | [B2 F#3] |'),
'knock':('knock',-17,'| . . . . . . x . | . . x . . x? . . | . . . . . . x (x? x) | . . . x . . x? . |'),
'knock2':('knock2',-17,'| . x? . . . . . . | . . . . x . x? . | . . x? . . . . . | . . . . x x? . (. x) |'),
'pick':('pick',-20,'| . . . . | . . . x? | . . . . | . x? . . |'),
'deep':('deep',-13,'| X . . . | . . . . | x? . . . | . . x? . |'),
},'mine music tempo=50-110','A low heartbeat in the rock; the call on wooden bars, knocks from miners who are not there.')
piece('m_mine_b',mk,{
'tune':('solo',0,'| E4 - A4 - | - (B4 C5) - - | B4 - - G4 | E4 - - - | F4 - A4 - | C5! - - (B4 A4) | B4 - - - | F#4 - D#4 - |'),
'bars':('marimba',-5,arp('Am F Em Em F Am B B'.split(),['0 . 2? 1? . 3? 2? .','. 1? 3 . 2? 1? . 2?'],lo=57,sharp=True)),
'pulse':('pulse',-3,pul('A F E E F A B B'.split(),'R! . R? R? . R? . r')),
'dark':('vio',-10,'| [A3 E4] | [A3 F4] | [G3 E4] | [G3 B3] | [A3 C4] | [A3 E4] | [F#3 D#4] | [F#3 A3] |'),
'knock':('knock',-17,'| . . x . . x? . . | . . . . x . . x? | . . x . . . x . | . x? . . x . (x? x) . |'),
'pick':('pick',-20,'| . . x? . | . . . . | . x? . . | . . . (. x?) |'),
'deep':('deep',-12,'| X . . . | . . x? . | X . . . | . . x? x? |'),
},'mine music tempo=50-110','Deeper: a cello carries the call up from E over the knocking.')
piece('m_mine_c',mk,{
'tune':('horn',0,'| . . . . | B3 - E4 - - F#4 G4 - | C5! - - - G4 - A4 - | G4 - - - E4 - - - | . . . . | E4 - A4 - - B4 C5 - | F5! - - - E5 - C5 - | B4 - - - - - . . |'),
'pulse':('pulse',-2,pul('E E C E A A F B'.split(),'R! . R? . r . R? .')),
'dark':('celli',-7,'| [E2 B2] | [E2 B2] | [C3 G3] | [E2 B2] | [A2 E3] | [A2 E3] | [F2 C3] | [B2 F#3] |'),
'knock':('knock',-13.5,'| X . x . . x x . | X . . . . . . . | . . . . . . x? . | . . x? . . . . . | X . x . . x x . | X . . . . . . . | . . . . x? . x . | . . x . . x x? (x x?) |'),
'bars':('marimba',-8,'| E4? . . . B3? . E4? . | G4 . . . . . . . | E4 . G4? . C5? . E4? G4 | B4 . G4? . E4? . B3? . | . . A4? . E4? . A4? . | C5 . . . . . . E4? | A4 . C5? . . . A4? . | D#4 . F#4? . B4? . F#4? . |'),
'pick':('pick',-19,'| . . . . | . . x? . | . . . . | . x? . x? |'),
'deep':('deep',-11,'| X . . x? | . . . . | X . . . | . . x? . |'),
},'mine music tempo=50-110','The knocks tap the rhythm of the call, and a far horn answers with its notes.')
if __name__=='__main__':
    names=[n for n in M if len(sys.argv)<2 or any(a in n for a in sys.argv[1:])]
    with ThreadPoolExecutor(3) as ex:
        def go(n):
            try: return n,solve(n)
            except Exception as e: return n,e
        for n,j in ex.map(go,names):
            if isinstance(j,Exception): print(n,'ERR',str(j)[:900])
            else: show(n,j)
