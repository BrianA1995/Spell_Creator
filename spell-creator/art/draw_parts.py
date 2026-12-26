"""Draws the starter parts, in code only. Run it again to draw them again:  python draw_parts.py
It never touches a file it did not make: put your own PNG in any of the folders and it is left alone. Grey only: bright = hot, the spell brings the colour.
Things with a direction point right."""
import math, os, sys, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE=os.path.dirname(os.path.abspath(__file__)); S=512; pi=math.pi
P=lambda r,a:(r*math.cos(a),r*math.sin(a))
def curve(p,k=14,closed=False):
    p=[tuple(map(float,q)) for q in p]; q=[p[-1]]+p+p[:2] if closed else [p[0]]+p+[p[-1]]; o=[]
    for i in range(1,len(q)-2):
        a,b,c,d=q[i-1:i+3]
        for j in range(k):
            t=j/k; o.append(tuple(.5*(2*b[z]+(c[z]-a[z])*t+(2*a[z]-5*b[z]+4*c[z]-d[z])*t*t+(3*b[z]-a[z]-3*c[z]+d[z])*t**3) for z in (0,1)))
    return o if closed else o+[p[-1]]
class C:
    def __init__(s): s.a=Image.new('L',(S,S),0); s.t=Image.new('L',(S,S),128); s.A=ImageDraw.Draw(s.a); s.T=ImageDraw.Draw(s.t)
    def q(s,p): return [((x+1)/2*S,(y+1)/2*S) for x,y in p]
    def on(s,v): return (s.A,255) if v is None else (s.A,0) if v=='cut' else (s.T,v)
    def poly(s,p,v=None): d,f=s.on(v); d.polygon(s.q(p),fill=f)
    def shape(s,p,v=None): s.poly(curve(p,closed=True),v)
    def dot(s,x,y,r,ry=None,v=None): d,f=s.on(v); ry=ry or r; d.ellipse(s.q([(x-r,y-ry),(x+r,y+ry)])[0]+s.q([(x+r,y+ry)])[0],fill=f)
    def line(s,p,w,v=None,smooth=True):
        """a stroke; w is one width, or widths along it"""
        c=curve(p,24) if smooth and len(p)>2 else [(p[i][0]+(p[i+1][0]-p[i][0])*t/40,p[i][1]+(p[i+1][1]-p[i][1])*t/40) for i in range(len(p)-1) for t in range(41)]
        w=w if isinstance(w,(list,tuple)) else [w,w]; n=len(c)
        for i,(x,y) in enumerate(c): u=i/max(n-1,1)*(len(w)-1); j=min(int(u),len(w)-2); s.dot(x,y,max(w[j]+(w[j+1]-w[j])*(u-j),.004),v=v)
    def save(s,path,size=128):
        a=s.a; h=sum(np.asarray(a.filter(ImageFilter.GaussianBlur(S*r)),float)/255*k for r,k in((.012,.2),(.035,.35),(.08,.45))); m=np.asarray(a,float)/255
        h=np.clip((h*m-.42)/(max((h*m).max(),.6)-.42),0,1); tone=(.2+.8*h**.8)*(np.asarray(s.t.filter(ImageFilter.GaussianBlur(1.5)),float)/128)
        g=Image.fromarray(np.uint8(np.clip(tone,0.04,1)*255)); im=Image.merge('LA',(g,a.filter(ImageFilter.GaussianBlur(1)))).resize((size,size),Image.LANCZOS); put(im.convert('RGBA'),path)
mine={}; MADE=os.path.join(HERE,'.drawn.json'); made=json.load(open(MADE)) if os.path.exists(MADE) else []
def put(im,path):
    f=os.path.join(HERE,path+'.png'); os.makedirs(os.path.dirname(f),exist_ok=True)
    if os.path.exists(f) and path not in made: print('kept yours:',path); return
    im.save(f); mine[path]=1
D,L,H=70,175,235 # detail tones: dark, light, hot
# ------------------------------------------------------------------ bodies: three really different ones of each shape
def blade(c,v):
    if v==0: c.shape([(-.55,-.13),(.3,-.17),(.95,0),(.3,.17),(-.55,.13)]); c.line([(-.5,0),(.75,0)],[.03,.012],D); c.poly([(-.62,-.36),(-.5,-.36),(-.44,0),(-.5,.36),(-.62,.36),(-.56,0)]); c.line([(-.92,0),(-.55,0)],.06); c.dot(-.92,0,.09)
    if v==1: c.shape([(-.8,.32),(-.2,.2),(.4,-.12),(.92,-.62),(.7,.02),(.2,.46),(-.4,.56)]); c.line([(-.6,.4),(0,.3),(.6,-.16)],[.02,.05,.02],L); c.line([(-.95,.42),(-.7,.4)],.07)
    if v==2:
        up=[(-.8+i*.22,-.16-(.16 if i%2 else 0)) for i in range(7)]; c.poly(up+[(.95,.02)]+[(x+.08,-y*.9) for x,y in up[::-1]]); c.line([(-.75,0),(.7,.01)],[.05,.02],D); c.dot(-.62,0,.12,v='cut')
def spike(c,v):
    if v==0: c.poly([(-.8,-.3),(.95,0),(-.8,.3),(-.6,0)]); c.line([(-.6,0),(.8,0)],[.05,.01],H)
    if v==1:
        for i in range(-2,3): a=i*.32; c.poly([(-.7,i*.1-.1),(P(1.5-abs(i)*.25,a)[0]-.62,P(1.5-abs(i)*.25,a)[1]*.8),(-.7,i*.1+.1)])
        c.dot(-.65,0,.24)
    if v==2: 
        c.line([(-.85,.1),(-.2,-.1),(.4,.08),(.95,0)],[.16,.13,.08,.01])
        for x,y,s in((-.55,0,-1),(-.25,-.08,1),(.08,0,-1),(.38,.06,1)): c.poly([(x-.1,y),(x+.24,y+s*.36),(x+.13,y)])
def orb(c,v):
    if v==0: c.dot(0,0,.72); c.line([P(.5,a/10) for a in range(20,50)],[.01,.05,.01],L); c.dot(-.24,-.26,.14,v=H)
    if v==1: 
        c.dot(0,0,.42)
        for k in range(3): c.line([(P(.85,a*2*pi/40)[0]*math.cos(k*pi/3)-P(.3,a*2*pi/40)[1]*math.sin(k*pi/3),P(.85,a*2*pi/40)[0]*math.sin(k*pi/3)+P(.3,a*2*pi/40)[1]*math.cos(k*pi/3)) for a in range(41)],.03)
    if v==2: 
        c.shape([P(.62+.12*math.sin(i*2.4),i*pi/6) for i in range(12)])
        for i in range(5): x,y=P(.32,i*1.257+.3); c.dot(x,y,.13,v=D if i%2 else H)
def ring(c,v):
    if v==0: c.dot(0,0,.85); c.dot(0,0,.6,v='cut')
    if v==1:
        for i in range(12): a=i*pi/6; c.poly([P(.6,a-.2),P(.95,a),P(.6,a+.2)])
        c.dot(0,0,.7); c.dot(0,0,.55,v='cut')
    if v==2:
        for i in range(3): a=i*2*pi/3; c.line([P(.72,a+j*.16) for j in range(11)],[.02,.13,.17,.02])
        for i in range(3): x,y=P(.72,i*2*pi/3+1.86); c.dot(x,y,.09)
def crescent(c,v):
    if v==0: c.dot(0,0,.85); c.dot(-.34,0,.74,v='cut')
    if v==1: c.line([P(.72,-1.9+i*.38) for i in range(11)],[.01,.12,.24,.12,.01]); c.line([P(.45,-1.2+i*.24) for i in range(11)],[.01,.07,.01])
    if v==2:
        c.line([P(.7,-1.5+i*.3) for i in range(11)],[.01,.18,.22,.18,.01])
        for a in(-.9,-.3,.3,.9): x,y=P(.78,a); c.poly([P(.75,a-.13),P(1.0,a),P(.75,a+.13)])
def star(c,v):
    k,i_=((5,.38),(4,.2),(8,.5))[v]; c.poly([P(.95 if j%2==0 else (i_ if v<2 else .5),j*pi/k) for j in range(2*k)])
    for j in range(k): c.line([(0,0),P(.75,j*2*pi/k)],[.05,.01],H if v!=2 else D)
    if v==2: c.dot(0,0,.2,v='cut')
def shard(c,v):
    if v==0: c.poly([(-.7,-.1),(-.2,-.42),(.9,-.05),(.1,.4),(-.6,.28)]); c.poly([(-.7,-.1),(-.2,-.42),(.05,-.02)],L); c.poly([(.05,-.02),(.9,-.05),(.1,.4)],D)
    if v==1:
        for x,y,l,a,w in((-.3,0,1.2,0,.2),(-.4,.12,.85,.5,.15),(-.4,-.12,.8,-.55,.14)): q=P(l,a); n=P(w,a+pi/2); c.poly([(x-n[0]*.5,y-n[1]*.5),(x+q[0]*.7-n[0],y+q[1]*.7-n[1]),(x+q[0],y+q[1]),(x+q[0]*.7+n[0],y+q[1]*.7+n[1]),(x+n[0]*.5,y+n[1]*.5)]); c.line([(x,y),(x+q[0]*.9,y+q[1]*.9)],.02,H)
    if v==2:
        for p,t in(([(-.8,-.2),(-.3,-.5),(-.1,-.1),(-.45,.12)],L),([(-.02,-.55),(.45,-.3),(.1,-.02)],128),([(.2,.0),(.92,-.12),(.55,.4)],L),([(-.5,.25),(-.02,.05),(.35,.5),(-.15,.62)],D+30)): c.poly(p); c.poly(p,t)
def chain(c,v):
    if v<2:
        for i in range(4): x=-.72+i*.48; c.dot(x,0,.3,.2 if i%2==0 else .09); c.dot(x,0,.17,.09,'cut') if i%2==0 else c.dot(x,0,.2,.03,H)
        if v==1: c.poly([(.62,-.3),(1,0),(.62,.3),(.74,0)])
    else:
        for i in range(10): x,y=P(.68,i*pi/5); c.dot(x,y,.17 if i%2 else .1)
        for i in range(1,10,2): x,y=P(.68,i*pi/5); c.dot(x,y,.08,v='cut')
def claw(c,v):
    if v==0:
        for y,l in((-.42,.8),(0,1),(.42,.8)): c.line([(-.8*l,y-.12),(0,y-.14),(.88*l,y+.16)],[.02,.13,.005])
    if v==1:
        for i in range(4): y=-.5+i*.33; c.line([(-.55,y*.5),(.1,y*1.1-.06),(.8-abs(i-1.5)*.15,y*1.1+.14)],[.15,.12,.005])
        c.dot(-.6,0,.34)
    if v==2: c.line([(-.7,.55),(-.5,-.3),(.2,-.6),(.85,-.05)],[.26,.24,.17,.005]); c.line([(-.55,.35),(-.35,-.2),(.2,-.42)],[.02,.05,.01],L)
def eye(c,v):
    if v==0: c.shape([(-.92,0),(-.4,-.4),(.4,-.4),(.92,0),(.4,.4),(-.4,.4)]); c.dot(0,0,.35,v=60); c.dot(0,0,.24,v=H); c.dot(0,0,.1,v=20)
    if v==1:
        c.dot(0,0,.55); c.dot(0,0,.38,v=H); c.dot(0,0,.08,.34,v=15)
        for i in range(10): a=i*pi/5; c.line([P(.6,a),P(.95,a+.12)],[.06,.005])
    if v==2: c.shape([(-.95,.1),(-.3,-.45),(.5,-.38),(.95,.1),(.4,.22),(-.4,.26)]); c.dot(.05,-.05,.2,v=H); c.dot(.05,-.05,.09,v=15); [c.line([(x,-.3),(x*1.35,-.75)],[.05,.005]) for x in(-.5,-.17,.17,.5)]; c.line([(-.1,.25),(-.15,.75)],[.06,.01])
def wing(c,v):
    n=(6,5,4)[v]
    for i in range(n):
        a=-1.35+i*(.32 if v!=1 else .36); l=1.35-i*.13
        if v==0: x,y=P(l,a); c.line([(-.6,.55),(-.6+x*.5,.55+y*.55),(-.6+x,.55+y*.95)],[.06,.13,.02]); c.line([(-.6,.55),(-.6+x*.9,.55+y*.86)],.012,D)
        elif v==1: x,y=P(l,a); c.line([(-.6,.6),(-.6+x,.6+y)],[.05,.02])
        else: x,y=P(l,a); c.line([(-.6,.5),(-.6+x*.6,.5+y*.4),(-.6+x,.5+y)],[.02,.09,.005])
    if v==1: pts=[(-.6+P(1.35-i*.13,-1.35+i*.36)[0],.6+P(1.35-i*.13,-1.35+i*.36)[1]) for i in range(5)]; m=[]; [m.extend([pts[i],((pts[i][0]+pts[i+1][0])/2*.82-.1,(pts[i][1]+pts[i+1][1])/2*.82+.1)]) for i in range(4)]; c.poly([(-.6,.6)]+m+[pts[-1]]); [c.line([(-.6,.6),p],[.03,.012],H) for p in pts]
def skull(c,v):
    if v==2: c.shape([(-.75,-.35),(-.1,-.55),(.45,-.3),(.95,-.05),(.9,.2),(.2,.3),(-.5,.4),(-.85,.1)]); c.dot(.05,-.12,.15,v=15); c.dot(.72,0,.05,v=15); [c.poly([(.3+i*.15,.22),(.36+i*.15,.45),(.42+i*.15,.2)]) for i in range(4)]; c.line([(-.4,-.4),(-.8,-.85)],[.1,.01]); return
    c.dot(0,-.18,.62,.58); c.shape([(-.36,.2),(.36,.2),(.3,.72),(-.3,.72)])
    for s in(-1,1): c.shape([(s*.12,-.02),(s*.24,-.24),(s*.44,-.14),(s*.38,.1)],12); 
    c.poly([(0,.08),(-.08,.26),(.08,.26)],15)
    for x in(-.18,0,.18): c.line([(x,.46),(x,.72)],.018,25)
    if v==1: [c.line([(s*.4,-.55),(s*.78,-.62),(s*.86,-.98)],[.15,.12,.005]) for s in(-1,1)]; c.line([(-.05,-.7),(.05,-.5),(-.04,-.36)],.018,30)
def hand(c,v):
    if v==0:
        c.shape([(-.75,-.28),(-.2,-.36),(.05,-.3),(.05,.32),(-.25,.4),(-.75,.28)])
        for y,l in((-.26,.75),(-.08,.92),(.1,.88),(.27,.7)): c.line([(-.1,y),(l,y*1.25)],[.1,.07])
        c.line([(-.45,-.25),(-.15,-.62),(.12,-.72)],[.12,.1,.06]); c.dot(-.25,.02,.14,v=H)
    if v==1:
        c.dot(-.1,0,.46,.42)
        for i in range(4): y=-.32+i*.21; c.line([(.1,y),(.4,y)],.1); c.line([(.02,y+.1),(.45,y+.1)],.012,D)
        c.line([(-.2,.42),(.3,.4)],.11); c.line([(-.95,0),(-.4,0)],.24)
    if v==2: 
        c.dot(-.45,0,.24)
        for i in range(5): a=-1+i*.5; x,y=P(.62,a); z=P(1.18,a*.75); c.line([(-.45,0),(-.45+x,y),(-.35+z[0],z[1]*.9)],[.09,.06,.01]); c.dot(-.45+x,y,.075)
def flower(c,v):
    n=(6,8,5)[v]
    for i in range(n):
        a=i*2*pi/n
        if v==0: x,y=P(.5,a); c.dot(x,y,.3); c.line([P(.2,a),P(.7,a)],[.04,.01],D)
        if v==1: x,y=P(.95,a); q,w=P(.5,a-.32),P(.5,a+.32); c.shape([(0,0),q,(x,y),w])
        if v==2: c.shape([P(.1,a),P(.6,a-.5),P(.92,a-.18),P(.72,a),P(.92,a+.18),P(.6,a+.5)]); c.line([P(.2,a),P(.6,a)],[.05,.01],L)
    c.dot(0,0,.22); c.dot(0,0,.2,v=H if v else D); c.dot(0,0,.08,v=D)
def feather(c,v):
    if v==0: c.shape([(-.6,.06),(-.1,-.24),(.5,-.24),(.95,-.04),(.5,.2),(-.1,.26)]); c.line([(-.98,.12),(-.3,.03),(.85,-.03)],[.03,.02],H); [c.line([(x,.02),(x+.18,s*.24)],.014,D) for x in(-.3,-.05,.2,.45) for s in(-1,1)]
    if v==1: c.line([(-.95,.4),(-.2,.2),(.5,-.3)],[.02,.03,.02]); c.dot(.55,-.32,.36,.32); c.dot(.58,-.34,.2,v=H); c.dot(.58,-.34,.09,v=20); [c.line([(-.5+i*.2,.3-i*.09),(-.35+i*.2,.62-i*.12)],[.04,.005]) for i in range(5)]; [c.line([(-.5+i*.2,.3-i*.09),(-.55+i*.2,-.02-i*.09)],[.04,.005]) for i in range(5)]
    if v==2: [c.line([(-.8,s*.06),(-.8+l*.6,s*(.1+w)),(-.8+l,s*w*.6)],[.02,.1,.005]) for s in(-1,1) for l,w in((1.1,.42),(1.45,.26),(1.7,.08))]
def rune(c,v):
    l=([[(-.4,-.8),(-.4,.8)],[(-.4,-.7),(.4,-.2),(-.4,.2)],[(-.1,.1),(.45,.75)]],[[(0,-.85),(0,.85)],[(-.55,-.5),(0,-.05),(.55,-.5)],[(-.55,.5),(0,.05),(.55,.5)]],[[(-.5,-.7),(.5,.1),(-.1,.75)],[(.5,-.7),(-.5,.1)],[(-.6,.6),(-.2,.3)]])[v]
    for p in l: c.line(p,.1,smooth=False)
    if v==1: [c.dot(x,y,.1) for x in(-.55,.55) for y in(0,)]
    if v==2: c.dot(.35,.6,.1)
def spiral(c,v):
    n,t=((1,2.4),(3,.9),(2,1.3))[v]
    for k in range(n): c.line([P(.06+.84*i/24,k*2*pi/n+i/24*t*2*pi) for i in range(25)],[.03,.1,.12,.02] if v else [.02,.07,.1,.03])
    if v==1: c.dot(0,0,.16)
def serpent(c,v):
    if v==0: c.line([(-.95,.1),(-.6,-.35),(-.2,.3),(.2,-.3),(.62,0)],[.01,.1,.14,.13,.11]); c.shape([(.45,-.12),(.72,-.2),(.98,.0),(.72,.2),(.45,.12)]); c.dot(.74,-.06,.035,v=15); c.dot(.74,.07,.035,v=15)
    if v==1: c.line([P(.2+.6*i/20,-i*.42) for i in range(21)][::1],[.08,.15,.13,.01]); c.shape([P(.25,.6),P(.3,-.6),P(.1,2),P(.2,3.4)]); 
    if v==2: c.line([(.2,-.62),(-.45,-.5),(-.65,.1),(-.1,.6),(.6,.35),(.62,-.2)],[.05,.13,.15,.13,.08,.005]); c.shape([(.05,-.8),(.5,-.72),(.62,-.52),(.45,-.42),(.1,-.44)]); c.poly([(.55,-.5),(.72,-.32),(.42,-.46)]); c.dot(.32,-.64,.04,v=15); c.poly([(.1,-.75),(-.12,-.98),(.24,-.8)])
def shield(c,v):
    if v==0: p=[(-.62,-.7),(0,-.86),(.62,-.7),(.6,.1),(0,.92),(-.6,.1)]; c.shape(p); c.shape([(x*.7,y*.7) for x,y in p],L); c.line([(0,-.6),(0,.6)],.03,D); c.line([(-.42,-.2),(.42,-.2)],.03,D)
    if v==1: c.dot(0,0,.85); c.dot(0,0,.68,v=D+25); c.dot(0,0,.58,v=128); c.dot(0,0,.22,v=H); [c.dot(*P(.42,i*pi/4),.06,v=L) for i in range(8)]
    if v==2: p=[P(.92,i*pi/3) for i in range(6)]; c.poly(p); [c.poly([(0,0),p[i],p[(i+1)%6]],(L,128,D+25,100,150,H-20)[i]) for i in range(6)]
def crown(c,v):
    if v==0: c.poly([(-.75,.5),(-.85,-.35),(-.4,.02),(0,-.7),(.4,.02),(.85,-.35),(.75,.5)]); [c.dot(x,y,.1) for x,y in((-.85,-.38),(0,-.74),(.85,-.38))]; c.line([(-.68,.36),(.68,.36)],.05,D); [c.dot(x,.12,.08,v=H) for x in(-.4,0,.4)]
    if v==1: [c.line([P(.6,a),P(.62,a),P(.98 if i%2 else .82,a)],[.1,.08,.005]) for i in range(12) for a in[i*pi/6]]; c.dot(0,0,.66); c.dot(0,0,.48,v='cut')
    if v==2: 
        for s in(-1,1):
            c.line([(0,.8),(s*.6,.5),(s*.75,-.1),(s*.45,-.75)],[.03,.04,.02])
            for i in range(6): a=(.2+i*.32); x,y=s*.74*math.sin(a+.35),.72*math.cos(a+.35); c.shape([(x,y),(x+s*.2,y-.1),(x+s*.12,y-.32),(x-s*.03,y-.14)])
BODY=dict(blade=(blade,['sword','saber','saw-blade']),spike=(spike,['spike','spike-cluster','thorn-branch']),orb=(orb,['orb','atom','cratered-orb']),ring=(ring,['ring','spiked-ring','broken-ring']),crescent=(crescent,['crescent','double-crescent','toothed-crescent']),star=(star,['star','cross-star','sun-star']),shard=(shard,['shard','crystal-cluster','splinters']),chain=(chain,['chain','barbed-chain','chain-loop']),claw=(claw,['claw-marks','paw-claw','talon']),eye=(eye,['eye','slit-eye','lashed-eye']),wing=(wing,['feather-wing','bat-wing','thin-wing']),skull=(skull,['skull','horned-skull','beast-skull']),hand=(hand,['open-hand','fist','bone-hand']),flower=(flower,['blossom','lotus','petal-flower']),feather=(feather,['feather','peacock-feather','split-feather']),rune=(rune,['rune-r','rune-star','rune-x']),spiral=(spiral,['coil','three-arm-spiral','two-arm-spiral']),serpent=(serpent,['snake','coiled-snake','rearing-snake']),shield=(shield,['kite-shield','round-shield','hex-shield']),crown=(crown,['crown','thorn-crown','laurel']))
# ------------------------------------------------------------------ weapons, lying to the right
def w_sword(c): c.poly([(-.45,-.1),(.8,-.1),(.97,0),(.8,.1),(-.45,.1)]); c.line([(-.4,0),(.75,0)],.02,D); c.line([(-.48,-.32),(-.48,.32)],.06); c.line([(-.85,0),(-.5,0)],.05); c.dot(-.9,0,.09)
def w_great(c): c.poly([(-.35,-.17),(.7,-.22),(.97,0),(.7,.22),(-.35,.17)]); c.line([(-.3,0),(.6,0)],.05,D); c.shape([(-.42,-.42),(-.3,-.1),(-.3,.1),(-.42,.42),(-.5,0)]); c.line([(-.92,0),(-.45,0)],.055); c.dot(-.93,0,.08)
def w_axe(c): c.line([(-.95,0),(.8,0)],.055); c.shape([(.3,-.06),(.18,-.62),(.55,-.78),(.88,-.6),(.72,-.06)]); c.line([(.25,-.62),(.55,-.71),(.82,-.57)],.03,H); c.poly([(.35,.06),(.5,.34),(.66,.06)])
def w_hammer(c): c.line([(-.95,0),(.5,0)],.06); c.poly([(.32,-.55),(.86,-.55),(.86,.55),(.32,.55)]); c.line([(.36,-.4),(.82,-.4)],.03,D); c.line([(.36,.4),(.82,.4)],.03,D); c.dot(.59,0,.13,v=H)
def w_spear(c): c.line([(-.98,0),(.5,0)],.04); c.shape([(.38,0),(.52,-.17),(.98,0),(.52,.17)]); c.line([(.5,0),(.88,0)],.015,D); c.line([(.36,-.12),(.36,.12)],.045); c.line([(.33,.1),(.15,.32)],[.04,.01])
def w_dagger(c): c.shape([(-.2,-.15),(.35,-.19),(.95,.05),(.3,.15),(-.2,.13)],None); c.line([(-.25,-.3),(-.2,.3)],.06); c.line([(-.72,0),(-.25,0)],.07); c.dot(-.76,0,.1); c.line([(-.1,-.03),(.7,.02)],.015,H)
def w_bow(c): c.line([(-.25,-.92),(.12,-.62),(.42,-.25),(.36,0),(.42,.25),(.12,.62),(-.25,.92)],[.02,.07,.08,.1,.08,.07,.02]); c.line([(-.25,-.9),(-.25,.9)],.016); c.line([(-.6,0),(.75,0)],.025); c.poly([(.68,-.1),(.96,0),(.68,.1)]); c.poly([(-.75,-.12),(-.5,0),(-.75,.12),(-.62,0)])
def w_cross(c): c.line([(-.9,.0),(.55,0)],[.11,.07]); c.line([(.2,-.85),(.5,-.45),(.6,0),(.5,.45),(.2,.85)],[.02,.06,.08,.06,.02]); c.line([(.2,-.83),(-.2,0),(.2,.83)],.016,smooth=False); c.line([(-.2,0),(.85,0)],.025,H); c.poly([(.75,-.09),(.98,0),(.75,.09)]); c.line([(-.4,.05),(-.35,.3)],.05)
def w_gaunt(c): c.poly([(-.95,-.36),(-.35,-.26),(-.35,.26),(-.95,.36)]); [c.line([(x,-.3),(x,.3)],.02,D) for x in(-.8,-.6)]; c.shape([(-.35,-.32),(.2,-.4),(.5,-.3),(.5,.32),(.1,.42),(-.35,.3)]); [(c.poly([(.42,y-.09),(.9,y),(.42,y+.09)]),c.line([(.1,y+.1),(.5,y+.1)],.012,D)) for y in(-.27,-.07,.13,.31)]; c.line([(-.1,.36),(.3,.52)],.1)
def w_scythe(c): c.line([(-.95,.35),(-.2,.12),(.6,.16)],.05); c.line([(.55,.2),(.68,-.3),(.25,-.72),(-.5,-.78)],[.09,.17,.13,.005]); c.line([(.6,-.2),(.25,-.62),(-.35,-.74)],[.02,.03,.01],H); c.line([(-.45,.2),(-.42,.42)],.045)
def w_whip(c): c.line([(-.95,.5),(-.6,.32)],.08); c.line([(-.6,.32),(-.1,-.1),(.35,.3),(.7,.05),(.45,-.45),(-.05,-.6)],[.055,.05,.045,.035,.025,.008]); c.dot(-.6,.32,.1); c.poly([(-.05,-.68),(-.3,-.62),(-.05,-.5)])
def w_staff(c): c.line([(-.98,0),(.45,0)],.045); c.line([(.4,0),(.55,-.36),(.92,-.28)],[.05,.07,.01]); c.line([(.4,0),(.55,.36),(.92,.28)],[.05,.07,.01]); c.dot(.7,0,.17); c.dot(.67,-.03,.07,v=H); [c.line([(x,-.06),(x,.06)],.02,D) for x in(-.4,-.2,.2)]
WEAPON=dict(sword=w_sword,greatsword=w_great,axe=w_axe,warhammer=w_hammer,spear=w_spear,dagger=w_dagger,bow=w_bow,crossbow=w_cross,gauntlet=w_gaunt,scythe=w_scythe,whip=w_whip,staff=w_staff)
# ------------------------------------------------------------------ motifs: what a crest stands for
def m_flame(c): c.shape([(0,-.95),(.2,-.45),(.5,-.2),(.58,.3),(.3,.8),(-.3,.8),(-.58,.3),(-.4,-.1),(-.2,-.05),(-.15,-.5)]); c.shape([(.05,-.1),(.28,.3),(.15,.68),(-.18,.68),(-.25,.35)],H)
def m_drop(c): c.shape([(0,-.95),(.2,-.4),(.55,.2),(.4,.7),(0,.88),(-.4,.7),(-.55,.2),(-.2,-.4)]); c.line([(-.3,.2),(-.28,.45),(-.1,.62)],[.02,.07,.02],H)
def m_bolt(c): c.poly([(.25,-.95),(-.5,.12),(-.05,.12),(-.25,.95),(.5,-.2),(.05,-.2)])
def m_snow(c):
    for i in range(6):
        a=i*pi/3; c.line([(0,0),P(.9,a)],[.07,.04])
        for r in(.45,.68): x,y=P(r,a); [c.line([(x,y),(x+P(.24,a+s*.9)[0],y+P(.24,a+s*.9)[1])],[.045,.02]) for s in(-1,1)]
def m_rock(c): p=[(-.8,.2),(-.5,-.5),(.1,-.75),(.65,-.4),(.85,.25),(.35,.7),(-.4,.68)]; c.poly(p); c.poly([p[1],p[2],(.0,-.1)],L); c.poly([p[2],p[3],p[4],(0,-.1)],140); c.poly([p[4],p[5],p[6],(0,-.1)],D)
def m_paw(c): c.shape([(-.42,.3),(-.2,0),(.2,0),(.42,.3),(.32,.68),(0,.58),(-.32,.68)]); [c.dot(x,y,.17,.23) for x,y in((-.6,-.12),(-.24,-.5),(.24,-.5),(.6,-.12))]
def m_heart(c): c.shape([(0,-.4),(.35,-.75),(.8,-.5),(.75,.05),(.35,.5),(0,.88),(-.35,.5),(-.75,.05),(-.8,-.5),(-.35,-.75)]); c.dot(-.42,-.38,.12,v=H)
def m_bone(c): c.line([(-.55,0),(.55,0)],.13); [c.dot(x,y,.2) for x in(-.68,.68) for y in(-.16,.16)]
def m_glass(c): c.poly([(-.55,-.75),(.55,-.75),(.08,0),(.55,.75),(-.55,.75),(-.08,0)]); [c.line([(-.68,y),(.68,y)],.08) for y in(-.82,.82)]; c.poly([(-.3,-.35),(.3,-.35),(0,0)],H); c.poly([(-.38,.68),(.38,.68),(0,.35)],H)
def m_mask(c): c.shape([(-.75,-.6),(0,-.72),(.75,-.6),(.68,.1),(.3,.72),(0,.88),(-.3,.72),(-.68,.1)]); [c.shape([(s*.14,-.12),(s*.34,-.3),(s*.58,-.18),(s*.36,-.02)],10) for s in(-1,1)]; c.line([(-.34,.32),(0,.5),(.34,.32)],[.02,.07,.02],10); c.line([(0,-.68),(0,.2)],.02,D)
def m_hammer(c): c.line([(0,-.3),(0,.92)],.09); c.poly([(-.7,-.75),(.55,-.75),(.8,-.45),(.55,-.15),(-.7,-.15)]); c.line([(-.6,-.62),(.5,-.62)],.03,L)
def m_spore(c): c.dot(0,0,.45); [(c.line([(0,0),P(.75,i*pi/4)],[.05,.05]),c.dot(*P(.8,i*pi/4),.12)) for i in range(8)]; [c.dot(*P(.22,i*2.1),.09,v=D) for i in range(3)]
def m_leaf(c): c.shape([(-.75,.1),(-.3,-.45),(.4,-.42),(.95,.0),(.4,.36),(-.3,.42)]); c.line([(-.98,.12),(0,.0),(.85,.0)],[.04,.02],D); [c.line([(x,.0),(x+.24,s*.3)],.016,D) for x in(-.45,-.1,.25) for s in(-1,1)]
def m_note(c): c.dot(-.38,.6,.28,.21); c.line([(-.15,.58),(-.15,-.8)],.05); c.line([(-.15,-.8),(.3,-.6),(.42,-.15),(.25,.1)],[.1,.12,.06,.005])
def m_maw(c): c.dot(0,0,.9,.7); c.dot(0,0,.7,.46,v='cut'); [c.poly([(x-.12,s*.5),(x,s*.1),(x+.12,s*.5)]) for x in(-.42,-.14,.14,.42) for s in(-1,1)]
def m_hole(c): c.dot(0,0,.88); c.dot(0,0,.6,v=60); c.dot(0,0,.42,v=5); [c.line([P(.88,a),P(.7,a+.5),P(.45,a+1)],[.01,.05,.02],H) for a in np.arange(6)*pi/3]
def m_compass(c): c.dot(0,0,.9); c.dot(0,0,.75,v='cut'); c.poly([(0,-.85),(.16,0),(0,.85),(-.16,0)]); c.poly([(-.85,0),(0,-.16),(.85,0),(0,.16)]); c.poly([(0,-.85),(.16,0),(-.16,0)],H)
def m_coin(c): c.dot(0,0,.82); c.dot(0,0,.66,v=D+20); c.dot(0,0,.58,v=140); c.poly([P(.4 if i%2==0 else .17,i*pi/4-pi/2) for i in range(8)],H)
def m_scales(c): c.line([(0,-.8),(0,.75)],.06); c.line([(-.75,-.5),(.75,-.5)],.05); c.line([(-.35,.8),(.35,.8)],.08); [(c.line([(s*.72,-.5),(s*.95,.1)],.018),c.line([(s*.72,-.5),(s*.45,.1)],.018),c.shape([(s*.4,.1),(s*1.0,.1),(s*.7,.4)])) for s in(-1,1)]
def m_key(c): c.dot(-.55,0,.36); c.dot(-.55,0,.17,v='cut'); c.line([(-.25,0),(.92,0)],.09); [c.line([(x,0),(x,.32)],.075) for x in(.55,.82)]
def m_door(c): c.poly([(-.6,.92),(-.6,-.3),(-.4,-.72),(0,-.9),(.4,-.72),(.6,-.3),(.6,.92)]); c.poly([(-.4,.92),(-.4,-.2),(-.25,-.52),(0,-.66),(.25,-.52),(.4,-.2),(.4,.92)],20); c.line([(0,-.4),(0,.85)],[.02,.16],H)
def m_die(c): c.poly([(0,-.9),(.8,-.45),(.8,.45),(0,.9),(-.8,.45),(-.8,-.45)]); c.poly([(0,-.9),(.8,-.45),(0,0),(-.8,-.45)],L); c.poly([(0,0),(.8,-.45),(.8,.45),(0,.9)],D+15); [c.dot(x,y,.09,v=10) for x,y in((0,-.45),(-.55,-.1),(-.25,.45),(.4,.2))]
def m_sickle(c): c.line([(-.2,.1),(-.45,-.45),(.1,-.88),(.75,-.55),(.9,-.05)],[.1,.17,.16,.09,.005]); c.line([(-.2,.1),(-.5,.92)],.08)
def m_knot(c): c.line([(-.8,.45),(-.2,.35),(.35,-.35),(0,-.72),(-.35,-.35),(.2,.35),(.8,.45)],.1); c.line([(-.8,.45),(-.2,.35),(.35,-.35)],.03,L)
def m_gear(c): [c.poly([P(.6,a-.2),P(.92,a-.13),P(.92,a+.13),P(.6,a+.2)]) for a in np.arange(8)*pi/4]; c.dot(0,0,.68); c.dot(0,0,.28,v='cut'); c.dot(0,0,.5,v=140)
def m_web(c): [c.line([(0,0),P(.95,i*pi/4)],.025) for i in range(8)]; [c.line([P(r*(1 if i%2==0 else .86),i*pi/8) for i in range(17)],.024,smooth=False) for r in(.3,.58,.86)]
def m_wave(c): c.shape([(-.95,.65),(-.6,.1),(-.1,-.5),(.5,-.6),(.85,-.15),(.6,.12),(.62,-.18),(.3,-.25),(.12,.15),(.4,.55),(.95,.65)]); c.line([(-.7,.45),(-.1,-.25),(.4,-.45)],[.02,.05,.01],H)
def m_peak(c): c.poly([(-.95,.7),(-.3,-.45),(-.05,-.1),(.25,-.85),(.95,.7)]); c.poly([(.25,-.85),(.05,-.38),(.22,-.45),(.33,-.3),(.5,-.32)],H); c.poly([(-.3,-.45),(-.42,-.22),(-.3,-.28),(-.17,-.24)],H)
def m_cloud(c): [c.dot(x,y,r) for x,y,r in((-.5,.15,.35),(-.1,-.2,.45),(.42,.02,.4),(0,.25,.35),(.6,.25,.27),(-.65,.3,.24))]
def m_arrow(c): c.line([(-.7,0),(.6,0)],.05); c.poly([(.4,-.26),(.98,0),(.4,.26),(.55,0)]); [c.poly([(-.95+k,s*.28),(-.7+k,0),(-.5+k,0),(-.75+k,s*.28)]) for s in(-1,1) for k in(0,.2)]
def m_vine(c): c.line([(-.9,.5),(-.4,-.3),(.1,.35),(.55,-.35),(.9,.1)],[.04,.08,.08,.05,.01]); [c.shape([(x,y),(x+.18,y+s*.12),(x+.22,y+s*.38),(x-.02,y+s*.24)]) for x,y,s in((-.55,-.05,-1),(-.15,-.02,1),(.15,.3,1),(.45,-.2,-1))]
def m_candle(c): c.poly([(-.22,-.1),(.22,-.1),(.22,.8),(-.22,.8)]); c.shape([(0,-.95),(.2,-.45),(.1,-.18),(-.1,-.18),(-.2,-.45)]); c.dot(0,-.42,.1,v=H); c.dot(0,.85,.5,.12)
def m_dagger(c): c.poly([(0,-.95),(.15,.15),(-.15,.15)]); c.line([(-.36,.2),(.36,.2)],.07); c.line([(0,.2),(0,.72)],.07); c.dot(0,.8,.11); c.line([(0,-.8),(0,.1)],.015,H)
def m_moon(c): c.dot(0,0,.85); c.dot(.36,-.14,.68,v='cut'); [c.dot(x,y,.07,v=D) for x,y in((-.58,-.1),(-.45,.38),(-.66,.2))]
def m_bell(c): c.shape([(0,-.85),(.32,-.6),(.45,.1),(.72,.5),(-.72,.5),(-.45,.1),(-.32,-.6)]); c.dot(0,.62,.17); c.line([(-.55,.38),(.55,.38)],.03,D)
def m_beak(c): c.shape([(-.75,-.1),(-.5,-.52),(-.05,-.5),(.3,-.2),(.98,.22),(.25,.18),(-.1,.4),(-.55,.35)]); c.dot(-.2,-.18,.11,v=H); c.dot(-.18,-.18,.05,v=10); c.line([(.25,.0),(.85,.18)],.015,D)
def m_banner(c): c.line([(-.6,-.92),(-.6,.92)],.06); c.poly([(-.55,-.75),(.85,-.62),(.55,-.2),(.85,.22),(-.55,.15)]); c.poly([P(.24 if i%2==0 else .1,i*pi/5-pi/2) for i in range(10)],H) if 0 else c.dot(0,-.28,.17,v=H)
def m_step(c): [ (c.dot(x,y,.17,.3),c.dot(x,y+.45,.14,.13)) for x,y in((-.35,.2),(.35,-.6))]
MOTIF=dict(flame=m_flame,drop=m_drop,bolt=m_bolt,snowflake=m_snow,rock=m_rock,paw=m_paw,heart=m_heart,bone=m_bone,hourglass=m_glass,mask=m_mask,hammer=m_hammer,spore=m_spore,leaf=m_leaf,note=m_note,maw=m_maw,black_hole=m_hole,compass=m_compass,coin=m_coin,scales=m_scales,key=m_key,door=m_door,die=m_die,sickle=m_sickle,knot=m_knot,gear=m_gear,web=m_web,wave=m_wave,peak=m_peak,cloud=m_cloud,arrow=m_arrow,vine=m_vine,candle=m_candle,dagger=m_dagger,moon=m_moon,bell=m_bell,beak=m_beak,banner=m_banner,footsteps=m_step)
# ------------------------------------------------------------------ bits: small loose pieces
BIT=dict(spark=lambda c:c.poly([P(.95 if j%2==0 else .2,j*pi/4) for j in range(8)]),ember=lambda c:c.shape([(-.5,0),(0,-.5),(.6,0),(0,.5)]),bubble=lambda c:(c.dot(0,0,.8),c.dot(0,0,.5,v='cut'),c.dot(-.3,-.35,.22)),droplet=lambda c:c.shape([(-.9,0),(.1,-.45),(.7,0),(.1,.45)]),chip=lambda c:c.poly([(-.7,-.2),(.1,-.7),(.8,.1),(-.1,.6)]),petal=lambda c:c.shape([(-.8,0),(0,-.4),(.8,-.1),(0,.35)]),streak=lambda c:c.line([(-.95,0),(.95,0)],[.02,.2,.05]),needle=lambda c:c.poly([(-.9,-.12),(.95,0),(-.9,.12)]),puff=lambda c:[c.dot(x,y,r) for x,y,r in((0,0,.5),(-.4,.2,.35),(.4,.15,.38),(.1,-.35,.35))],mote=lambda c:c.dot(0,0,.55),glyph=lambda c:(c.line([(-.4,-.8),(-.4,.8)],.16),c.line([(-.4,-.6),(.5,0),(-.4,.4)],.16,smooth=False)),tooth=lambda c:c.shape([(-.6,-.5),(.0,-.4),(.8,.5),(-.2,.3)]),plume=lambda c:(c.shape([(-.9,0),(0,-.35),(.9,0),(0,.35)]),c.line([(-.9,0),(.8,0)],.07,D)),link=lambda c:(c.dot(0,0,.85,.5),c.dot(0,0,.5,.2,'cut')))
# ------------------------------------------------------------------ surfaces: seamless 64x64
N=64; yy,xx=np.mgrid[0:N,0:N]/N; R=np.random.default_rng(7)
def noise(f,ax=1,ay=1):
    k=np.fft.fftfreq(N)*N; K=np.hypot(k[None,:]*ax,k[:,None]*ay); g=np.fft.ifft2(np.fft.fft2(R.normal(size=(N,N)))*np.exp(-((K-f)/(f*.5+.5))**2)).real; return g/abs(g).max()
def cells(n):
    p=R.random((n,2)); d=np.stack([np.hypot((xx-a+.5)%1-.5,(yy-b+.5)%1-.5) for a,b in p]); o=np.sort(d,0); return o[0],o[1],d.argmin(0)
def even(g): r=np.argsort(np.argsort((g+R.random(g.shape)*1e-6).ravel())).reshape(g.shape); return r/(N*N-1)
c1=cells(14); c2=cells(26); c3=cells(18); sc=lambda n:np.minimum(np.hypot((xx*n)%1-.5,(yy*n)%1-.5),np.hypot((xx*n+.5)%1-.5,(yy*n+.5)%1-.5))+.12*noise(3)
SURF=dict(flames=noise(3,1.25,.8)+.3*noise(6),smoke=noise(2)+.35*noise(5),cracks=c1[1]-c1[0],facets=c1[2]*1.0+.8*c1[0],scales=1-sc(5),ripples=np.sin(2*pi*(yy*3+.6*noise(2))),veins=-abs(noise(3)),bubbles=-c2[0],grain=np.sin(2*pi*((xx+yy)*3+.7*noise(1.5)))+.5*noise(5),stars=-np.minimum(c3[0],.09)*4+.05*noise(6),static=noise(10)+.6*noise(4),weave=np.sin(2*pi*xx*8)*np.sin(2*pi*yy*8)+.6*np.sign(np.sin(2*pi*(xx+yy)*4)),fur=noise(6,.6,1.5)+.3*noise(3),swirl=np.sin(2*pi*(xx*3+.6*noise(2)))+np.sin(2*pi*(yy*3+.6*noise(2))),bark=-abs(noise(4,2.4,.5))+.2*noise(12),mosaic=(np.floor(xx*8)*37%11+np.floor(yy*8)*53%7)%5+np.minimum((xx*8)%1,(yy*8)%1)*2)
if __name__=='__main__':
    for fn,ns in BODY.values():
        for v,n in enumerate(ns): c=C(); fn(c,v); c.save('bodies/'+n)
    for n,f in MOTIF.items(): c=C(); f(c); c.save('motifs/'+n.replace('_','-'))
    for n,f in WEAPON.items(): c=C(); f(c); c.save('weapons/'+n)
    for n,f in BIT.items(): c=C(); f(c); c.save('bits/'+n,32)
    for n,g in SURF.items(): put(Image.fromarray(np.uint8(even(g)*255)).convert('RGBA'),'surfaces/'+n)
    json.dump(sorted(mine),open(MADE,'w'))
    if len(sys.argv)>1: # a picture of everything
        W=[(k,sorted(f for f in mine if f.startswith(k))) for k in('weapons','bodies','motifs','bits','surfaces')]; l=[f for _,x in W for f in x]; q=Image.new('RGB',(16*100,(len(l)+15)//16*100),(30,26,42))
        for i,f in enumerate(l): m=Image.open(os.path.join(HERE,f+'.png')).resize((92,92),Image.NEAREST); q.paste(m,(i%16*100+4,i//16*100+4),m)
        q.save(sys.argv[1])
