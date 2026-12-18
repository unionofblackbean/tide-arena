"""Tide Arena 04-07. Run Blender -b --factory-startup -P build.py -- stage [IDs].
Stage 1 silhouette, 2 sculpted forms and 3 vertex paint. Units match the Godot arena.
Projection coordinates from QA/art_build.py + Characters/ref. All depths and backs inferred.
"""
from pathlib import Path
import bpy,bmesh,sys,json
from math import *
from mathutils import Vector,Matrix
from mathutils.geometry import tessellate_polygon
from functools import lru_cache
ROOT=Path(__file__).resolve().parent
K='131d3a';W='fff9ef';G='ffcb3c';P='ffd8b6'
def mix(a,b=K,t=.4):
    return ''.join('%02x'%round(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t) for i in (0,2,4))
@lru_cache(None)
def rgb(c):
    return tuple(int(c[i:i+2],16)/255 for i in (0,2,4))+(1.,)
def powr(x,n):return copysign(abs(x)**n,x)
def piece(k):
    global group
    group=k
def geometry(v,f,c,smooth=True):
    verts,faces,cols,shading=groups.setdefault(group,([],[],[],[]))
    off=len(verts)
    verts.extend(v)
    faces.extend(tuple(k+off for k in face) for face in f)
    cols.extend([rgb(c)]*len(v))
    shading.extend([smooth]*len(f))
def surface(rows,c,closed=False,smooth=True):
    n=len(rows[0]);N=len(rows)
    f=[]
    for i in range(N if closed else N-1):
        a=i*n;b=(i+1)%N*n
        for j in range(n):
            j1=(j+1)%n
            f.append((a+j,a+j1,b+j1,b+j))
    if not closed:f+=[tuple(reversed(range(n))),tuple(range(n*(N-1),n*N))]
    geometry([v for row in rows for v in row],f,c,smooth)
def loft(c,rings,n=20,e=.82,warp=None,smooth=True):
    # cross-sections: elevation, width radius, depth radius, horizontal offset, sagittal offset
    rows=[]
    for r in rings:
        z,w,d,x,y=(*r,*[0]*(5-len(r)))
        row=[]
        for j in range(n):
            a=tau*j/n
            p=(x+w*powr(sin(a),e),y-d*powr(cos(a),e),z)
            row.append(warp(*p,a) if warp else p)
        rows.append(row)
    surface(rows,c,smooth=smooth)
def cushion(c,x,y,z,w,d,h,n=14,e=1,m=8):
    rs=[]
    for i in range(m+1):
        a=1.50*(2*i/m-1);b=cos(a)**e
        rs.append((z+h*powr(sin(a),e),w*b,d*b,x,y))
    loft(c,rs,n,e)
def tube(c,seq,r,n=8,loop=False):
    pts=[Vector(p) for p in seq]
    rows=[];side=None
    for i,p in enumerate(pts):
        tangent=(pts[(i+1)%len(pts)]-pts[i-1] if loop else pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        if side is None:side=Vector((0,1,0)) if abs(tangent.y)<.92 else Vector((1,0,0))
        side=(side-side.dot(tangent)*tangent).normalized()
        up=tangent.cross(side)
        rad=r[i] if isinstance(r,(list,tuple)) else r
        rows.append([p+rad*(cos(tau*j/n)*side+sin(tau*j/n)*up) for j in range(n)])
    surface(rows,c,loop)
def panel(c,xz,y,d,edge=0):
    # closed relief with optional rolled border
    pts=[Vector((x,0,z)) for x,z in xz];l=len(pts)
    ids=tessellate_polygon([pts]); f=[];v=[]
    if not isinstance(ids[0][0],int):ids=[[pts.index(p) for p in t] for t in ids]
    for s in [-1,1]:
        for x,z in xz:
            v.append((x,(y(x,z) if callable(y) else y)+s*d,z))
        for tri in ids:f.append(tuple(k+(0 if s<0 else l) for k in tri))
    for i in range(l):f.append((i,(i+1)%l,(i+1)%l+l,i+l))
    geometry(v,f,c,False)
    if edge:tube(c,v[:l],edge,7,True)
def star(x,y,z,r,c):
    panel(c,[(x+cos(pi*i/4)*r*(.38 if i%2 else 1),z+sin(pi*i/4)*r*(.38 if i%2 else 1)) for i in range(8)],y,.55,.17)
def belt(c,x,y,z,w,d,h,e=.85):
    loft(c,[(z-h,w*.93,d*.93,x,y),(z-.72*h,w,d,x,y),(z+h*.72,w,d,x,y),(z+h,w*.93,d*.93,x,y)],20,e)
def body():
    piece('Body')
    if hero==4:
        loft('741b40',[(7,8,6),(9,18,13),(11,20,13),(20,13,10),(27,11,9),(31,13,11)],28,.84,lambda x,y,z,a:(x,y,z+2.5*cos(5*a)*max(0,1-(z-9)/10)))
        for s in (-1,1):
            loft('b12b4e',[(8,1.1,2,s*17,5),(9,5,7,s*15,6),(17,5,8,s*13,5),(28,4,6,s*9,4)],12)
        loft(C,[(10,10,8),(14,13,10),(19,11,10),(26,15,12),(31,15,10),(35,8,6)],24)
    elif hero==5:
        loft('123849',[(6,17,12,0,4),(8,21,14,0,4),(15,18,12,0,4),(32,13,10),(35,9,8)],24,.72,lambda x,y,z,a:(x,y,z+max(0,14-z)*.47*(1+cos(a))*.5))
        loft(C,[(7,10,7),(9,14,11),(15,15,12),(22,14,12),(30,16,12),(35,10,8)],24,.65)
        for s in [-1,1]:
            wing=[(0,26),(s*18,38),(s*35.25,33),(s*40.86,10.25),(s*32,14),(s*26,9),(s*18,12),(s*12,5.5)]
            def sweep(x,z):return 12+.27*abs(x)+.015*(z-22)**2
            panel(K,wing,sweep,1.5,.8)
            for k in [-1,1]:
                for rib in [[(11,24),(23,30),(32,18)],[(23,30),(26,11)],[(11,24),(12,8)]]:
                    tube(C,[(s*x,sweep(x,z)+k*1.7,z) for x,z in rib],.86,7)
    else:
        loft(C,[(6,7,6),(8,12,9),(13,15,12),(19,16,13),(27,14,11),(32,12,10),(35,7,7)],24,.85)
        cushion(W,0,-9,18,10,5.5,10,20,.95)
        belt(mix(C),0,0,26,15,13,2.6)
        cushion(K,1,-13,25,5,2.4,5)
        cushion(G,1,-14,25,4.2,2.2,4.2)
        if stage>1:
            cushion(W,0,-16,26.5,1.35,.5,.85,8)
            tube('a9692b',[(1,-16.3,21.8),(1,-16.35,24.1)],.45)
        tail=[(-6,8,15),(-13,12,13),(-21,14,13),(-28,14,16),(-33.6,13,19),(-34,10,24),(-35,7,29),(-35,6,32.5),(-35,6,34.1)]
        if hero==7:tail=[(x+.022*x,y+1,z+.001*x*x-1.4) for x,y,z in tail]
        tube(F,tail,[3,4,4.4,4.4,4.7,4.9,4.4,3,1.2],14)
        for i in (4,):
            p=Vector(tail[i]);t=(Vector(tail[i+1])-Vector(tail[i-1])).normalized()
            tube(mix(F,K,.29),[p-t*1.4,p,p+t*1.4],[4.37,4.8,4.4],14)
    if hero<6:
        belt(K,0,0,14,15.6,12.7,3,.68)
        cushion(G,1,-12.7,14,4.3,1.5,2.7,12,.4,6)
        scarf='ff4762' if hero==4 else W
        panel(scarf,[(-15,31),(-7,30),(0,25),(7,30),(15,31),(0,19)],lambda x,z:-12.8+.015*x*x,1.47,.45)
        belt(scarf,0,0,31,15,13.1,2.9)
        cushion(K,0,-14,23,3.9,1.9,4.1,10)
        cushion(A,0,-15,23,3.1,2,3.35,8,.88,6)
        if stage>1:
            star(.35,-17.1,24,1.58,W)
            for s in [-1,1]:
                tube(G,[(s*7,-12.5,14),(s*10,-11.9,14)],.44)
    for s,side in [(-1,'L'),(1,'R')]:
        piece('Leg'+side)
        x=s*9
        loft(mix(C,K,.6),[(6,5,6,x),(14,5.8,6.1,x),(19,5.5,5.2,x*.85)],14)
        loft(mix(C),[(.9,7.1,8.6,x,-2.5),(2,8.2,10,x,-3),(5,8.3,10.6,x,-3.4),(7,7.7,9,x,-2.8),(9,6,6,x),(11,5.5,6,x)],18,.69)
        belt(K,x,-3,1.35,8.3,10.4,1.35,.64)
        belt(mix(C,W,.32),x,-3.3,5.5,8.45,10.8,1.55,.67)
        piece('Arm'+side)
        x=(21 if hero==7 else 20) if s>0 else -18
        y=-6 if s>0 else -3
        m=F if hero>5 else (mix(C) if hero==4 else C)
        loft(m,[(13,5.9,6,x,y),(17,8.1,8,x,y),(23,8,8,x-s*1,y+2),(27,7.22,6.4,x-s*1.7,y+4),(29.6,4.6,4,x-s*4,y+6)],18)
        if hero==7 and s>0:
            loft(F,[(22,6,6.4,20,-6),(25,7,7.4,20,-4),(30.5,6,6,19,-3),(32.2,4.6,4,20,-2.7),(32.9,2.2,2,20,-2.7)],14)
        belt(A,x,y,16,8.25,8.15,2.9)
        skin=P if hero==4 else mix(m,K,.38)
        cushion(skin,x+s*.7,y-2,11.5,6.7,6.3,5.6,16,.78)
        if stage>1:
            cushion(skin,x-s*3.8,y-6,12.5,2.7,3.1,3.3,10)
            for i in range(3):
                cushion(skin,x+s*(.1+2*i),y-6.2,10.9,1.6,2.3,2.6,8,.9,6)
            belt(mix(A),x,y,14,8.1,8,1)


def human():
    piece('Head')
    red=hero==4
    # Two different jawlines. Buccal pads are wider around the glasses on 05.
    jaw=[(32,9,8),(33,14.5,13),(35,18,16),(39,20.7,17.2),(43,21.7,17.9),(50,22,18),(57,21,17),(64,16,13),(67,9,9)] if red else [(32,12,10),(33,17,13),(36,20.8,16),(41,22.3,18),(49,23,18),(55,22,17.3),(63,17,14),(66,11,11)]
    loft(P,[(z,w,d,.5,-1) for z,w,d in jaw],36,.73 if red else .65)
    # Scalp has a swept hairline and a deep occipital arc.
    def scalp(x,y,z,a):
        return x,y,z+max(0,cos(a))**3*max(0,63-z)*.69
    loft(F,[(34,17,14,0,5),(38,23.3 if not red else 22.2,17.5,0,4),(47,27.45 if not red else 26,20,0,3),(53,26.2,21,0,2),(60,24.6,19.1,0,2),(65,21,16.1,0,2),(68,16,12,0,2),(70,8,8,0,1),(70.6,2,3,0,1)],36,.76,scalp)
    for s in (-1,1):
        loft(F,[(35,1.3,2,s*21.8,-6),(39,3.1,7,s*22.5,-5),(49,5,11,s*22,-4),(55,5.4,11.4,s*21,-5),(61,5.8,9.4,s*18,-6),(66,4,5,s*15,-5)],16,.75)
        if red:
            # Split trailing hair into independently curving locks.
            for i in range(3):
                j=i*7
                loft([F,'ffcbcc','e9aab3'][i],[(9+i*2,1.1,1.6,s*(32-j),9+j*.46),(12+i*2,5.6,4,s*(26-j),10+j*.48),(18+i*2,7.7,6,s*(20-j),11+j*.42),(28+i,9.8,7,s*(17-j*.76),12+j*.47),(39,10,9,s*(14-j*.85),11+j*.5),(51,8.4,8,s*(13-j*.82),10+j*.56),(58,3,3,s*(11-j*.68),10+j*.38)],16)
            loft('6a2344',[(60,5.5,5.3,s*14,-10),(65,5,5,s*14.8,-10),(72,2.4,2.3,s*15,-8),(79,.18,.17,s*15.5,-6.8)],14,.86)
            panel(A,[(s*11,65),(s*15.4,76.8),(s*18.6,63.6)],lambda x,z:-15.25+.51*(z-64),.5,.28)
        else:
            loft(C,[(56,5,5,s*20,-2),(63,5,5,s*20.8,-2),(73,3.4,3.3,s*21.5,-1),(78,1.0,1.4,s*24,-.8)],12,.7)
            cushion('b9b4ac',s*22,-13,56,9.96,7,9.85,18,.86,10)
            tube('564a54',[(s*19,-19,50),(s*16,-19.6,56),(s*21,-19,62),(s*27,-19,58),(s*25,-20,54),(s*22,-20.1,55)],[.58,1.4,1.35,1.32,1.25,.84],9)
            if s<0:
                cushion(K,-22,-14,42,5.2,5,10.7,14,.48)
                cushion(F,-22,-17,42,4.1,3,9.5,14,.48)
    # Swept, layered bangs with tapered sculpted tips and a full crest.
    for i,(x,z,w) in enumerate([(-19,49,6),(-15,47.7,7),(-4,49,9),(2,48.3,7),(13,52,6),(22,43,4)]):
        shift=(6 if i<5 else -4)
        curve=.012*x*x
        y=-19.1+curve
        loft(F,[(z,.4,.65,x,y),(z+2.6,w*.51,2.35,x+shift*.44,y+.5),(z+6.5,w,4,x+shift*.7,y+1),(60,w*1.23,5.3,x+shift*.76,y+3.5),(65,w*1.13,5.5,x*.79+shift*.6,y+8.2),(68,w*.85,3.5,x*.62+shift*.5,y+12)],14,.77)
    if stage==1:return
    tube(mix(F,W,.5),[(-16,-16.5,59),(-11,-19,62),(-5,-18.7,63.4),(-3,-18,63.6)],[.3,.95,.94,.16])
    for s in [-1,1]:
        x=3+9*s
        y=-19.24+.007*x*x
        cushion('ff8f93',s*15+1,-16.5,40,3.46,1.21,1.65,12)
        cushion(K,x,y,45,3.57 if red else 3.38,1.75,5.7 if red else 5.35,16,.9,9)
        cushion(A,x,y-1.48,44,2.13,1.27,2.99,14)
        cushion(W,x-1,y-1.74,47.3,1.18,.59,1.23,10)
        if red:
            tube('8a2440',[(x-3.35*s,-20.1,49.7),(x,-20.8,51),(x+3.7*s,-19.65,52.5)],[.47,.95,.45])
        else:
            tube(K,[(x+7.6*powr(cos(a),.52),-22.35,45+5.8*powr(sin(a),.52)) for a in [tau*j/24 for j in range(24)]],.83,8,True)
            tube('9af7ff',[(x+2,-23,50),(x+5.4,-23,46.2)],[.78,.43])
            tube(K,[(x+s*7.5,-22.35,46),(x+s*10,-19,46),(22*s,-9,46)],.71)
    if red:star(-16,-19.35,57,4.2,G)
    else:tube(K,[(.8,-22.4,46),(5.6,-22.4,46)],.84)

def cat():
    piece('Head')
    orange=hero==6
    jaw=[(31,10,9),(32.3,16,13),(35,20,15.5),(39,23,17.7),(44,24.4,18.7),(50,24.3,18.9),(56,22.5,17),(61,18,15),(64,12,10),(65,4,5)] if orange else [(31.3,10,9),(32.1,14.3,12),(34.3,18.5,15),(39,23.3,18),(43,24.9,18.7),(48,24.6,19),(53,23.9,18.7),(58,22.6,17),(62,18.55,14.4),(64,11,12),(64.8,3,4)]
    loft(F,jaw,36,.77 if orange else .85)
    for s in [-1,1]:
        loft(F,[(49,7,7,16*s),(57,8.1,7.75,15.5*s),(63,6.2,5.3,16*s),(68,2.9,2.5,s*20),(71.3,.44,.57,s*22)],14,.79)
        panel('ff9a9e',[(s*12,58),(s*20,66),(s*20.3,55.7)],lambda x,z:-7.7+.37*(z-57),.45,.26)
        # Paired whisker groups are rooted on the actual cheek curvature.
        for i in [-1,1]:
            tube(K,[(s*17.4,-14,41.9+i),(s*20,-14.3,41.3+i*1.7),(s*24,-13.7,41.45+i*2.4),(s*28,-12.5,41.1+i*3.3)],[.6,.92,.74,.38],8)
    if orange:
        loft(C,[(58,21,17),(62,22,19),(67,18,16),(71,12,11,1),(73.6,3,4,1)],30,.85)
        belt('1155a2',0,0,60,23,19,2.8)
        # wraparound brim
        cushion(C,3.5,-11,61,25.15,14,3.23,28,.55,8)
        panel(A,[(8+cos(pi*i/4)*5.35*(.38 if i%2 else 1),66+sin(pi*i/4)*5.35*(.38 if i%2 else 1)) for i in range(8)],lambda x,z:-17.75+.68*(z-66),1.7,.18)
    else:
        for x in [-6,1,8]:
            panel(mix(F,K,.23),[(x-2,63.3),(x+2,63.3),(x,56.8)],lambda X,z:-18.6+.8*(z-57)+.014*X*X,.55,.25)
        piece('Collar')
        # Elliptical flared collar, fully open and curving around the nape.
        rows=[]
        for outer in [False,True]:
            for t in ([0,.16,.54,.93,1] if outer else [1,.93,.54,.16,0]):
                row=[]
                for j in range(44):
                    a=tau*j/44; w=14+12*t+(1 if outer else -1)
                    row.append((w*sin(a),-.93*w*cos(a),15.65+16*t+6.4*abs(sin(a))+(1-cos(a))*2))
                rows.append(row)
        surface(rows,'a2f1ff',True)
        tube('219ab7',rows[-1],1.18,8,True)
        tube('4088a6',rows[5],.92,8,True)
        tube(W,[(-21,-15.9,33),(-15,-16.4,28),(-12,-16.3,25),(-7,-17.5,23),(0,-18,19)],1.1,8)
    if stage==1:return
    piece('Head')
    dx=2.8 if orange else 2.5
    cushion(W,dx,-16.1,40,11.25,5.9,7.7,22,.91,10)
    for s in (-1,1):
        x=dx+s*(10.45 if orange else 10.9)
        y=-19.15+.012*x*x
        cushion(K,x,y,48,3.12 if orange else 3.24,1.5,4.16 if orange else 4.05,16,.9)
        cushion(W,x+1.07,y-1.46,49.1,.98,.46,.99,10)
        tube(K,[(dx,-22.4,41),(dx+3*s,-22.1,38),(dx+6*s,-21.4,40)],[.61,.79,.61],8)
    panel('d35662',[(dx-2.7,43),(dx+2.7,43),(dx,40.5)],-22.3,.71,.28)


def weapon():
    piece('Weapon')
    if hero==4:
        tube(K,[(23,-13.7,13),(31,-13.7,9),(38,-13.7,8),(46,-13.7,10)],.66)
        for j,(x,z) in enumerate([(28,12),(33,10),(39,8),(44,10)]):
            tube('ff4762',[(x+3.15*cos(a),-15+(-1)**j*1.75*sin(a),z+2.7*sin(a)) for a in [tau*i/16 for i in range(16)]],.84,8,True)
        def sword(x,z):return (46+x*.95+.315*z,10+z*.95-.315*x)
        for color,pts,d,y in [(K,[(-5.5,0),(-4.8,25),(4.9,35),(5.5,0)],2.4,-15),(A,[(-4.1,0),(-3.5,24),(3.6,32),(4.4,0)],2.69,-15),(W,[(-2.4,4),(-1.8,23),(2.8,29)],2.99,-15)]:
            panel(color,[sword(*p) for p in pts],y,d,.3)
        for color,r in [(K,3.38),(G,1.78)]:
            if color==G: tube(G,[(38.3,-18.2,12.6),(53.7,-18.2,7.4)],r,10)
            else:tube(K,[(38.3,-15,12.6),(53.7,-15,7.4)],r,10)
    if hero==5:
        # 左手白模板是道具，归 WeaponL，重建后仍与手臂分离。
        piece('WeaponL')
        tube(G,[(-22,-14,17),(-26,-14,30)],2.56,10)
        panel(K,[(-37,33),(-18,40),(-16,29),(-33,24)],-14,5.4,.5)
        panel('81b4a6',[(-36,33),(-19,39),(-17,29),(-33,25)],-14,5.71,.4)
        tube(K,[(-35,-20,32),(-18,-20,32.7)],.9)
        piece('Weapon')
        tube(K,[(21,-15,4),(37.5,-15,26)],3.32,12)
        tube(G,[(21,-17.33,4),(37,-17.33,26)],1.78,12)
        cushion(G,21,-16.8,4,1.84,2,1.83,12)
        panel(C,[(32,28),(34,34),(46,43.5),(44.12,29),(37,25)],-15,4.5,.58)
        panel('145055',[(37,25),(46,43.5),(44.12,29)],-15,4.91,.4)
        cushion(A,46,-15,37,2.67,3,2.73,12)
    if hero==6:
        cushion('fc8632',31,-16,13.75,10.9,10.3,10.8,22,1,12)
        for k in range(-2,3):
            seq=[]
            for j in range(18):
                a=tau*j/18; x=k*2.75; r=sqrt(10.48**2-x*x)
                seq.append((31+x*.963+sin(a)*r*.269,-16+r*cos(a),13.75+sin(a)*r*.963-x*.269))
            tube('ffbb79' if k%2 else 'ffae61',seq,.86,8,True)
        cushion(W,28.1,-25.49,19,2,1.17,.89,10)
    if hero==7:
        cushion(F,26.15,-14,12.35,6.44,4.7,6.42,14)
        cushion('ff9aaf',26.3,-18.5,12,2.67,1.36,2.79,12)
        for i in [-1,0,1]:
            x=26+i*3.2
            loft(W,[(15,1.65,1.7,x,-14),(17,1.42,1.63,x+.7,-14),(20.1,.63,1.1,x+1.63,-14),(21.1,.13,.25,x+2.1,-14)],8)
def create():
    mat=bpy.data.materials.new('Tint')
    mat.use_nodes=True
    tree=mat.node_tree
    shader=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs["Roughness"].default_value=.79
    node=tree.nodes.new("ShaderNodeVertexColor");node.layer_name="Color"
    tree.links.new(node.outputs['Color'],shader.inputs['Base Color'])
    total=0
    for k,(v,f,col,smooth) in groups.items():
        me=bpy.data.meshes.new(k)
        me.from_pydata(v,[],f)
        me.update()
        for p,s in zip(me.polygons,smooth):p.use_smooth=s
        bm=bmesh.new();bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        bm.to_mesh(me);bm.free()
        attr=me.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
        for pair,value in zip(attr.data,col):pair.color_srgb=value
        me.materials.append(mat)
        ob=bpy.data.objects.new(k,me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        bpy.context.view_layer.objects.active=ob
        me.calc_loop_triangles()
        total+=len(me.loop_triangles)
    print('TRIS',hero,total)
    if stage>=3:
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=1.22,island_margin=.001)
        bpy.ops.object.mode_set(mode='OBJECT')
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/f'{hero:02}.blend'))
        bpy.ops.export_scene.gltf(filepath=str(ROOT.parent/'export'/f'{hero:02}.glb'),use_selection=True,export_format='GLB',export_animations=False,export_yup=True)
def render():
    scene=bpy.context.scene
    scene.render.engine='BLENDER_WORKBENCH'
    scene.render.film_transparent=True
    sh=scene.display.shading
    sh.light='STUDIO';sh.color_type='VERTEX' if stage>=2 else 'SINGLE'
    sh.show_specular_highlight=False;sh.show_cavity=True
    sh.show_object_outline=False
    scene.view_settings.view_transform='Standard'
    scene.render.resolution_x=480;scene.render.resolution_y=330
    scene.render.resolution_percentage=100
    scene.display.render_aa='8'
    cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'))
    scene.collection.objects.link(cam);scene.camera=cam
    cam.data.type='ORTHO';cam.data.ortho_scale=160
    views=[('front',0,0),('quarter',45,6),('right',90,0),('back',180,0),('game',15,53.48)]
    for key,a,e in views:
        az,el=map(radians,[a,e])
        d=Vector((sin(az)*cos(el),-cos(az)*cos(el),sin(el)))
        cam.location=Vector((0,0,45))+d*220
        cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(ROOT/f'review/{stage}/{hero:02}_{key}.png')
        bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:]
    stage=int(args[0])
    for hero in list(map(int,args[1:])) or [4,5,6,7]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        groups={}
        C,A,F=[('b8274a','ff194c','ffd9d6'),('186464','76ffd4','263f47'),('2387e7','ffb44a','ef8c33'),('f2f2e7','36c6d9','f9e5bc')][hero-4]
        body()
        if hero<6:human()
        else:cat()
        weapon();create();render()
