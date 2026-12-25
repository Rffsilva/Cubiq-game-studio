"""What both fighters share: an anime head of our own shapes, laid over the head of a real `person` body,
and locks of hair. Everything returns lines of Clay text."""
import math
# Numbers in heads: x forward, y up from the chin, z right, in S (chin to crown of the drawn head).
def P(l): return ' '.join(f'{a:.4f},{b:.4f}' for a,b in l)
def face(S,cy,cx,jaw=1.0,iris=('#d8481c','#ffb24a','#5a1408'),brow='#5c0d18',browk=1.0,female=1,mood='set',eye=1.0,lash=1.0,big=1.0):
    """A drawn head: chin at height cy on the head joint, middle at cx."""
    s=S; L=[]; a=L.append
    X=lambda v:cx+v*s
    Y=lambda v:cy+v*s
    q=lambda v:v*s
    n=lambda *p:','.join(f'{v:.4f}' for v in p)
    a('part face on head care=3')
    # skull, cheeks, jaw to a small chin
    a(f'  ball at={n(X(-.05),Y(.62),0)} size={n(q(.92),q(.80),q(.80))} color=skin')
    a(f'  ball at={n(X(.10),Y(.40),0)} size={n(q(.66),q(.62),q(.66))} blend={q(.10):.4f} color=skin')
    j=jaw
    a(f'  hull {n(X(.02),Y(.30),q(.235*j))} {n(X(.02),Y(.30),-q(.235*j))} {n(X(.27),Y(.36),q(.21*j))} {n(X(.27),Y(.36),-q(.21*j))} {n(X(.06),Y(.17),q(.19*j))} {n(X(.06),Y(.17),-q(.19*j))} {n(X(.31),Y(.055),q(.03*j))} {n(X(.31),Y(.055),-q(.03*j))} {n(X(.25),Y(.035),q(.055*j))} {n(X(.25),Y(.035),-q(.055*j))} round={q(.035):.4f} blend={q(.075):.4f} color=skin')
    # the plane under the brow lies a little deeper
    a(f'  dent ball at={n(X(.42),Y(.47),q(.165))} r={q(.10):.4f} by={q(.018):.4f} pair')
    # nose: a small ridge and tip
    a(f'  tube {n(X(.375),Y(.46),0)} {n(X(.43),Y(.345),0)} {n(X(.455),Y(.295),0)} {n(X(.40),Y(.262),0)} r={q(.012):.4f},{q(.016):.4f},{q(.017):.4f},{q(.01):.4f} blend={q(.035):.4f} color=skin')
    # ears
    a(f'  ball at={n(X(-.03),Y(.42),q(.385))} size={n(q(.13),q(.21),q(.05))} turn=-10,6,-20 blend={q(.02):.4f} pair color=skin')
    a(f'  paint ball at={n(X(-.01),Y(.425),q(.41))} size={n(q(.06),q(.12),q(.04))} blend={q(.02):.4f} pair color=skin_shade')
    def paint(pts,col,smooth=True,blend=None,x=.42,thick=.5,pair=True):
        a(f'  paint plate plane=front at={n(X(x),Y(0),0)} thick={q(thick):.4f} '+' '.join(f'{q(z):.4f},{q(y):.4f}' for z,y in pts)+(' smooth' if smooth else '')+(' pair' if pair else '')+(f' blend={q(blend):.4f}' if blend else '')+f' color={col}')
    def oval(z,y,rz,ry,col,blend=None,pair=True,k=14):
        paint([(z+rz*math.cos(i*2*math.pi/k),y+ry*math.sin(i*2*math.pi/k)) for i in range(k)],col,True,blend,pair=pair)
    ez,ey=.176,.425
    k=big
    shout=mood=='shout'; op=eye*(1.08 if shout else 1.0)
    W=lambda pts:[(ez+z*k,ey+y*k*(op if y>-.02 else 1)) for z,y in pts]
    up=[(-.103,-.012),(-.072,.036),(-.015,.062),(.045,.056),(.098,.022)]
    lo=[(.082,-.030),(.035,-.062),(-.030,-.064),(-.078,-.044)]
    # soft shade under the lid, blush, then the eye
    paint(W([(-.12,-.02),(-.08,.06),(-.01,.09),(.06,.084),(.12,.04),(.09,-.045),(.03,-.08),(-.04,-.08),(-.09,-.06)]),'skin_shade',blend=.02)
    paint(W(up+lo),'eye_white')
    iz=ez-.004*k; iy=ey-.004
    oval(iz,iy,.056*k,.070*k,'iris_rim')
    oval(iz,iy,.048*k,.062*k,'iris')
    oval(iz,iy-.026*k,.036*k,.030*k,'iris_light',blend=.012)
    oval(iz,iy+.004*k,.020*k,.032*k,'iris_rim')
    # what the iris passes the lids is skin again
    paint([(ez+z*k,ey+y*k) for z,y in [(-.10,-.078),(-.03,-.0665),(.035,-.0645),(.09,-.045),(.09,-.12),(-.10,-.12)]],'skin',smooth=False)
    # lash line: thick over the eye, a flick at the outer end
    t=.019*lash*k
    top=W([(-.112,-.022),(-.076,.040),(-.015,.066),(.047,.060),(.100,.026)])
    body=top+[(ez+.140*k,ey+.052*k*op)]+[(ez+.112*k,ey+.060*k*op),(ez+.052*k,ey+(.062*op)*k+t*1.35),(ez-.015*k,ey+.066*k*op+t*1.2),(ez-.082*k,ey+.040*k*op+t*.8)]
    paint(body,'line',smooth=False)
    if female: paint(W([(.088,-.012),(.106,.022),(.094,-.030),(.045,-.063),(.040,-.058)]),'line',smooth=False)
    paint([(ez+.0*k,ey-.0635*k),(ez+.045*k,ey-.060*k),(ez+.045*k,ey-.067*k),(ez+.0*k,ey-.070*k)],'line',smooth=False)
    # light in the eye: the same side on both, as one sun makes it
    for sd in (1,-1):
        c=sd*iz-.020*k
        oval(c,iy+.030*k,.017*k,.019*k,'spark',pair=False)
        oval(sd*iz+.021*k,iy-.030*k,.008*k,.010*k,'spark',pair=False)
    # crease of the lid
    paint([(ez-.07*k,ey+(.062*op)*k+.030),(ez+.0*k,ey+.066*k*op+.050),(ez+.07*k,ey+.060*k*op+.042),(ez+.0*k,ey+.066*k*op+.044)],'skin_deep',smooth=False)
    # brows: down to the nose = resolve
    b=.018*browk; d={'set':-.030,'shout':-.045,'calm':-.005}[mood]
    by=ey+.128*op*k+(.0 if female else -.012)
    paint([(.060,by+d),(.120,by+.020+d*.45),(.200,by+.036),(.300,by+.012),(.205,by+.036+b),(.120,by+.020+d*.45+b*1.35),(.058,by+d+b*1.3)],'brow',smooth=False)
    # nose shadow, mouth
    paint([(-.004,.292),(.022,.268),(.006,.262),(-.016,.268)],'skin_deep',smooth=False,pair=False)
    if shout:
        m=[(-.085,.205),(-.04,.222),(0,.217),(.04,.222),(.085,.205),(.070,.150),(.035,.112),(-.035,.112),(-.070,.150)]
        a(f'  cut plate plane=front at={n(X(.46),Y(0),0)} thick={q(.22):.4f} '+' '.join(f'{q(z):.4f},{q(y):.4f}' for z,y in m)+' smooth color=mouth')
        a('  // the hollow is painted too: a cut alone keeps the colour of skin')
        paint(m,'mouth',pair=False)
        paint([(-.078,.206),(0,.224),(.078,.206),(.066,.188),(0,.194),(-.066,.188)],'teeth',pair=False,x=.40,thick=.3)
        oval(0,.128,.036,.020,'tongue',pair=False)
        L_=[(-.092,.205),(-.04,.229),(0,.223),(.04,.229),(.092,.205),(.04,.221),(0,.216),(-.04,.221)]
        paint(L_,'mouth',smooth=False,pair=False)
        paint([(-.03,.092),(.03,.092),(.0,.085)],'skin_deep',smooth=False,pair=False)
    else:
        dn=-.010 if mood=='set' else .006
        w=.066 if female else .082
        paint([(-w,.196+dn),(-.03,.200),(0,.196),(.03,.200),(w,.196+dn),(.03,.1915),(0,.1875),(-.03,.1915)],'mouth_line',smooth=False,pair=False)
        paint([(-.028,.160),(.028,.160),(0,.150)],'skin_deep' ,smooth=False,pair=False,x=.40)
    return L
def colours(skin,shade,deep,iris,brow,line='#1c0c10'):
    return [f'color skin {skin} rough=0.75',f'color skin_shade {shade} rough=0.75',f'color skin_deep {deep} rough=0.8',
     'color eye_white #fbf6f2 rough=0.35',f'color iris {iris[0]} rough=0.3',f'color iris_light {iris[1]} rough=0.3 glow=0.12',f'color iris_rim {iris[2]} rough=0.3',
     'color spark #ffffff rough=0.2 glow=0.25',f'color line {line} rough=0.7',f'color brow {brow} rough=0.8','color mouth #5a1418 rough=0.6','color teeth #fbf7f2 rough=0.4','color tongue #cf5a5a rough=0.6','color mouth_line #7a2a26 rough=0.7']
def lock(pts,r,col,wide='right',flat=.45,extra=''):
    """A lock of hair: round strands side by side that run to one point. (One flat tube shows ribs.)"""
    n=1 if flat>=.8 else 2 if flat>=.55 else 3
    ax=2 if wide=='right' else 0; out=[]
    for k in range(n):
        c=(k-(n-1)/2)/max(1,(n-1)/2) if n>1 else 0
        rr=[max(.0035,a*(flat if n>1 else 1)*(1.0 if c else 1.12)) for a in r]
        P_=[]
        for i_,(q_,a,b) in enumerate(zip(pts,r,rr)):
            v=list(q_); v[ax]+=c*max(0,a-b*.75)
            if c and i_==len(pts)-1: v=[v[m_]*.8+pts[-2][m_]*.2 for m_ in range(3)]
            P_.append(v)
        out.append('  tube '+' '.join(','.join(f'{v:.4f}' for v in q_) for q_ in P_)+' r='+','.join(f'{a:.4f}' for a in rr)+(f' blend=0.004' if k else '')+f' color={col}{extra}')
    return '\n'.join(out)
