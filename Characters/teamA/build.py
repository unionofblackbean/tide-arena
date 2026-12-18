"""Parametric sculpting for Tide fighters 00-03. Native art units, Z up, y toward viewer before mesh conversion."""
import bpy, bmesh, sys, json, math
from math import pi,cos,sin,sqrt
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
from pathlib import Path
root=Path(__file__).resolve().parent
expo=root.parent/'export'
expo.mkdir(exist_ok=True)
K='131D3A';W='FFF9EF';G='FFCB3C';F='FF4762';O='FC8632';P='FFD8B6'
pal=[('FFCB35','63FFC5','FEE066'),('8040DD','FFB82D','341D32'),('322A52','C866FF','554074'),('FFCB2F','FF6126','74432F')]
def mix(a,b=K,r=.4):
    return ''.join('%02x'%round(int(a[i:i+2],16)*(1-r)+int(b[i:i+2],16)*r) for i in (0,2,4))
def color(h):
    if h not in mats:
        m=bpy.data.materials.new('Ink_'+h)
        srgb=[int(h[i:i+2],16)/255 for i in (0,2,4)]
        m.diffuse_color=[((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in srgb]+[1]
        m.roughness=.72
        mats[h]=m
    return mats[h]
def group(s):
    global grp
    grp=s
def mesh(c,vs,fs,smooth=True,sub=0):
    me=bpy.data.meshes.new(grp)
    me.from_pydata([(x,-y,z) for x,y,z in vs],[],fs)
    me.update()
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.materials.append(color(c))
    for face in me.polygons:face.use_smooth=smooth
    ob=bpy.data.objects.new(grp,me)
    low.objects.link(ob)
    groups.setdefault(grp,[]).append(ob)
    if sub:
        mod=ob.modifiers.new('Satin','SUBSURF')
        mod.levels=mod.render_levels=sub
        bpy.context.view_layer.objects.active=ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob
def skin(c,rings,sub=0,smooth=True):
    n=len(rings[0])
    last=(len(rings)-1)*n
    fs=[list(range(n)), list(range(last,last+n))[::-1]]
    for j in range(0,last,n):
        for i in range(n):
            a=j+i;b=j+(i+1)%n
            fs.append((a,a+n,b+n,b))
    return mesh(c,[p for ring in rings for p in ring],fs,smooth,sub)
def power(x,e):
    return math.copysign(abs(x)**e,x)
def loft(c,sections,e=.86,n=16,sub=1,warp=None):
    """Each row describes (z, width radius, depth radius, centre x, centre y)."""
    rings=[]
    for z,w,d,x,y in sections:
        ring=[]
        for i in range(n):
            t=2*pi*i/n
            p=(x+w*power(cos(t),e),y+d*power(sin(t),e),z)
            ring.append(warp(*p) if warp else p)
        rings.append(ring)
    return skin(c,rings,sub)
def form(c,x,y,z,w,d,h,e=.90,n=14,k=8,warp=None):
    rows=[]
    for j in range(k+1):
        t=pi*(j/k-.5)*.97
        r=cos(t)**e
        rows.append((z+h*power(sin(t),e),w*r,d*r,x,y))
    return loft(c,rows,e,n,0,warp)
def slab(c,path,front,back,bevel=.4,warp=None):
    vs=[(x,y,z) for y in (front,back) for x,z in path]
    n=len(path)
    fs=[list(range(n)),list(range(n,2*n))[::-1]]
    for i in range(n):
        j=(i+1)%n
        fs.append((i,j,j+n,i+n))
    ob=mesh(c,vs,fs,False)
    if bevel:
        m=ob.modifiers.new('Soft bevel','BEVEL')
        m.width=bevel;m.segments=2;m.harden_normals=True
        bpy.context.view_layer.objects.active=ob
        bpy.ops.object.modifier_apply(modifier=m.name)
    if warp:
        for v in ob.data.vertices:
            x,y,z=warp(v.co.x,-v.co.y,v.co.z); v.co=(x,-y,z)
    return ob
def panel(c,x,y,z,w,d,h,b=.5,warp=None):
    return slab(c,[(x-w,z-h),(x+w,z-h),(x+w,z+h),(x-w,z+h)],y+d,y-d,b,warp)
def tube(c,pts,r,n=8,closed=False):
    pts=[V(p) for p in pts]
    rings=[];ax=None
    for i,p in enumerate(pts):
        tangent=(pts[(i+1)%len(pts) if closed else min(i+1,len(pts)-1)]-pts[i-1 if i or closed else 0]).normalized()
        if ax is None: ax=tangent.orthogonal().normalized()
        a=tangent.cross(ax).normalized();ax=a.cross(tangent)
        R=r if isinstance(r,(int,float)) else r[i]
        rings.append([p+R*(cos(2*pi*j/n)*ax+sin(2*pi*j/n)*a) for j in range(n)])
    if closed:
        fs=[]
        for k in range(len(pts)):
            u=k*n;v=(k+1)%len(pts)*n
            for j in range(n):fs.append((u+j,u+(j+1)%n,v+(j+1)%n,v+j))
        return mesh(c,sum(rings,[]),fs)
    return skin(c,rings)
def decal(base,c,x,z,w,h,depth=.42,flare=.25,e=1,n=20):
    """Closed curved inlay with enough depth to sit against the fitted face."""
    rings=[]
    for r,offset in [(0.35,-1.6),(.93,-.95),(1,0),(.97,depth),(.68,depth+flare*.62),(.32,depth+flare)]:
        ring=[]
        for i in range(n):
            t=2*pi*i/n
            a=x+r*w*power(cos(t),e);b=z+r*h*power(sin(t),e)
            ring.append((a,base(a,b)+offset,b))
        rings.append(ring)
    return skin(c,rings)
def surface(*obs):
    trees=[]
    for ob in obs:
        trees.append(BVHTree.FromPolygons([v.co.copy() for v in ob.data.vertices],[p.vertices[:] for p in ob.data.polygons]))
    def ray(x,z):
        hits=[t.ray_cast((x,-100,z),(0,1,0))[0] for t in trees]
        return max([-hit.y for hit in hits if hit is not None] or [0])
    return ray
def stroke(base,c,path,width,d=.33):
    pts=[]
    for p,q in zip(path,path[1:]):
        for i in range(4):
            x=p[0]+(q[0]-p[0])*i/4; z=p[1]+(q[1]-p[1])*i/4
            pts.append((x,base(x,z)+d,z))
    x,z=path[-1];pts.append((x,base(x,z)+d,z))
    tube(c,pts,width)
    for p in [pts[0],pts[-1]]:form(c,*p,width,width,width,n=8,k=4)


def body():
    group("Body")
    # Lower weight on the frog, sleeveless cut on Court, angular shell on Frame, flared hem on Kindle.
    params=[(14.5,16,14,.92),(15.8,14.8,15.5,.69),(15.6,14.9,15.9,.48),(15.7,15.8,14.6,.68)]
    hip,waist,top,e=params[h]
    obj=loft(c,[(7,6,6,0,0),(7.6,hip*.82,10,0,0),(11,hip,12,0,0),(19,waist,13,0,0),(28,top,11.5,0,0),(34,top*.82,10,0,0),(37,8,8,0,0),(39,7,7,0,0)],e,20)
    if h==1:
        panel(K,-15.2,-12,26,8.5,5,13,2)
        panel(a,-19.4,-17,26,1.8,1.3,10,1)
        panel('4A396A',-11,-17,26,3,1,9,1)
    if h==2:
        panel(K,0,-12,30,12,4,8,2)
        for s in [-1,1]:
            panel(c,s*25,-9,36,10,7,8,1.4)
            panel(f,s*30,-6,36,9.4,9,9.4,1.6)
            if detail:
                panel(K,s*30,3.2,36,5.4,1,4.1,1)
                panel(a,s*30,4.2,36,3.7,.7,2.5,.6)
                for j in [0,1]:
                    panel(c,s*39,-8+j*5,36,1,1.7,5,.7)
                    panel(a,s*30,-15.2,37+j*-4,5,.6,.7,.36)
        group("Extra")
        for s in [-1,1]:
            tube(f,[(s*11,-12,31),(s*21,-15,39),(s*30,-14,54)],[4,4,3])
            panel(c,s*33,-11,55,10,8,8,1.4)
            panel(a,s*33,-2.7,55,5,1,3.2,.65)
            for j in range(3):panel(f,s*(37+j*2.6),-9,55,1.15,7,7,.8)
        group("Body")
    if h==3:
        slab(mix(c),[(-8,38),(-37.5,30),(-28,25),(-37,18),(-11,19)],-10,-13,.8,lambda x,y,z:(x,y+3*sin(x*.19),z))
        if detail:
            tube(mix(c,W),[(-26,-7,25),(-18,-9,29),(-10,-13,31)],[.22,1.0,.5])
    if not detail:return
    base=surface(obj)
    if h==0:
        decal(base,W,.1,19.1,10.1,10.0,.52,.44)
        for s in [-1,1]:
            for j in range(3):
                form(mix(c,W,.48),s*(6+j),-10.65,14+4*j,1.5,2,1.5,n=8,k=5)
    elif h==1:
        for s in [-1,1]:
            stroke(base,a,[(s*12.4,29),(s*12.6,22),(s*11.8,12)],1.15)
        for i in range(2):
            for col,rad in [(K,1.6),(a,.97)]:
                path=[(-7.5,21),(-6.7,22.8),(-4.8,23.4),(-3,23),(-2,21.1),(-2.5,19.1),(-7.4,14),(-1.6,14)] if not i else [(6.4,13.8),(6.4,23.1),(1,16.8),(8.6,16.8)]
                stroke(base,col,path,rad,.45 if col==K else 1.35)
    else:
        loft(K,[(11,13.5,11,0,0),(12,15.6,13.3,0,0),(17,16.2,13.5,0,0),(18,14,11,0,0)],e,20,1)
        panel(G,1,13.65,14.6,3.3,1.1,1.95,.85)
        if h==2:
            for col,rad in [(K,2.37),(a,1.1)]:
                stroke(base,col,[(-12.2,32),(0,20.2),(12.6,31.6)],rad,.2 if col==K else 1.75)
        else:
            slab(W,[(-14,31),(0,21),(14,31)],14,10,.55)
            stroke(lambda x,z:14.15,K,[(-14,31),(0,21),(14,31)],.75)
            form(K,.6,14,23.3,3.4,1.5,3.4)
            form(a,.6,15.2,23.3,2.4,1.1,2.4)
def limbs():
    for s in [-1,1]:
        x=9*s
        group('Leg'+('L' if s<0 else 'R'))
        sole=mix(c,K,.63)
        loft(sole,[(4,6,6,x,0),(7,6,6,x,0),(15,5.3,6,x*.84,0),(18,5,6,x*.83,0)],.83)
        loft(mix(c),[(0,6.1,8.6,x,2),(.2,7.4,10,x,2),(2,8,11,x,2.3),(7,8,11,x,2.1),(10,6.6,8,x,0),(10.7,5,6,x,0)],.65,16,1)
        if detail:
            loft(sole,[(0,6,9,x,2),(.1,7.5,10.4,x,2),(1.65,7.9,11,x,2),(2,6,9,x,2)],.65,16,1)
            tube(mix(c,W,.42),[(x-6,8,6),(x-5.3,11,6),(x-3,12.7,6),(x,13,6),(x+3,12.7,6),(x+5.3,11,6),(x+6,8,6)],[.9,1.6,1.9,1.9,1.9,1.6,.9])
        group('Arm'+('L' if s<0 else 'R'))
        jacket=mix(c) if h in [1,2] else c
        px=(-17.1 if h==2 else -18) if s<0 else 21
        py=5 if s<0 else 8
        loft(jacket,[(17,5.9,6,px,py),(20,8.3,7,px,py-1),(27,8.7,8.4,px*.93,1),(31,6.9,7.1,px*.82,.1),(33,4.3,5,px*.66,.1)],e=.77)
        form(W if h==1 else a,px,py,18,8,7.5,3.4,e=.56,n=14,k=6,warp=lambda x,y,z:(x,y,z-s*(x-px)*.25))
        glove=P if h==1 else mix(jacket)
        form(glove,px+.5,py+3,13.6,6.7,6.8,5.7,.61)
        if detail:
            for j in range(3):
                form(glove,px-3.5+3.7*j,py+7,13.5,2.5,3.35,4.2,.78,n=10,k=6)
            form(glove,px-s*4.7,py+7,15,3.2,3.1,3.55,n=10,k=6)
def weapon():
    group('Weapon')
    if h==0:
        fist=loft(c,[(2.7,6,6,28,18),(3.8,9,9,28.5,18),(10,11.5,10,29,18),(20,11.9,10,29.8,18),(25,9,8,30,18),(25.6,5,6,30,18)],.57)
        if detail:
            stroke(surface(fist),mix(c,W,.54),[(26.7,21.25),(30,21.05),(34,20.4)],1.34)
            form(K,21.7,25.6,9.3,5.6,4.1,5.4,.9)
            form(mix(c,W,.52),21.7,27.7,9.3,4.2,3.1,4.1)
            for j in range(3):
                form(mix(c,W,.12),37,17.8,9+j*4.3,3.5,5.6,2.8,n=10,k=6)
    if h==1:
        form(O,30,19,15.5,11,11,11,n=32,k=20)
        if detail:
            for a1 in (0,1.04):
                tube(K,[(30+11*cos(t)*cos(a1),19+11*sin(t),15.5-11*cos(t)*sin(a1)) for t in [i*pi/18 for i in range(36)]],.61,6,True)
            for s in [-1,1]:
                pts=[]
                for i in range(36):
                    t=i*pi/18; xx=s*(6.4-1.4*cos(2*t));r=sqrt(123-xx*xx)
                    pts.append((30+xx,19+r*cos(t),15.5+r*sin(t)))
                tube(K,pts,.6,6,True)
            decal(surface(groups['Weapon'][0]),'FFDCAC',29,21,3.4,1.2,.29,.25,n=16)
    if h==2:
        panel(c,32,15,17,11,10,8.8,1.6)
        if detail:
            for i in range(3):
                panel(f,31+i*4.2,16,17,1.7,10.7,7.7,1.1)
            panel(K,29,26.6,18,5.7,1.5,4,.9)
            panel(a,29,28.1,18,4.15,.6,2.7,.45)
    if h==3:
        panel(F,26,19,14.3,5.9,4.1,11.3,1.35)
        panel('AFB9DC',26.7,19,23.6,5.6,4.2,3.9,.95)
        loft(O,[(27,2.7,3,27,19),(31,6.7,4.9,28.2,19),(36,5.8,4.3,28.4,19),(41,2.9,2.5,29.3,19),(46,.19,.24,30,19)],.95)
        if detail:
            loft(G,[(27.1,1.2,1.5,26,22),(31,3,3,27.5,22),(34,2.9,2.3,28,22),(39,.1,.2,29,22)],.99,10)
            loft(O,[(30,2.2,2.2,26,19),(35,3.2,2.8,25,19),(41,.12,.1,23,19)],.93,10)
            for i in range(4):
                panel(K,23.7+i*2.1,23.15,23.6,.46,.3,1.5,.22)
            panel(K,26.4,19,20,5.65,4.3,.7,.3)
            panel(mix(F,W),22.6,23.07,13,.6,.36,5.4,.28)


def frog():
    def frogface(x,y,z):
        swell=math.exp(-((abs(x)-14.5)/8.2)**2)
        return (x,y+2*swell*min(1,max(0,(z-48)/11)),z+max(0,(z-50)/19)**1.7*(6.3*swell-.55))
    head=loft(c,[(31,8,7,0,0),(31.5,16,13,0,0),(34,22,17,0,0),(39,27,19,0,0),(47,28.7,21,0,0),(54,28.1,20,0,0),(63,27.3,18.5,0,0),(68,25.6,14,0,0),(69.5,19.9,10,0,0),(69.8,15,5,0,0),(69.9,5,2,0,0)],.76,40,1,frogface)
    if not detail:return
    base=surface(head)
    belly=decal(base,'FFF8B6',1.8,41,14.8,7.8,.4,.35,1,32)
    for x in (-11,17):
        orb=decal(base,K,x,59,3.99,6,.79,.92,1,24)
        decal(surface(orb),W,x+1,61,1.8,1.78,.29,.15)
    for x in (-17.5,20.4):
        decal(base,'F98753',x,47,4,2,.32)
    for x in (0,4):decal(base,K,x,50,1,1,.25,.1,n=12)
    stroke(surface(head,belly),K,[(-9,46.1),(-5.9,43),(1,42),(9,43),(12,46)],.94,.57)
def court():
    head=loft('985538',[(32,6,7,1,0),(32.95,17.75,14,1,0),(38,22,18,1,0),(44,23.1,19,1,0),(58,22.8,18,1,0),(66,15,12,1,0)],.63,20)
    for s in [-1,1]:
        form('985538',s*21.6,1,47,6.5,5,6.6,.94)
        if detail: form('763B2D',s*22,5.4,47,2.8,1.2,3)
    hair='241F3B'
    loft(hair,[(39,14,7,0,-10),(42,18,11,0,-9),(50,22,12.3,0,-8),(56,24,19,0,-1),(65.4,24.7,19,0,0),(72,16,13,0,0),(74,8,7,0,0)],.82,20)
    for j in range(3):
        for i in range(-2,3):
            x=i*7.7;z=69.1-(j-1)**2*1.1
            form(hair,x,(16-abs(i)*1.4)*(1-j),z,5.75 if j!=1 else 7.8,7.95,5.9,.82,n=12,k=7)
    band=loft(a,[(53,22,18,0,0),(53.9,26.9,20.5,0,0),(58,27.6,21.4,0,0),(62.3,25.4,20.6,0,0),(63,22,19,0,0)],.68,22)
    visor=form(K,1,13.5,46,23.5,7,7.8,.54,28,12)
    if not detail:return
    bg=surface(band)
    path=[(4+cos(i*pi/4)*(4 if i%2==0 else 1.65),58+sin(i*pi/4)*(4 if i%2==0 else 1.65)) for i in range(8)]
    slab(c,path,22.2,19.5,.28)
    base=surface(visor)
    for x in (-6,12):
        glint=decal(base,a,x,46,2.65,4.6,.7,.3,.67)
        decal(surface(glint),W,x-.64,48.3,1,1,.45,.1,n=12)
    stroke(surface(head),K,[(4,37),(9,38)],.81)
def frame():
    head=loft(c,[(35,18,15,0,0),(36,25.5,18.2,0,0),(39,25.5,18.8,0,0),(68.7,25.5,18.8,0,0),(72,25,18.4,0,0),(72.5,20,14,0,0)],.235,24)
    for s in [-1,1]:
        slab(c,[(15*s,66),(29.7*s,82),(26*s,61)],20,8,1.12)
        if detail:
            slab(f,[(17*s,67),(26.9*s,78.6),(25.4*s,63)],20.6,19,.44)
            stroke(lambda x,z:20.9,a,[(s*21,68),(s*24,71)],.89)
            for y in [-9,0,9]: panel(f,s*25.55,y,50,.8,2,3,.45)
            panel(f,s*12,-18.8,53,8,.74,2.8,.78)
            panel(a,s*12,-19.4,53,3.6,.6,.78,.36)
    if not detail:return
    base=surface(head)
    for x,z in [(-18,63),(13,64),(7,42),(-8,41)]:
        decal(base,f,x,z,2.6,2.6,.42,.06,.47,12)
    for x in [-9,12]:
        panel(a,x,18.9,52,8,.82,3.05,.18)
        panel(W,x,19.5,52,2.6,.7,3.5,.22)
def kindle():
    # Hood sweeps from the face opening around the skull to the rear seam.
    contour=[(0,78.5),(7,76.5),(24.5,60),(31,40),(21,35),(8,32),(-11,31),(-30,40),(-22,62),(-4,76)]
    contour=[(x*.88+u*.12,z*.88+v*.12) for i,(x,z) in enumerate(contour) for u,v in [contour[i-1],contour[(i+1)%len(contour)]]]
    rings=[]
    for y,size,off in [(-21,.13,-1),(-20,.63,0),(-13,.93,0),(0,1,0),(11,1,0),(15,1,0),(18,.93,-1),(19,.82,-3),(19,.78,-4),(16,.70,-5),(12,.55,-5)]:
        rings.append([(x*size,y,54+(z-54)*size+off) for x,z in contour])
    hood=skin(c,rings,1,True)
    mask=form(K,2,15,46.2,22.3,8.6,15.3,.93,32,12)
    if not detail:return
    face=surface(mask)
    bang=[(-14,46),(-9,54),(2,59),(15,54),(19,47),(11,50),(8.3,46),(1,52),(-7,46),(-7,49)]
    slab(f,bang,25.86,18,.47,lambda x,y,z:(x,y-.008*(x-2)**2-.012*(z-46)**2,z))
    for x in [-5,12]:decal(face,G,x,43.1,1.6,3.1,.58,.25,.64)
    stroke(surface(hood),'FFF5B4',[(-18,60),(-11,65),(-1,71.2),(3.5,71.4)],1.17)
    # rear seam follows the hood contour
    for side in (-1,1):
        for i in range(3):
            x=side*(2+i*2.5)
            form(mix(c,W,.32),x,-20.45,54,1.05,1.36,1.0,n=8,k=4)
def generate():
    body();limbs();weapon()
    group('Head')
    [frog,court,frame,kindle][h]()
    for key,objs in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for ob in objs:ob.select_set(True)
        ob=objs[0];bpy.context.view_layer.objects.active=ob
        if len(objs)>1:bpy.ops.object.join()
        ob.name=ob.data.name=key
        ob.hide_render=key=='Extra'
        ob.select_set(False)
def review():
    scene=bpy.context.scene
    scene.render.engine='BLENDER_WORKBENCH'
    scene.render.film_transparent=True
    scene.view_settings.view_transform='Standard'
    sh=scene.display.shading;sh.color_type='MATERIAL';sh.light='STUDIO'
    sh.show_object_outline=False
    scene.display.render_aa='8'
    scene.render.resolution_x=480;scene.render.resolution_y=330
    scene.render.resolution_percentage=100
    data=bpy.data.cameras.new('Review')
    cam=bpy.data.objects.new('Review',data)
    scene.collection.objects.link(cam)
    scene.camera=cam
    data.type='ORTHO';data.ortho_scale=160;data.clip_end=1200
    folder=out/stage
    folder.mkdir(exist_ok=True)
    for view,az,el in [('front',0,0),('quarter',45,0),('side',90,0),('back',180,0),('game',0,53.48)]:
        a=math.radians(az);e=math.radians(el)
        d=V((sin(a)*cos(e),-cos(a)*cos(e),sin(e)))
        cam.location=V((0,0,46))+d*450
        cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(folder/(view+'.png'))
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam,do_unlink=True)
def save():
    count=0
    for ob in low.objects:
        ob.select_set(True)
        bpy.context.view_layer.objects.active=ob
        count+=sum(len(p.vertices)-2 for p in ob.data.polygons)
    print('Tris',h,count)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'master.blend'))
    bpy.ops.export_scene.gltf(filepath=str(expo/f'{h:02}.glb'),use_selection=True,export_animations=False,export_apply=True,export_yup=True)
stage=sys.argv[-1]
detail=stage!='block'
for h in range(4):
    out=root/f'{h:02}'
    c,a,f=pal[h]
    groups={};mats={}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    low=bpy.data.collections.new("LOW")
    bpy.context.scene.collection.children.link(low)
    generate();review()
    if stage=='final': save()
