"""Blender --background --factory-startup --python build.py -- block|form|final [12 ...]
All profiles are authored in x, height, depth toward camera using art.gd units.
"""
import bpy,bmesh,math,sys,json
from math import sin,cos,pi,tau,sqrt
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:]
stage=args[0]
details=stage!='block'
K='131D3A';W='FFF9EF';G='FFCB3C';P='FFD8B6'
palette={12:('244883','4DD9FC','244668'),13:('FF729C','FF58DB','FFBCD8'),14:('8174E1','8BE9FF','F1EDFF'),15:('7794DC','C8BDF9','B2BEF1'),16:('263C52','7BF1C2','506785')}
def mix(c,k=K,t=.35):
    return ''.join('%02x'%round(int(c[i:i+2],16)*(1-t)+int(k[i:i+2],16)*t) for i in (0,2,4))
def rgb(c):
    return tuple(((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1.,)
def group(n):
    global part,g
    part=n
    if n not in groups:groups[n]=[[],[],[],[]]
    g=groups[n]
def geom(color,v,f,smooth=True,bevel=0,curve=None):
    p=[(x,-d,z) for x,z,d in v]
    if bevel or curve:
        bm=bmesh.new()
        vs=[bm.verts.new(q) for q in p]
        for face in f:bm.faces.new([vs[i] for i in face])
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bmesh.ops.bevel(bm,geom=list(bm.edges)+list(bm.verts),offset=bevel,segments=2,affect='EDGES',clamp_overlap=True)
        if curve:
            for axis in (0,2):
                span=[p[axis] for p in p]
                for k in range(int(min(span))+3,int(max(span)),4):
                    norm=Vector((1,0,0)) if axis==0 else Vector((0,0,1))
                    bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),plane_co=norm*k,plane_no=norm,dist=.0001)
            for q in bm.verts:q.co.y-=curve(q.co.x,q.co.z)
        bm.verts.index_update()
        p=[tuple(q.co) for q in bm.verts]
        f=[[q.index for q in face.verts] for face in bm.faces]
        bm.free()
    b=len(g[0])
    g[0].extend(p)
    g[1].extend([[i+b for i in q] for q in f])
    g[2].extend([rgb(color)]*len(p))
    g[3].extend([smooth]*len(f))
def rings(c,rs,smooth=True):
    n=len(rs[0]); end=(len(rs)-1)*n
    f=[list(reversed(range(n))),list(range(end,end+n))]
    for j in range(len(rs)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            f.append((a,b,b+n,a+n))
    geom(c,[p for r in rs for p in r],f,smooth)
def unit(v,e):
    return math.copysign(abs(v)**e,v)
def interp(rows):
    # Local Catmull-Rom subdivision of profile rails.
    r=[rows[0]]+rows+[rows[-1]]
    a=[]
    for i in range(1,len(r)-2):
        a.extend([r[i],tuple((-x+9*y+9*z-w)/16 for x,y,z,w in zip(*r[i-1:i+3]))])
    return a+[r[-2]]
def loft(c,rows,n=16,e=.87,sub=False,smooth=True):
    # height, half-width, half-depth, x centre, depth centre
    rows=[tuple(r)+(0,)*(5-len(r)) for r in rows]
    if sub:rows=interp(rows)
    rings(c,[[(x+w*unit(cos(a*tau/n),e),z,d+r*unit(sin(a*tau/n),e)) for a in range(n)] for z,w,r,x,d in rows],smooth)
def o(c,x,z,d,w,h,r,n=12,e=1):
    loft(c,[(z+h*unit(sin(t),e),w*cos(t)**e,r*cos(t)**e,x,d) for t in (-1.51,-1.13,-.62,0,.62,1.13,1.51)],n,e)
def panel(c,path,d,t,b=.4,bend=0):
    # Closed curved relief with bevelled edge.
    n=len(path)
    curved=callable(d) or bend!=0
    if not callable(d):
        center=d
        d=lambda x,z:center-bend*x*x
    v=[(x,z,(0 if curved else d(x,z))+k*t/2) for k in [-1,1] for x,z in path]
    f=[list(reversed(range(n))),list(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    geom(c,v,f,False,b,d if curved else None)
def tube(c,ps,r,n=8,sub=False):
    if sub:ps=interp(ps)
    rs=[]; last=None
    for j,p in enumerate(ps):
        t=(Vector(ps[min(j+1,len(ps)-1)])-Vector(ps[max(0,j-1)])).normalized()
        if last is None:last=Vector((0,0,1)) if abs(t.z)<.94 else Vector((1,0,0))
        u=t.cross(last).normalized(); last=u.cross(t).normalized()
        rs.append([tuple(Vector(p)+r*(u*cos(a*tau/n)+last*sin(a*tau/n))) for a in range(n)])
    rings(c,rs)
def star(c,x,z,d,r,f=.45,n=5,b=.2):
    panel(c,[(x+sin(i*pi/n)*r*(f if i%2 else 1),z+cos(i*pi/n)*r*(f if i%2 else 1)) for i in range(2*n)],d,1.5,b)
def wedge(c,side,coords,d,t,b=.5):panel(c,[(x*side,z) for x,z in coords],d,t,b)
def rotate_local(fn,x,z,d,a):
    start=len(g[0]); fn()
    for i in range(start,len(g[0])):
        xx,yy,zz=g[0][i]
        g[0][i]=(x+xx*cos(a)+zz*sin(a),yy-d,z+zz*cos(a)-xx*sin(a))
def limbs():
    for s in (-1,1):
        group('Leg'+('L' if s<0 else 'R'))
        x=s*9
        loft(mix(C,K,.64),[(4,5,6,x),(9,5.8,5.8,x),(14,5.2,5.4,x*.84),(17,4.8,5,x*.79)],12)
        loft(mix(C),[(0,6.3,8,x,2),(.55,7.4,9.7,x,2.7),(2,8,10.3,x,3.4),(5,7.9,10.3,x,3.6),(7,7.5,9,x,3),(9,6.5,7.4,x,1.2),(11,5.9,6,x,.5)],16,.73)
        if details:
            loft(K,[(0,6.9,9.4,x,3.1),(.6,7.8,10.3,x,3.1),(1.8,8.1,10.6,x,3.1),(2.2,8,10.45,x,3.1)],16,.73)
            loft(mix(C,W,.36),[(4.4,7.83,10.3,x,3.65),(5,8,10.55,x,3.6),(6.4,7.9,10.1,x,3.35),(7.2,7.5,9.2,x,3)],16,.73)
        group('Arm'+('L' if s<0 else 'R'))
        z=(18 if s>0 else 20)+bob
        x=21 if s>0 else -17
        d=8 if s>0 else 3
        sleeve=mix(C) if h==12 else C
        loft(sleeve,[(z-4,5,5,x+s,d+3),(z,7.65,7.23,x+s,d+2),(z+6,8.2,8.2,x-s*1,d),(z+10,6.4,6.6,x-3*s,d-3),(z+12,3.5,4,x-5*s,d-4)],14,.85,True)
        loft(K,[(z-6,7,7,x+s,d+4),(z-4,8.7,8,x+s,d+3),(z-1,8.6,8,x+s,d+2),(z,7.6,7.7,x+s,d+2)],14)
        loft(A,[(z-5.8,7.9,7.6,x+s,d+4),(z-4,8.5,8.6,x+s,d+3.6),(z-1.2,8.6,8.4,x+s,d+2.4)],14)
        hand=P if h==14 else mix(sleeve,K,.43)
        o(hand,x+s*2,z-7,d+6,6.7,5.2,6.4,14,.72)
        if details:
            o(hand,x-s*2,z-6,d+10,3,3.8,3.1)
            for j in (0,1,2):o(hand,x+s*(1+2.5*j),z-7,d+11.4,1.8,2.45,1.72,8)
def coat():
    group('Body')
    if h==15:
        loft('B6C4EF',[(12,15,9),(13,18,11),(18,19.4,13),(29,19,13),(34,17.6,12),(36,14,10)],20,.62,True)
        if details:
            for k in [-2,-1,0,1,2]:
                x=k*6.4
                for s in [-1,1]:tube(C,[(x+1,14,s*11),(x,20,s*(13.25-abs(k)*.32)),(x-2,31,s*(13-abs(k)*.32))],.64)
        return
    if h!=13:
        loft(mix(C,K,.38),[(6,20.5,11,0,-2),(7,21,11.9,0,-2),(12,19,11.8,0,-2),(24,15,10.5,0,-2),(33,11,9,0,-2)],20,.83)
    loft(C,[(7,10,9),(8,13,10.7),(12,15,12),(19,15.8,12.8),(28,15,13),(34,11,10),(37,8,7)],20,.81,True)
    if not details:return
    loft(mix(C),[(10,14,11.3),(12,15.1,12.4),(18,15.9,13.1),(20,15,12.75)],16,.77)
    if h in [12,16]:
        pts=[(-13,29,9.3),(-8,24,12.3),(0,17,14),(8,24,12.3),(13,29,9.3)]
        tube(K,pts,2.4)
        tube(A,[(x,z,d+1.8) for x,z,d in pts],1.08)
    if h==13:
        star(K,0,18,13.66,5)
        for s in [-1,1]:tube(W,[(s*10,30,10),(s*8,23,12.6),(s*5,16,13.1)],1.1)
    else:
        loft(K,[(10,14.9,12),(11,15.7,12.7),(14,16.2,13.3),(15,16,13.2)],18,.72)
        o(G,0,12.5,13.5,4,2.35,1.45,12,.65)
    if h==14:
        panel(W,[(-15,31),(0,19),(15,31)],13.1,1.7,.55,.026)
        o(K,1,22,14.2,3.7,3.8,2)
        o(A,1,22,15.3,2.8,2.9,1.6)
def rear():
    group('Body')
    if h in (12,16):
        for s in [-1,1]:
            path=[(6,16),(14,15),(32,44),(23,20),(28,15),(24,12),(33,6),(16,9),(4,15)]
            wedge(K,s,path,lambda x,z:-9-.37*abs(x),5,.48)
            if details:
                for face in [-1,1]:
                    tube(A,[(x*s,z,-9-.37*x+face*2.65) for x,z in [(11,16),(23,21),(18,15),(27,11)]],.9)
                wedge(mix(C),s,[(15,16),(29,38),(22,22)],-15.5,3,.27)
    if h==13:
        # Housing and both rear-facing drivers sit on the spine.
        loft(K,[(7,14,5,0,-20),(10,18,8,0,-21),(44,18,8,0,-21),
            (48,15,6,0,-20),(50,11,4,0,-19)],16,.44)
        if details:
            for z in (19,36):
                for d0,d1,r,c in [(-28,-31,8.2,C),(-31,-32,6.7,'592F78'),
                                  (-32,-33,5,K),(-33,-34,3.1,A)]:
                    tube(c,[(0,z,d0),(0,z,d1)],r,16)
            for side in [-1,1]:
                tube('71387A',[(side*11,42,-19),(side*13,41,1),
                    (side*13,34,13),(side*12,24,13)],1.9,10,True)
            for i in range(4):
                tube(A,[(-6+4*i,11,-29),(-6+4*i,13,-29)],.7)
    if h==14:
        group('Head')
        for s in [-1,1]:
            loft(F,[(9,1,1,32*s,-12),(11,6,4,25*s,-13),(16,11,7,17*s,-13),(25,12,8,14*s,-14),(35,12,9,14*s,-14),(48,8,7,12*s,-12),(54,6,4,9*s,-10)],16,.94,True)
            if details:
                loft('D0CDF6',[(11,.5,.8,26*s,-16),(18,4,3,20*s,-19),(29,5,4,16*s,-20),(42,4,3,14*s,-19)],12,.9,True)
                tube('C1BEEA',[(s*22,40,-8),(s*24,28,-11),(s*23,18,-8),(s*28,13,-10)],.8,8,True)
        loft(F,[(14,6,2,0,-16),(18,17,6,0,-15),(28,20,8,0,-15),(45,18,8,0,-14)],16)

def pillow():
    loft(W,[(29,7,5,0,-4),(30,14,10,0,-4),(33,23,15,0,-4),(38,30,20,0,-4),(44,32.5,22,0,-4),(50,30,20,0,-4),(56,21,15,0,-4),(58,7,5,0,-4)],28,1,True)

    # custom quilt dome, creased between raised panels
    rows=[]
    for j in range(19):
        t=-1.53+3.06*j/18
        row=[]
        for i in range(40):
            a=tau*i/40
            x=29*cos(t)*cos(a);z=52.9+19.45*sin(t)
            q= .28*sin(x*.57)*cos((z-1)*.36)
            row.append((x,z,1+(22.7+q)*sin(a)*cos(t)))
        rows.append(row)
    rings(C,rows)
    if details:
        for s in [-1,1]:
            def dome(x,z):return (x,z,1+s*(1.02+22.25*sqrt(max(.01,1-(x/29.4)**2-((z-53)/19.8)**2))))
            for x in [-16,-5,6,17]:
                tube('445D9B',[dome(x+(j/7-.68)*5,40+j*3) for j in range(9)],.56,7)
            for z in [45,54,62]:
                tube('445D9B',[dome(j*4,z-abs(j)*.43) for j in range(-5,6)],.58,7)
        for x in [-7,11]:
            q=[(x-4,48,dome(x-4,48)[2]+.9),(x,46,dome(x,46)[2]+.8),(x+4,48,dome(x+4,48)[2]+.8)]
            tube(K,q,1.43)
            for xx,zz,dd in q:o(K,xx,zz,dd,1.43,1.43,1.43,8)
    group("Sleep")
    for x,z,s in [(21,71,1),(30,77,.64)]:
        coords=[(-4,5),(4,5),(4,3),(-1,-2.7),(4,-2.7),(4,-5),(-4,-5),(-4,-3),(1,2.7),(-4,2.7)]
        for scale,d,c in [(1.25,13,K),(1,14,W)]:
            panel(c,[(x+i*s*scale,z+j*s*scale) for i,j in coords],d,1.6,.16)
def head():
    group('Head')
    if h==15:return pillow()
    # Individual jaw, cheek, cranium and cranial depth curves.
    jaw,cheek,crown,dpth={12:(12,22.3,22,17.6),13:(14,22.8,20.3,18.7),14:(10,22,21.7,18.1),16:(13,22.2,19.8,17.5)}[h]
    loft(P,[(31.2,jaw*.57,8,1,1),(32.4,jaw,12,1,1.4),(36,19,15,1,1.8),(43,cheek,dpth,1,1),(51,22,dpth,1,1),(58,crown,15,0,.5),(64,15,12),(67,7,5)],28,.76,True)
    loft(F,[(34,12,6,0,-9),(36,19,10,0,-8),(41,23,13,0,-6),(49,26.2,16.5,0,-4),(58,25,18,0,-2),(64,21,16,0,-1),(68,14,11),(70,5,4)],24,.84,True)
    # Side and back locks with curved taper.
    for s in [-1,1]:
        loft(F,[(35,1,1,22*s,6),(38,2.9,4,22*s,6),(46,4.6,8,22.4*s,6),(53,5.7,9,21*s,6),(61,5,7,18*s,7),(66,3,4,14*s,5)],14,.84,True)
        if details:
            for j in [0,1,2]:
                x=(5+j*7)*s
                z={12:30+j*3.1,13:32+j*1.6,14:32+j*1.6,16:34+j*.75}[h]
                d=-15+j*1.9
                offset={12:4*s,13:s,14:s,16:-3}[h]
                loft(mix(F,K,.04*j),[(z,.7,.65,x+offset,d),(40,5,5,x,d),(51,7,7,x,d),(63-j,5,5,x*.75,d*.82),(68-j,1,1,x*.5,d*.5)],12,.85,True)
    # Curved polygonal fringe embedded in crown. Rounded bevel and swept tips.
    paths={12:[(-26,50),(-23,61),(-16,67),(-6,70),(6,69),(17,67),(24,60),(26,48),(20,48),(13,55),(4,48),(6,55),(-6,49),(-18,46),(-13,53),(-22,48)],
           13:[(-26,50),(-23,61),(-16,67),(0,70),(16,67),(23,60),(25,48),(18,50),(14,54),(3,48),(4,54),(-9,47),(-15,52),(-21,46)],
           14:[(-26,49),(-22,62),(-16,67),(-5,70),(6,69),(19,66),(24,60),(26,47),(20,48),(14,54),(2,48),(4,54),(-4,49),(-16,46),(-12,51),(-21,46)],
           16:[(-26,50),(-23,61),(-16,67),(-6,69),(6,69),(17,67),(24,60),(26,48),(21,46),(15,53),(6,49),(9,54),(-4,50),(-18,47),(-13,51),(-22,46)]}
    path=paths[h]
    fringe=lambda x,z:22.4-.017*x*x-.036*(z-53)**2
    panel(F,path,lambda x,z:fringe(x,z)-3.6,7.2,.49)
    if details:
        if h in (14,12):tube(mix(F,W,.45),[(x,z,fringe(x,z)+.5) for x,z in [(-16,59),(-11,62),(-5,63)]],.93,8,True)
        for x,z in {12:[(-6.8,45.6),(11.6,45.6)],13:[],14:[(-6.0,45),(12,45)],16:[(-7.8,44.8),(11,46)]}[h]:
            d=dpth+(.47 if x<0 else -.18)
            w0={12:3.57,14:3.66,16:3.19}[h]
            o(K,x,z,d,w0,{12:5.4,14:6.2,16:5.7}[h],2.45,14)
            if h==12:
                slope=-1 if x<0 else 1
                tube(K,[(x-2.75,49-1.25*slope,d+1.1),(x+2.75,49+1.25*slope,d+1)],.92)
            o(A,x+.25,z-1.1,d+1.55,2.12 if h!=16 else 1.76,3.3 if h==14 else 2.88,1.24)
            o(W,x-.88,z+1.46,d+2.39,1.14,1.1,.56,10)
            if h==14:o('FD8D89',x+(-6 if x<0 else 6),40,d-1.88,3.28,1.52,1.65)
    if h==14:
        o('FF7965',3,37,16.7,3,3,1.44)
        panel(C,[(-19,58),(-30.5,71),(-28,59),(-23,55),(-30.6,46.5),(-19,50),(-16,55)],17,6,.6)
        o(K,-20,56,19.7,4.3,4.3,2.3)
        o(W,-20,56,21,2.72,2.72,1.8)
        star(G,23,63,15,5.43,.41,4)
    if h==12:
        for s in [-1,1]:
            path=[(10,60),(24,79),(22,64),(30,67),(16,56)]
            wedge(A,s,path,17.2,6,.43)
            if details:wedge('C5FFFF',s,[(14,62),(22.5,75),(19,63),(17,60)],20.22,.72,.18)
    if h in (12,16):
        mask=[(-22,47),(-11,42),(2,39),(15,42),(23,47),(20,35),(5,28 if h==12 else 29),(-15,34)]
        panel(C,mask,17.4,10,.82,.020)
        if details:
            tube(K,[(x,z,22.42-.020*x*x) for x,z in mask[:5]],1.05)
            if h==12:tube(A,[(x,z,22.83-.020*x*x) for x,z in [(-11,39),(0,34),(11,37)]],.83)
    if h==16:
        loft(C,[(60,19,19),(64,17,17),(68,15.5,15.5),(77,15,14.7),(80,13.8,13.5),(81,10,10)],24)
        loft(K,[(61,21,19),(62,25.6,23.5),(64.6,25.6,23.5),(65.6,21,20)],28)
        loft(A,[(66,16.8,16.6),(67,17,16.9),(70,16.7,16.6),(71,15.7,15.7)],24)
        if details:
            tube(G,[(11+7.7*cos(i*tau/28),46+7.7*sin(i*tau/28),23.1-2*cos(i*tau/28)) for i in range(29)],.95)
            tube(G,[(18.7,46,21.1),(23,43,15),(22,36,14),(20,34,12)],.57,8,True)
    if h==13:
        o(K,0,65,7,23,8,16,28,.80)
        o(C,7,60,20,19.7,2.4,5,18,.66)
        star(W,1,65,23.5,4.97)
        tube(K,[(-1,68,12),(-5,76,10),(0,79,8),(8,78,7),(16,72,6)],2.55,10)
        tube(C,[(-1,68,13),(-5,76,11),(0,79,9),(8,78,8),(16,72,7)],1.96,10)
        panel(K,[(-21,50),(-19,52),(23,52),(25,50),(25,42),(23,39),(-19,39),(-21,42)],21.79,6,1.38,.014)
        if details:
            for x in [-13,-7,-1,8,14]:tube(A,[(xx,z,25.32-.014*xx*xx) for xx,z in [(x,49),(x+3,46),(x,43)]],1.09)
            o(K,6,36.35,17.31,3.7,1.54,1.26,12,.69)

def prop():
    group('Weapon')
    def sword():
        loft(A,[(1,5,1.6),(4,5,2),(28,4.1,1.7),(30,3.7,1.5,.5),(38,.2,.18,4)],4)
        if details: panel(W,[(-2,3),(-2,28),(2,33)],1.38,.64,.09)
        loft(K,[(-9,1.7,2),(-1,2.3,2.4),(1,1.5,1.8)],10)
        o(K,0,0,0,8.7,3,3.1,14,.54)
        o(G,0,0,0,7.6,2.08,3.42,14,.52)
        o(G,0,-8,0,3.3,3.4,3.3)
    def ice():
        loft(A,[(-12,5,5),(-10,8.4,7.9),(-6,9.7,8.6),(6,9.7,8.6),(10,8.4,7.9),(12,5,5)],16,.81,True)
        for s in (-1,1):
            loft(C,[(s*9.8,7,7),(s*10.7,9.2,9.2),(s*13,9.1,9.1),(s*14.2,7,7)],16)
            if details:
                o(W,0,0,s*8,4.6,9.63,1.63,14,.57)
                star(C,0,0,s*10,7,.44,6)
        tube(K,[(0,13,0),(0,17.2,0)],1.63)
        tube(G,[(0,-14,0),(0,-17.65,0)],1.55)
    def gun():
        o(K,7,0,0,15.1,7.1,5.4,16,.45)
        o(C,9,0,0,15,3.55,6,14,.53)
        o(K,8,-8,0,3,5.6,3.5,12,.52)
        o(K,19,1,0,10.1,10,6.6,20,.81)
        o(C,19,1,0,9,9,7,20,.81)
        if details:
            for s in (-1,1):
                o(W,19,1,6.71*s,6.75,6.75,1.15,18)
                panel('FF4762',[(19,-4),(14,1),(14,3),(15,4.5),(17,5),(19,3.7),(21,5),(23,4.5),(24,3),(24,1)],8*s,1.45,.37)
            tube(K,[(28,1,0),(29.6,1,0)],3,14)
            tube(A,[(29.5,1,0),(29.9,1,0)],1.68,14)
    if h in [12,16]:rotate_local(sword,28,14,20,.32)
    elif h==13:rotate_local(gun,29,14,16,0)
    elif h==14:rotate_local(ice,29,17.6,21,.32)
    else:
        path=[(29+11*sin(i*pi/5+.1)*(.57 if i%2 else 1),18+11*cos(i*pi/5+.1)*(.57 if i%2 else 1)) for i in range(10)]
        panel(G,path,20,6,.88)
        if details:star('FFE883',29,18,23.1,6,.55,5)
def make():
    global groups
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='CH_'+str(h)
    scene['authoring_up']='Z';scene['authoring_forward']='-Y'
    low=bpy.data.collections.new('LOW')
    scene.collection.children.link(low)
    groups={}
    limbs(); coat(); rear(); head(); prop()
    mat=bpy.data.materials.new('Candy')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    bsdf=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value=(1,1,1,1)
    bsdf.inputs['Roughness'].default_value=.79
    vtx=nodes.new('ShaderNodeVertexColor');vtx.layer_name='Tint'
    mat.node_tree.links.new(vtx.outputs['Color'],bsdf.inputs['Base Color'])
    counts={}
    for name,(v,f,cs,smooth) in groups.items():
        me=bpy.data.meshes.new(name)
        me.from_pydata(v,[],f)
        for p,s in zip(me.polygons,smooth):p.use_smooth=s
        col=me.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
        col.data.foreach_set('color',[a for c in cs for a in c])
        me.color_attributes.active_color=col
        bm=bmesh.new();bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
        bm.to_mesh(me);bm.free();me.update()
        me.materials.append(mat)
        ob=bpy.data.objects.new(name,me);low.objects.link(ob)
        counts[name]=sum(len(p.vertices)-2 for p in me.polygons)
    print('TRIS',h,sum(counts.values()),counts)
    scene.render.engine='BLENDER_WORKBENCH'
    scene.render.film_transparent=True
    scene.render.resolution_x=480;scene.render.resolution_y=330
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='Standard'
    sh=scene.display.shading
    sh.light='STUDIO';sh.color_type='VERTEX'
    sh.show_specular_highlight=False;sh.show_shadows=False
    sh.show_object_outline=True;sh.object_outline_color=(.006,.012,.039)
    if stage=='block':sh.color_type='SINGLE';sh.single_color=(.48,.49,.53)
    cam=bpy.data.objects.new('Review',bpy.data.cameras.new('Review'))
    scene.collection.objects.link(cam);scene.camera=cam
    cam.data.type='ORTHO';cam.data.ortho_scale=160
    views=[('front',0,0),('oblique',45,5)]
    if stage=='final':views.extend([('side',90,0),('back',180,0),('game',0,53.48)])
    for name,az,el in views:
        a,b=math.radians(az),math.radians(el)
        direction=Vector((sin(a)*cos(b),-cos(a)*cos(b),sin(b)))
        cam.location=Vector((0,0,45))+direction*250
        cam.rotation_euler=(-direction).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(folder/f'{stage}_{name}.png')
        bpy.ops.render.render(write_still=True)
        if name=='front':bpy.ops.wm.save_as_mainfile(filepath=str(folder/f'{stage}.blend'))
    if stage=='final':
        bpy.ops.export_scene.gltf(filepath=str(root.parent/'export'/f'{h}.glb'),export_format='GLB',export_cameras=False,export_animations=False,export_vertex_color='ACTIVE',export_materials='EXPORT')
for h in map(int,args[1:] or range(12,17)):
    C,A,F=palette[h]
    bob=3 if h==15 else 0
    folder=root/str(h)
    make()
