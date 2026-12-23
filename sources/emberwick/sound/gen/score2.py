from compose import *
from score1 import H,pul,oom
S=dict(sharp=True)
# ---------------------------------------------------------------- m_cliffs
ck=H('D major')
trip=['(0? 1? 2?) (3 2? 1?) (0? 1? 3?) (4 3? 2?)','(0? 1? 2?) (3 4? 3?) (2? 1? 2?) (3? 2? 1?)']
ca='D G D A C G Em A'.split()
piece('m_cliffs_a',ck,{
'tune':('flute',0,'| A4 - D5 - - E5 F#5 - | B5! - - - - - A5 G5 | A5 - - F#5 D5 - - - | E5 - - - - - . . | G5 - - E5 C5 - D5 E5 | D5 - - - B4 - D5 - | G5 - F#5 E5 - - B4 - | E5 - - - - - . . |'),
'open':('vio',-11,'| [D4 A4] | [D4 G4] | [D4 A4] | [E4 A4] | [C4 G4] | [D4 G4] | [B3 E4] | [A3 E4] |'),
'low':('celli',-6,'| [D3 A3] | [G2 D3] | [D3 A3] | [A2 E3] | [C3 G3] | [G2 D3] | [E2 B2] | [A2 E3] |'),
'runs':('harp',-6,arp(ca,['0? . 2? . 3? . 2? .','0? 1? 2? 3 . 2? . 1?','0? . 2? . 3? . 2? .','0? 1? 2? 3? 4 3? 2? .'],lo=62,**S)),
'frame':('frame',-13,'| x . . . . . x? . | . . . . x? . . . | x . . . . . x? . | . . x? . x? . . x? |'),
},'music cliffs','Open fifths and a lone flute: the call in the major, A D E F# B, out over the sea.')
cb='Bm G D A Bm C G A'.split()
piece('m_cliffs_b',ck,{
'tune':('flute',0,'| F#5 - - - B5 - A5 F#5 | G5 - - F#5 D5 - - - | A5! - - - F#5 - E5 D5 | E5 - - - C#5 - A4 - | D5 - F#5 - B5! - - - | C6 - - B5 G5 - E5 - | B5 - A5 G5 D5 - - - | E5 - - - - - . . |'),
'horn':('horn',-4,'| . . . . | . B3 D4 G4 | F#4 - - - | . . A3 C#4 | B3 - D4 - | E4 - - - | D4 - G4 - | E4 - - - |'),
'open':('vio',-11,'| [F#4 B4] | [D4 G4] | [D4 A4] | [E4 A4] | [D4 F#4] | [E4 G4] | [D4 G4] | [C#4 E4] |'),
'low':('celli',-6,'| [B2 F#3] | [G2 D3] | [D3 A3] | [A2 E3] | [B2 F#3] | [C3 G3] | [G2 D3] | [A2 E3] |'),
'runs':('harp',-6,arp(cb,trip,lo=62,**S)),
'frame':('frame',-12,'| x . . x? . . x? . | . . x? . x? . . . | x . . x? . . x? . | . . x? . x . x? x? |'),
},'music cliffs','Higher: the flute climbs in long steps, a horn answers from the next spire.')
cc='G D Em Bm G A D D'.split()
piece('m_cliffs_c',ck,{
'tune':('flute',0,'| B5 - - A5 G5 - D5 - | F#5 - - - E5 - D5 - | G5 - B5 - - A5 G5 - | F#5 - - - D5 - - - | A4 - D5 - - E5 G5 - | A5! - - - - - C#6 - | D6! - - - A5 - F#5 - | A5 - - - - - . . |'),
'horn':('horn',-3,'| D4 - G4 - | A4 - - F#4 | E4 - G4 - | B3 - D4 - | B3 - - - | A3 - C#4 E4 | A3 D4 - (E4 F#4) | A4 - - - |'),
'open':('high',-11,'| [D4 G4] | [D4 A4] | [E4 G4] | [F#4 B4] | [D4 G4] | [E4 A4] | [F#4 A4] | [D4 A4] |'),
'low':('celli',-6,'| [G2 D3] | [D3 A3] | [E2 B2] | [B2 F#3] | [G2 D3] | [A2 E3] | [D3 A3] | [D2 A2] |'),
'runs':('harp',-6,arp(cc,trip[::-1],lo=62,**S)),
'frame':('frame',-11,'| X . . x? . . x? . | . x? . x? x . . . | X . . x? . . x? . | x? . x? . x . x x |'),
},'music cliffs','The glide: horn and flute share the call and the flute lands on the high D.')
# ---------------------------------------------------------------- m_tower: the same rising bass, more on every floor
tk=H('D minor',112)
tch='Dm C F Gm Dm Bb C A'.split()          # over D E F G A Bb C C#
tb='| D3 | E3 | F3 | G3 | A3 | Bb3 | C4 | C#4 |'
tb2='| D2 | E2 | F2 | G2 | A2 | Bb2 | C3 | C#3 |'
call='| D5 - - - A4 - - - | . . . . C5 - E5 - | A4 - D5 - - E5 F5 - | Bb5! - - - A5 - G5 - | A5 - - - F5 - D5 - | F5 - - - Bb5 - F5 - | G5 - - E5 G5 - C6 - | A5 - - - E5 - C#5 - |'
stair=arp(tch,['0 1? 2? 3 2? 1? 2? 3?','0? 1? 2 3? 4 3? 2? 1?'],lo=62)
def ost(chs,lo=50,pat='0! 1? 2? 1? 0 1? 2? 1?'): return arp(chs,[pat,pat.replace('2? 1? 0','2? 1? 2')],lo=lo,root=True)
piece('m_tower_a',tk,{
'tune':('box',0,'| D5 - - - A4 - - - | . . . . C5 - E5? - | A4 - D5 - - E5 F5 - | Bb5! - - - A5? - G5 - | A5 - - - F5 - D5? - | F5 - - - . . . . | G5 - - E5? G5 - - - | E5 - - - C#5? - - - |'),
'climb':('celli',-3,tb),
'stair':('harp',-7,stair),
'heart':('deep',-10,'| x . . . | x? . . . | x . . . | x? . x? . |'),
},'music tower','First floor. The bass climbs a stair, D E F G A Bb C C#, and never arrives; the box holds the call.')
piece('m_tower_b',tk,{
'tune':('solo',0,call.replace('5','4').replace('C6','C5').replace('- - - A4 - G4','- - - - - G4')),
'box':('box',-9,'| . . D6? . A5? . . . | . . . . . . . . | . . . . . . . . | . . D6? . Bb5? . . . | . . . . . . A5? . | . . D6? . . . F5? . | . . E6? . C6? . . . | . . A5? . E6? . . . |'),
'climb':('bass',-3,tb2),
'steps':('pulse',-7.5,ost(tch,53)),
'stair':('harp',-9,arp(tch,['. 1? . 3 . 2? . 3?','. 2? . 3 . 1? . 4?'],lo=65)),
'heart':('frame',-12,'| x . . x? . . x? . | x . . . x? . . x? |'),
},'music tower','Second floor: a cello sings the call, the steps start to run.')
piece('m_tower_c',tk,{
'tune':('horn',0,call.replace('5','4').replace('C6','C5').replace('- - - A4 - G4','- - - - - G4')),
'above':('high',-4.5,'| F5 - - - | E5 - G5 - | F5 - - A5 | G5 - - Bb5 | A5 - - - | F5 - - D5 | E5 - - G5 | A5 - - - |'),
'climb':('bass',-3,tb2),
'low':('celli',-12,tb),
'steps':('pulse',-7.5,ost(tch,53,'0! 0? 2? 0? 1 0? 2? 0?')),
'stair':('harp',-9,stair),
'drum':('taiko',-9,'| X . . x? . . x . | x . . x? . x? x . |'),
'rattle':('rattle',-20,'| . . x? . . . x? x? | . . x? . . . x . |'),
},'music tower','Third floor: horns and drums, violins above.')
piece('m_tower_d',tk,{
'tune':('high',0,call),
'horns':('horn',-3,'| A4 - F4 - | G4 - E4 - | D4 - F4 - | Bb4! - D4 G4 | F4 - A4 - | D4 - F4 - | E4 - G4 - | E4 - A4 - |'),
'ahh':('ahh',-6,'| [F4 A4] | [E4 G4] | [F4 A4] | [D4 G4] | [D4 F4] | [F4 Bb4] | [E4 G4] | [E4 A4] |'),
'climb':('bass',-3,tb2),
'low':('celli',-12,tb),
'steps':('pulse',-7.5,ost(tch,53,'0! 0? 2? 0? 1! 0? 2? 0?')),
'stair':('harp',-10,arp(tch,['(0? 1? 2? 3?)  (4 3? 2? 1?) (0? 1? 2? 3?) (4 3? 2? 1?)'],lo=62)),
'drum':('taiko',-7,'| X . . x . . x . | X . x? x . x x (x? x?) |'),
'rattle':('rattle',-18,'| . . x . . . x x? | . . x . x? . x (x x) |'),
},'music tower','Last floor under the lamp room: everything, with voices.')
# ---------------------------------------------------------------- m_boss 6/8, dotted quarter 112
bk=H('C minor',168,'6/8')
def ost6(chs,lo=48,pats=('0! 0? 2? 0 0? 3?','0! 0? 3? 2 0? 1?')): return arp(chs,list(pats),lo=lo,root=True)
bd='| X . . x . x? | x . x? X . . | X . . x . x? | x . x X x? x |'
br='| . . x? . x? . | . x? . . x? x? | . . x? . x? . | . x? x? . x x |'
ba='Cm Cm Ab Ab Fm Fm G G Cm Cm Ab Bb Fm Db G G'.split()
def low6(chs,pat='{0}! - - {0} - {1}?'):
    o=[]
    for c in chs:
        m=midi(re.match(r'[A-G][#b]?',c)[0]+'2'); m=m if m<=46 else m-12
        o.append(pat.format(nm(m),nm(m+7 if m+7<=48 else m-5)))
    return '| '+' | '.join(o)+' |'
piece('m_boss_a',bk,{
'tune':('brass',0,'| G4 - C5 - - D5 | Eb5 - - - - - | Ab5! - - - - G5 | Eb5 - - C5 - - | F5 - - Ab5 - F5 | C5 - - - - - | D5 - - G5 - F5 | D5 - - B4 - - | G4 - C5 - - D5 | Eb5 - F5 G5 - - | Ab5! - - C6 - - | Bb5 - - F5 - D5 | C6 - - Ab5 - F5 | Ab5 - F5 Db5 - - | D5 - - F5 - D5 | G5 - - - - - |'),
'run':('pulse',-5,ost6(ba)),
'low':('bass',-3,low6(ba)),
'held':('vio',-11,pads(ba,55,72,2)),
'drum':('taiko',-7,bd),
'tom':('tom',-14,'| . . . . . x? | . . . . x? x? | . . . . . x? | . . . x x x |'),
'rattle':('rattle',-18,br),
},'music boss fight','Six-eight at a run; brass shouts the call, G C D Eb Ab.',)
bb='Fm Fm Cm Cm Db Db Ab G Cm Eb Fm Ab Bb Bb G G'.split()
piece('m_boss_b',bk,{
'tune':('high',0,'| C6! - - Ab5 - F5 | Ab5 - G5 F5 - - | Eb5 - - G5 - C6 | G5 - - Eb5 - - | F5 - - Ab5 - Db6 | Ab5 - - F5 - - | C6 - Bb5 Ab5 - Eb5 | D5 - - B4 - - | C5 - Eb5 G5 - - | Bb5 - - G5 - Eb5 | Ab5 - - C6 - - | Eb6! - - C6 - Ab5 | D6 - - Bb5 - F5 | F5 - Bb5 D6 - - | B5 - - G5 - D5 | G5 - - - - - |'),
'answer':('brass',-4,'| . . . F4? - Ab4 | C5! - - . . . | . . . G4? - C5 | Eb5 - - . . . | . . . F4 - Ab4 | Db5 - - . . . | . . . Eb4 - Ab4 | G4 - - . . . | Eb4 - - G4 - - | Eb4 - - Bb4 - - | F4 - - Ab4 - - | Eb4 - - Ab4 - - | D4 - - F4 - - | F4 - - Bb4 - - | D4 - - G4 - - | B4 - - D5 - - |'),
'run':('pulse',-5,ost6(bb,48,('0! 2? 3? 0 2? 3?','0! 2? 3? 4 3? 2?'))),
'low':('bass',-3,low6(bb,'{0}! - {0}? {0} - -')),
'drum':('taiko',-7,'| X . x? . x . | X . x? x . x? | X . x? . x . | X . x x x? x |'),
'tom':('tom',-14,'| . . . x? . . | . . . . x? x | . . . x? . . | . x x? . x x |'),
'rattle':('rattle',-18,'| x? . x? . x? . | x? . x? . x x? |'),
},'music boss fight','Strings take the lead high up and the brass answers in between.')
bc='Cm Cm Ab Ab Cm Cm Fm Fm Ab Ab Bb Bb Cm Db G G'.split()
piece('m_boss_c',bk,{
'tune':('brass',0,'| . . . . . . | . . . . . . | . . . . . . | . . . Ab3 - - | C4 - - - - D4 | Eb4 - - - - - | Ab4! - - - - - | F4 - - C4 - - | C4 - Eb4 - - F4 | Ab4 - - - - - | Bb4 - - D5 - F5 | D5 - - Bb4 - - | G4 - C5 - - D5 | F5 - - Ab5 - - | G5! - - - - F5 | D5 - - G5 - - |'),
'choir':('ahh',-12.5,pads(bc,58,74,2)),
'run':('pulse',-3,ost6(bc,48,('0! . 0? . 0 .','0! . 0? 2 . 0?'))),
'low':('bass',-3,low6(bc,'{0}! - - - - -')),
'runs':('high',-8,'| . . . . . . | . . . . . . | . . . . . . | . . . . . . | . . . . . . | . . . . . . | . . . . . . | . . . . . . | Eb5? Ab5? C6? Eb5? Ab5? C6? | Eb5 Ab5? C6? Eb5 Ab5? C6? | F5 Bb5? D6? F5 Bb5? D6? | F5 Bb5? D6? F5 Bb5? D6 | G5 C6? Eb6? G5 C6? Eb6 | Ab5 Db6? F6? Ab5 Db6 F6 | G5 B5 D6 G5 B5 D6 | G5! - - - - - |'),
'drum':('taiko',-7,'| X . . . . . | . . . x? . x? | X . . . . . | . . . x? x? x? | X . . x . . | X . . x . x? | X . . x . . | X . . x x? x? | X . x? x . x? | X . x? x . x? | X . x? x . x | X . x x . x | X x? x X x? x | X x? x X x? x | X x x X x x | X . . X X X |'),
'tom':('tom',-13,'| . x? . . x? . | . x? . . . . | . x? . . x? . | . x? . . . . | . . x? . x? . | . . x? . x? x? | . . x? . x? . | . . x? x? x? x? | . x? . . x? . | . x? . . x? x? | . x? x? . x? x? | . x x? . x x? | . x x . x x | . x x . x x | x x x x x x | x . . . . . |'),
},'music boss fight','It circles in the dark, then storms back up to the call.')
# ---------------------------------------------------------------- m_mothking 160 bpm, 12 bars each
gk=H('D phrygian',160)
gd='| X . . x . . X . | . . x . X . x? x? | X . . x . . X . | . x? x . X . x x |'
def both(b): return b
def king(name,tune,chs,extra,note,low='{0}! - - {0} - - {1}? -',choirdb=0):
    P={'tune':('ahh',choirdb,tune)}
    P.update(extra); lows=[]
    if 'tune2' in P: P['voices']=P.pop('tune'); P={'tune':P.pop('tune2'),**P}
    for c in chs:
        m=midi(re.match(r'[A-G][#b]?',c)[0]+'2'); m=m if m<=46 else m-12
        lows.append(low.format(nm(m),nm(m+7 if m+7<=48 else m-5)))
    P['low']=('bass',-3,'| '+' | '.join(lows)+' |')
    piece(name,gk,P,'music last boss battle',note,lufs=-22)
ka='Dm Eb Bb Gm Dm Bb Eb A Dm Gm Eb A'.split()
fast=['0! 1? 2? 1? 3 2? 1? 2?','0! 2? 1? 2? 3 2? 1? 0?']
king('m_mothking_a','| A4 - D5 - | Eb5 - - F5 | Bb5! - - - | G5 - D5 - | F5 - D5 - | Bb4 - D5 F5 | G5 - Eb5 - | E5 - C#5 A4 | A4 - D5 F5 | Bb5! - G5 - | G5 - Bb5 - | A5 - - - |',ka,{
 'horns':('brass',-4,'| D4! - - A4 | G4 - Eb4? - | F4 - D4 F4 | Bb4 - G4 - | A4 - - F4 | D4 - F4 - | Eb4 - G4 Bb4 | A4 - E4 - | D4 - F4 A4 | G4 - Bb4 - | Bb4 - G4 Eb4 | E4 - C#4 - |'),
 'swarm':('high',-9,arp(ka,fast,lo=62)),
 'drum':('taiko',-5,gd),'tom':('tom',-13,'| . x? . . x? . . x? | x? . . x? . . . . | . x? . . x? . . x? | x . . x . x x x |'),
 'crash':('crash',-18,'| x . . . | . . . . | x? . . . | . . . . | x . . . | . . . . | . . . . | . . . x? |'),
},'The call turned dark: its third note falls a step, A D Eb F Bb, sung by a choir over drums.')
kb='Dm Dm F C Gm Gm Eb A Bb C Eb A'.split()
king('m_mothking_b','| (D5 .) (D5? .) (D5 .) F5 | (F5 .) (D5? .) A4 - | (F5 .) (F5? .) (F5 .) A5 | (G5 .) (E5? .) C5 - | (G5 .) (G5? .) (G5 .) Bb5 | (Bb5 .) (G5? .) D5 - | G5 - - Bb5 | A5 - E5 C#5 | D5 - F5 - | E5 - G5 - | G5 - Bb5 - | A5 - - - |',kb,{
 'horns':('horn',0,'| A3 - - - | D4 - - - | Eb4 - - F4 | - - - - | Bb4! - - - | - - G4 D4 | Bb4 - G4 Eb4 | E4 - - - | F4 - Bb4 - | G4 - C5 - | Eb5! - - Bb4 | C#5 - A4 - |'.replace('Eb4 - - F4 | - - - -','F4 - - - | E4 - G4 -')),
 'swarm':('high',-9,arp(kb,['0! 1? 2? 0 1? 2? 0 2?','3! 2? 1? 3 2? 1? 3 1?'],lo=62)),
 'organ':('organ',-12,pads(kb,57,72,3)),
 'drum':('taiko',-5,'| X . x? . x . x? . | X . x? . x . x x? | X . x? . x . x? . | X . x x . x x x |'),
 'tom':('tom',-13,'| . . x? . . x? . . | . x? . . x? . x? . | . . x? . . x? . . | . x? . x x . x x |'),
 'crash':('crash',-18,'| x . . . | . . . . | . . . . | . . . . | x . . . | . . . . | . . . . | . . . . | x . . . | . . . . | x? . . . | . . x? . |'),
},'A chant in short breaths while the horns drag the call up in long notes.')
kc='Dm Eb Bb Gm F Gm Ab Eb Gm A Bb A'.split()
king('m_mothking_c','| A4 - D5 - | Eb5 - - F5 | Bb5! - - - | D5 - G5 - | C5 - F5 - | G5 - - Bb5 | C6! - - Ab5 | Bb5 - G5 - | Bb5 - D6 - | C#6! - - A5 | D6 - F5 - | E5 - A5 - |',kc,{
 'horns':('brass',-2,'| . . . . | . . A3 - | D4 - F4 - | Bb4! - G4 - | A3 - C4 F4 | Bb4 - G4 - | Ab4 - Eb4 C4 | G4 - Bb4 - | D4 - G4 Bb4 | A4 - E4 C#4 | F4 - Bb4 - | A4 - C#5 - |'.replace('. . A3 -','Bb3 - Eb4 -')),
 'swarm':('high',-8,arp(kc,['(0! 1? 2? 3?) (4 3? 2? 1?) (0 1? 2? 3?) (4 3? 2? 1?)'],lo=62)),
 'organ':('organ',-12,pads(kc,57,72,3)),
 'bells':('bells',-7,'| D4 - - - | . . . . | Bb3 - - - | . . . . | F4 - - - | . . . . | Eb4 - - - | . . . . | G4 - - - | A4? - - - | D4 - - - | A4 - E4? - |'),
 'drum':('taiko',-4,'| X . . x . . X . | x . x . X . x x | X . . x . . X . | x . x . X x x x |'),
 'tom':('tom',-12,'| . x? x? . x? x? . x? | . x? . x . x? . . | . x? x? . x? x? . x? | . x . x . x x x |'),
 'crash':('crash',-17,'| x . . . | . . . . | x . . . | . . . . | x . . . | . . . . | x . . . | . . . . | x . . . | x . . . | x . . . | . . x . |'),
},'The storm: choir, organ and bells, the call climbing from D to F to G and up to a C sharp that will not resolve.')
kd='Dm Dm Gm Gm Bb Bb Eb Eb Gm Gm A A'.split()
king('m_mothking_d','| . . . . | D4 - - - | - - - - | Bb4? - - G4 | F4 - - - | D4 - F4 - | G4 - - - | Bb4 - Eb5 - | D5 - - G5 | Bb5 - - - | A5! - - - | C#5 - E5 A5 |',kd,{
 'tune2':('box',4,'| A5 - D6 - - Eb6 F6? - | Bb5? - - - A5 - F5 - | D6 - - - Bb5? - G5 - | D5? - - G5 - - Bb5? - | F5? - Bb5 - - D6 - - | . . D6? . Bb5? . F5? . | . . Eb6? . Bb5? . G5? . | . . G5? . Bb5? . Eb6? . | D5? G5? Bb5? D6 Bb5? G5? D6 G5? | D5 G5? Bb5 D6 Bb5? G5 D6 Bb5? | A5 C#6? E6 A5 C#6? E6 A5 C#6 | A5 C#6 E6 C#6 A5 E5 C#5 A4 |'),
 'dark':('celli',-8,'| [D3 A3] | [D3 A3] | [G2 D3] | [G2 D3] | [Bb2 F3] | [Bb2 F3] | [Eb3 Bb3] | [Eb3 Bb3] | [G2 D3] | [G2 D3] | [A2 E3] | [A2 E3] |'),
 'swarm':('high',-10,'| '+' | '.join(['. . . .']*4)+' | '+arp(kd[4:],['0? 1? 2? 1? 3? 2? 1? 2?','0 1? 2? 1? 3 2? 1? 2?'],lo=62).strip()[1:]),
 'drum':('taiko',-7,'| X . . . . . . . | . . . . . . x? . | X . . . . . . . | . . . . x? . x? . | X . . . x . . . | . . x? . x . x? . | X . . . x . . . | . . x? . x . x? x? | X . x? . X . x? . | X . x? x X . x x | X x x x X x x x | X . X . X X X X |'),
 'crash':('crash',-19,'| . . . . | . . . . | . . . . | . . . . | . . . . | . . . . | . . . . | . . . . | x? . . . | . . . . | x . . . | . . . . |'),
},'The eye of the storm: a music box, alone, plays the turned call; the drums find it again.',low='{0} - - - - - - -',choirdb=-2)
# ---------------------------------------------------------------- m_dawn
dk=H('D major')
da='D G Bm A Bm G Em A'.split()
piece('m_dawn_a',dk,{
'tune':('flute',0,'| A4 - D5 - - E5 F#5 - | B5! - - - - - A5 - | F#5 - - - D5 - - - | E5 - - - - - . . | D5 - F#5 - B5 - A5 - | G5 - - F#5 D5 - B4 - | E5 - - G5 - - F#5 - | E5 - - - C#5 - A4 - |'),
'box':('box',-9,'| . . . . A5? . . . | . . D6? . . . B5? . | . . . . . . F#5? . | . . A5? . E6? . C#6? . | . . . . . . . . | . . B5? . . . D6? . | . . . . B5? . . . | . . A5? . E5? . . . |'),
'warm':('vio',-8,'| [F#3 A3] | [G3 B3] | [F#3 B3] | [E3 A3] | [F#3 B3] | [G3 B3] | [G3 B3] | [E3 A3] |'),
'low':('celli',-6,'| D3 | G2 | B2 | A2 - - C#3 | B2 | G2 | E2 - - G2 | A2 |'),
'broken':('harp',-7,arp(da,['0 1? 2? 3? 4 3? 2? 1?','0 1? 2? 3? 4? 5? 4? 2?'],lo=62,**S)),
},'music calm dawn','First light: the call whole and unhurried on a flute, in the major.')
db='D G Bm F#m G D Em A'.split()
piece('m_dawn_b',dk,{
'tune':('high',0,'| A4 - D5 - - E5 F#5 - | B5! - - - A5 - G5 - | F#5 - - - - - E5 D5 | C#5 - - - A4 - - - | B4 - D5 - - E5 G5 - | A5! - - - F#5 - D5 - | G5 - - F#5 E5 - - - | A5 - - - - - - - |'),
'horns':('horn',-4,'| F#4? - - D4 | D4 - G4! - | D4 - - F#4 | A3 - C#4 F#4 | D4 - - B3 | A3 D4 - (E4 F#4) | B4 - - G4 | E4 - C#4 - |'),
'ahh':('ahh',-10,pads(db,57,71,3,True)),
'low':('celli',-5,'| [D3 A3] | [G2 D3] | [B2 F#3] | [F#2 C#3] | [G2 D3] | [D3 A3] | [E2 B2] | [A2 E3] |'),
'broken':('harp',-5,arp(db,['0 1? 2? 3? 4 3? 2? 1?','0 2? 1? 3? 2? 4? 3? 5?'],lo=62,**S)),
'swell':('crash',-24,'| . . . . | x? . . . | . . . . | . . . . | . . . . | x? . . . | . . . . | . . . . |'),
'drum':('frame',-14,'| x . . . | x? . . . | x . . . | x? . x? . |'),
},'music calm dawn','The sun over the edge: strings and voices take the call, the horns hand it back.')
dc='D Bm G A Bb C D D'.split()
piece('m_dawn_c',dk,{
'tune':('high',0,'| A4 - D5 - - E5 F#5 - | D6! - - - C#6 - B5 - | B5 - - - A5 - G5 - | A5 - - - E5 - - - | F5 - Bb5 - D6! - - - | E6! - - - C6 - G5 - | D6! - - - A5 - F#5 - | D5 - - - - - . . |'),
'horns':('horn',-3,'| D4? - F#4 A4 | B4! - F#4 D4? | D4 - G4 B4 | C#5 - A4 - | Bb4 - F4 D4 | G4 - C5 - | A3 D4 - (E4 F#4) | A4 - - - |'),
'ahh':('ahh',-5,pads(dc,57,72,3,True)),
'low':('celli',-5,'| [D3 A3] | [B2 F#3] | [G2 D3] | [A2 E3] | [Bb2 F3] | [C3 G3] | [D3 A3] | [D2 A2] |'),
'deep':('bass',-7,'| D2 | B1 | G1 | A1 | Bb1 | C2 | D2 | D2 - - . |'),
'broken':('harp',-9.5,arp(dc,['(0? 1? 2? 3?) (4 3? 2? 1?) (0? 1? 2? 3?) (4 5? 4? 3?)'],lo=62,**S)),
'bells':('bells',-11,'| D4 - - - | . . . . | . . . . | . . . . | . . . . | . . . . | D5 - A4? - | D4 - - - |'),
'swell':('crash',-21,'| . . . . | x . . . | . . . . | . . . . | x? . . . | x . . . | x . . . | . . . . |'),
'drum':('taiko',-9,'| X . . . | x . . x? | X . . . | x . x? x? | X . . . | X . x x | X . . . | . . . . |'),
},'music calm dawn','The lamp is lit: for the first time the call goes all the way home, A D E F# and up to the high D.')
if __name__=='__main__':
    names=[n for n in M if len(sys.argv)<2 or any(a in n for a in sys.argv[1:])]
    if len(sys.argv)<2: names=[n for n in names if n.split('_')[1] not in('night','village','lowwick','mine')]
    with ThreadPoolExecutor(3) as ex:
        def go(n):
            try: return n,solve(n)
            except Exception as e: return n,e
        for n,j in ex.map(go,names):
            if isinstance(j,Exception): print(n,'ERR',str(j)[:900])
            else: show(n,j)
