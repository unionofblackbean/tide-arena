"""Blender 4.5 --background --python-exit-code 1 --python Characters/teamE/cards/build.py
Stations are (card y, left, right, depth radius, optional forward offset).
Only forward faces inside a paint window use the original card UVs.
"""
from pathlib import Path
from math import sin,cos,pi,copysign
from mathutils import Vector
import bpy,bmesh,shutil

ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'Build/card_models'
OUT.mkdir(parents=True, exist_ok=True)
U=.24
ink='171932'
white='fffafa'
gold='ffcc44'
cyan='52ebff'
steel='535c77'
skin='ffdbca'


def point(p):
    x,y,z=p
    return ((x-center)*U,-z*U,(ground-y)*U)


def part(name):
    global active
    active=parts.setdefault(name,([],[],[]))


def mesh(verts,faces,col,paint=None,smooth=True):
    v,f,attr=active
    start=len(v)
    v.extend(map(point,verts))
    for face in faces:
        f.append([start+i for i in face])
        use=False
        if paint:
            x,y,z=[sum(verts[i][j] for i in face)/len(face) for j in range(3)]
            use=paint(x,y,z)
        attr.append((col,use,smooth))


def bridge(v,n,col,paint=None,smooth=True):
    faces=[list(range(n)),list(range(len(v)-n,len(v)))]
    for k in range(0,len(v)-n,n):
        for i in range(n):
            a,b=k+i,k+(i+1)%n
            faces.append([a,b,b+n,a+n])
    mesh(v,faces,col,paint,smooth)


def cut(x1,x2,y1,y2,d=0):
    return lambda x,y,z:x1<x<x2 and y1<y<y2 and z>d


def loft(col,rows,paint=None,p=1,n=32):
    v=[]
    def power(t):
        return copysign(abs(t)**p,t)
    for y,l,r,d,*off in rows:
        for i in range(n):
            t=i*2*pi/n
            v.append(((r+l)/2+(r-l)*power(sin(t))/2,y,(off or [0])[0]+d*power(cos(t))))
    bridge(v,n,col,paint)


def ball(col,x,y,z,a,b,c,paint=None,p=1,n=24):
    rows=[]
    for i in range(n//2+1):
        t=(2*i/n-.5)*(pi-.035)
        w=cos(t)**p
        rows.append((y+b*copysign(abs(sin(t))**p,sin(t)),x-a*w,x+a*w,c*w,z))
    loft(col,rows,paint,p,n)


def box(col,x,y,z,a,b,c,paint=None):
    loft(col,[(y-b,x-a+2,x+a-2,c-2,z),(y-b+2,x-a,x+a,c,z),
              (y+b-2,x-a,x+a,c,z),(y+b,x-a+2,x+a-2,c-2,z)],paint,.19,16)


def rod(col,a,b,r,s=None,n=12):
    axis=(Vector(b)-Vector(a)).normalized()
    u=axis.orthogonal().normalized()
    w=u.cross(axis)
    v=[tuple(Vector(q)+(cos(i*2*pi/n)*u+sin(i*2*pi/n)*w)*rad)
       for q,rad in [(a,r),(b,r if s is None else s)] for i in range(n)]
    bridge(v,n,col)


def plate(col,xy,z,r,paint=None):
    v=[(x,y,z+d) for d in (-r,r) for x,y in xy]
    bridge(v,len(xy),col,paint,False)


def smile(color, points, width):
    for a,b in zip(points,points[1:]):
        rod(color,a,b,width,n=8)
    for x,y,z in points:
        ball(color,x,y,z,width,width,width,n=10)


def iris(x,y,z,w,h,color):
    ball(ink,x,y,z,w+2,h+2,5,n=20)
    ball('fff4e6',x,y,z+3,w,h,4,n=20)
    ball(color,x+1,y+1,z+6,w*.72,h*.83,4,n=20)
    ball('3b273e',x+1,y+1,z+9,w*.39,h*.58,2,n=16)
    ball(white,x-w*.30,y-h*.41,z+10,w*.24,h*.22,2,n=12)
    ball(white,x+w*.34,y+h*.38,z+9,w*.12,h*.12,1.5,n=10)


def build(h,c,g):
    global parts,center,ground
    center,ground,parts=c,g,{}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path=ROOT/'Arena/art'/('nailong.png' if not h else f'hero{h}.png')
    pic=bpy.data.images.load(str(path))
    pic.name='Card'+str(h)
    mats=[]
    for key in ['Enamel','Paint']:
        mat=bpy.data.materials.new(key)
        mat.use_nodes=True
        nodes=mat.node_tree.nodes
        src=nodes.new('ShaderNodeTexImage' if key=='Paint' else 'ShaderNodeVertexColor')
        if key=='Paint':
            src.image=pic
        else:
            src.layer_name='Tint'
        mat.node_tree.links.new(src.outputs[0],nodes.get('Principled BSDF').inputs['Base Color'])
        mats.append(mat)
    generators[h]()
    for name,(v,f,attr) in parts.items():
        m=bpy.data.meshes.new(f'CH_{h:02}_{name}')
        m.from_pydata(v,[],f)
        m.materials.append(mats[0])
        if any(a[1] for a in attr):
            m.materials.append(mats[1])
        uv=m.uv_layers.new()
        color=m.color_attributes.new(name='Tint',domain='CORNER',type='BYTE_COLOR')
        uv=m.uv_layers.active
        for poly,(t,use,smooth) in zip(m.polygons,attr):
            poly.material_index=int(use)
            poly.use_smooth=smooth
            rgba=tuple(i/255 for i in bytes.fromhex('ffffff' if use else t))+(1.,)
            for j in poly.loop_indices:
                x,_,z=v[m.loops[j].vertex_index]
                uv.data[j].uv=((center+x/U)/pic.size[0],1-(ground-z/U)/360) if use else (.5,.5)
                color.data[j].color_srgb=rgba
        bm=bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold for e in bm.edges)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(m)
        bm.free()
        obj=bpy.data.objects.new(name,m)
        bpy.context.collection.objects.link(obj)
    pic.pack()
    target=ROOT/f'Characters/export/{h:02}.glb'
    bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_vertex_color='ACTIVE',
                              export_image_format='AUTO',export_animations=False,export_yup=True)
    shutil.copyfile(target,ROOT/'Arena/actors'/target.name)
    # Keep attack props editable but hidden when opening the source at rest.
    for obj in bpy.context.scene.objects:
        if obj.name.startswith('Weapon'):
            obj.hide_set(True)
            obj.hide_render=True
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            viewport=area.spaces.active
            viewport.region_3d.view_location=(0,0,42)
            viewport.region_3d.view_distance=139
            viewport.region_3d.view_rotation=(.7071068,.7071068,0,0)
            viewport.region_3d.view_perspective='ORTHO'
            viewport.overlay.show_overlays=False
            viewport.shading.type='MATERIAL'
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/f'{h:02}.blend'))


def dragon():
    butter='ffd263'
    part('Head')
    loft(butter,[(9,110,132,11),(11,97,145,24),(17,79,163,40),(27,59,182,57),
        (42,43,202,71),(61,30,216,82),(83,21,225,90),(104,16,230,95),
        (125,12,234,98),(140,12,234,99),(154,16,227,95),(167,24,220,89),
        (180,40,202,75),(188,61,181,60),(194,88,156,37),(196,112,130,11)],
        n=48)
    part('Face')
    for x in [68,163]:
        ball('31412b',x,115,90,30,32,12,n=28)
        ball('5f9b4b',x,115,100,25,27,7,n=24)
        ball('18251e',x,115,105,18,20,6,n=24)
        ball('f6ffef',x-7,106,110,8,8,4,n=16)
        ball('e9ffda',x+6,124,110,4,4,3,n=12)
    smile('383028',[(96,159,98),(106,164,103),(114,165,104),(124,163,103),(132,159,101)],2.5)
    part('Body')
    loft('ffc349',[(167,92,152,28),(186,64,180,50),(197,61,181,59),(205,54,190,62),
        (225,48,196,68),(250,41,201,74),(268,41,201,73),(283,45,197,70),
        (299,54,188,61),(311,73,169,48),(319,96,146,26)],cut(56,183,202,312,30))
    # Curving tail, swept away from the back of the hip
    tail=[]
    for x,y,z,r in [(134,270,-43,28),(149,280,-60,26),(166,288,-76,21),
                    (183,291,-88,17),(202,288,-99,13),(217,280,-108,8),(224,274,-112,2)]:
        for i in range(20):
            t=i*pi/10
            tail.append((x+.58*r*sin(t),y+r*cos(t),z+.82*r*sin(t)))
    bridge(tail,20,butter)
    for k,side in [(-1,'L'),(1,'R')]:
        part('Arm'+side)
        x=121+94*k
        loft(butter,[(188,121+k*59-8,121+k*59+8,9),(198,121+k*68-15,121+k*68+15,16),
            (217,x-12*k-17,x-12*k+17,17,4),(231,x-5*k-17,x-5*k+17,18,8),
            (245,x-4*k-17,x-4*k+17,17,12),(252,x-5*k-11,x-5*k+11,12,13),
            (255,x-6*k-4,x-6*k+4,4,13)])
        ball('ffc350',x-14*k,244,22,7,9,7,n=12)
        part('Leg'+side)
        b=121+k*41
        loft('f8b83e',[(282,b-22,b+22,26),(300,b-27,b+27,29),
            (325,b-25,b+25,26),(340,b-24,b+24,25)])
        ball('ffbf43',b+3*k,336,12,32,14,40,p=.66)
        for j in [-1,1]:
            ball('fff2cb',b+3*k+j*11,341,48,8,7,5,n=16)
        part('Weapon' if k>0 else 'WeaponL')
        ball('ffac20',x,240,16,24,26,26)
        for i in [-1,0,1]:
            ball('ffdc55',x+i*12,245,35,8,11,9,n=12)
        rod('fff5cd',(x,214,10),(x,225,13),21)
    part('WeaponSkill')
    ball('fffae0',213,222,44,21,27,21)
    ball('ffb920',213,224,63,11,12,4)


def fox():
    orange='f58136'
    hair='e7dcf6'
    part('Head')
    # Flared orange hood wraps around the separate head and its fringe
    loft(orange,[(37,82,101,14,-9),(42,64,119,32,-9),(55,43,137,52,-9),
        (76,28,152,67,-9),(103,19,162,76,-9),(126,12,174,78,-8),
        (143,10,181,78,-7),(157,24,167,68,-9),(165,44,145,52,-9),
        (170,67,121,25,-9)],None)
    # Skin sits inside the hood, with a separate fringe and raised features.
    loft(skin,[(59,73,84,8,45),(67,60,101,18,51),(81,44,119,28,51),
        (98,31,134,39,46),(112,27,143,44,43),(127,30,145,46,42),
        (144,34,141,44,42),(155,47,129,39,40),(164,66,112,25,40),
        (166,79,99,12,35)],n=40)
    for x,w,end in [(53,13,120),(68,13,114),(82,16,121),(98,15,119),(116,13,115)]:
        loft(hair,[(71,x-4,x+4,5,71),(84,x-w,x+w,10,76),(99,x-w,x+w,11,81),
            (end,x-3,x+5,3,88)],n=16)
    part('Face')
    for x in [64,114]:
        iris(x,134,81,11,14,'a45a37')
    ball('ffc2a9',89,145,86,4,3,3,n=12)
    smile('a76464',[(82,152,85),(88,154,87),(95,152,86)],1.55)
    part('Head')
    # Rolled hood brim and tapered locks follow the hairline
    brim=[(16,145,27,8),(21,114,43,10),(33,90,52,10),(52,70,56,10),
          (76,56,55,10),(93,60,54,10),(114,71,51,11),(137,93,51,11),
          (153,117,43,11),(166,149,28,9)]
    rim=[]
    for i,(x,y,z,r) in enumerate(brim):
        z+=6
        a=brim[max(i-1,0)]
        b=brim[min(i+1,len(brim)-1)]
        u=Vector((a[1]-b[1],b[0]-a[0])).normalized()
        for j in range(16):
            t=j*pi/8
            rim.append((x+u.x*r*cos(t),y+u.y*r*cos(t),z+sin(t)*r))
    bridge(rim,16,'ff8e36')
    for k,side in [(-1,'L'),(1,'R')]:
        x=91+k*68
        loft(orange,[(10 if k==1 else 15,x-2,x+2,3),(21,x-9-4*k,x+9-4*k,10),
            (44,x-25-18*k,x+25-18*k,17),(68,x-25-21*k,x+25-21*k,19),
            (89,x-15-21*k,x+15-21*k,12)],cut(16,167,12,85,2),n=20)
        rod('ae4821',(x-3*k,141,22),(x,174,21),5,4)
        for j in range(2):
            x1=88+(49+j*8)*k
            loft(hair,[(99,x1-4,x1+4,4,48),(121,x1-8,x1+8,11,55),
                (148,x1-8,x1+8,10,61),(167-j*5,x1-12*k-1,x1-12*k+1,2,48)],None,n=16)
    part('Body')
    loft(orange,[(162,63,119,31),(182,59,123,35),(204,50,132,42),
        (227,46,136,43),(245,43,139,42),(255,53,129,34)],cut(63,113,177,213,31))
    ball('bf5025',91,175,0,46,13,46,cut(50,133,171,187,23),.74)
    rod('28243a',(91,211,0),(91,228,0),44,45,36)
    box(gold,78,220,45,10,8,4,cut(68,88,212,228,45))
    rod(ink,(97,198,49),(157,283,39),7)
    for f in [0,.28,.67,1]:
        a=Vector((97,198,49)).lerp(Vector((157,283,39)),f)
        rod('ce8b45',a,a+Vector((2,3,0)),8)
    plate(ink,[(88,225),(99,223),(97,259),(89,255)],45,3)
    plate(ink,[(96,223),(102,223),(117,255),(110,259)],45,3)
    for k,side in [(-1,'L'),(1,'R')]:
        part('Arm'+side)
        x=92+k*59
        loft(orange,[(183,x-24*k-6,x-24*k+6,7),(197,x-18*k-13,x-18*k+13,14),
            (217,x-6*k-19,x-6*k+19,20,6),(230,x-5*k-16,x-5*k+16,17,8),
            (240,x-3*k-14,x-3*k+14,14,11)],None)
        rod('bf5229',(x-4*k,231,10),(x,241,12),17,16)
        ball(skin,x,250,15,12,12,13,n=16)
        ball(skin,x-10*k,248,23,5,7,6,n=12)
        part('Leg'+side)
        b=91+k*29
        loft('eb712d',[(230,b-21,b+21,21),(253,b-26,b+26,26),(278,b-26,b+26,28),
            (289,b-25,b+25,28),(304,b-18,b+18,19),(315,b-16,b+16,17)],None)
        rod('c25b2d',(b,304,0),(b,310,0),20)
        ball('e4dbf6',b,314,0,19,9,20,p=.6,n=16)
        rod('bdb6d6',(b,318,0),(b+3*k,338,0),16,17)
        rod(ink,(b,321,0),(b,328,0),17)
        box(gold,b+4*k,325,16,6,5,3)
        ball('eeeafb',b+5*k-2,340,8,21,9,27,None,.68)
        ball('923f25',b+5*k-2,347,8,21,4,28,p=.55,n=16)
        part('Weapon' if k>0 else 'WeaponL')
        length=191 if k>0 else 118
        rod(ink,(x,250,-9),(x,250,37),6)
        rod(gold,(x,250,34),(x,250,39),15)
        for off,col in [(0,'eefaff'),(-5,'ff9d45')]:
            rod(col,(x+off,250,39),(x+off,241,length),6 if off==0 else 3,4)
        rod(white,(x,241,length),(x,237,length+18),5,.4)


def robot():
    shell='484f66'
    ice='d3dbed'
    part('Head')
    ball(shell,153,139,-7,90,63,66,p=.24,n=32)
    ball(ice,141,139,47,77,63,30,p=.23,n=32)
    ball('102237',139,139,73,61,50,10,p=.22,n=36)
    part('Face')
    for k in [-1,1]:
        x=139+k*35
        plate('f9be45',[(x-16,126),(x+16,126),(x+14,141),(x+7,148),(x-7,148),(x-14,142)],84,2.4)
        ball(ink,x+3,135,87,3.8,9.6,2.7,n=16)
        rod(ink,(x-17,123-k*5,87),(x+17,123+k*5,87),3.5)
    plate('081425',[(104,161),(126,163),(151,163),(174,156),(165,173),(147,181),(125,178)],84,2.4)
    for x,y in [(116,162),(128,164),(151,175),(164,163)]:
        plate(white,[(x-5,y),(x+5,y),(x,y+(6 if y<174 else -6))],87,2.2)
    smile('98b7ca',[(162,95,84),(155,108,84),(161,121,85),(153,127,85)],1.25)
    part('Head')
    for k in [-1,1]:
        for j in [-1,1]:
            ball(steel,139+k*66,139+51*j,74,4,4,4,n=12)
        if k>0: box('29334d',151+k*89,162,-6,6,12,16)
        box(gold,151+k*78,136,58,8,17,6)
        for j in range(3):
            box(ink,151+k*89,110+10*j,-8,3,3,18)
        for j in range(2):
            x=151+k*(21+j*21)
            rod(ink,(x,80,0),(x+k*(6+7*j),29+j*9,0),5)
            rod(steel,(x,79,3),(x+k*(6+7*j),30+j*9,3),2)
        rod('768295',(151,45,0),(151+60*k,57,0),4)
    rod(ink,(151,77,0),(151,55,0),39)
    rod(gold,(151,66,0),(151,57,0),40)
    plate(cyan,[(160,9),(135,43),(146,47),(141,68),(161,41),(153,38)],43,4,cut(133,165,7,70,43))
    for j in range(3):
        box('202d42',151,119+j*16,-73,51,4,3)
    part('Body')
    ball('252e44',151,254,0,48,58,40,p=.6)
    box(ink,151,272,0,39,9,40)
    box(gold,136,273,42,12,5,4)
    box('147f9d',137,242,42,23,20,6,cut(114,160,222,260,42))
    box(cyan,137,242,48,11,11,3,cut(126,148,231,253,48))
    ball('ddd2c7',151,257,-30,58,54,19,p=.46,n=24)
    box('575b6d',151,243,-50,20,14,4)
    box(cyan,151,243,-54,13,4,3)
    # Mirrored coat panels, open over the core
    for k,side in [(-1,'L'),(1,'R')]:
        part('Body')
        x=153+k*46
        loft('eee2d3',[(201,x-23*k-13,x-23*k+13,19),(214,x-14*k-23,x-14*k+23,42),
            (239,x-6*k-14,x-6*k+14,37),(285,x-17,x+17,40),
            (312,x-17,x+23,43),(320,x+16*k-4,x+16*k+4,16)],None,.55,20)
        plate('fff3df',[(151+12*k,215),(151+30*k,236),(151+57*k,202),(151+32*k,202)],44,5)
        box('dbcbbc',x,282,42,12,10,4)
        box(gold,x,282,46,6,3,3)
        box(ink,x,307,39,16,5,3)
        for j in range(3):
            box(gold,x+10*j-10,307,41,4,4,3)
        part('Arm'+side)
        x=155+k*71
        rod('ecdfd6',(x-22*k,227,0),(x,261,9),15,18)
        rod(shell,(x-5*k,251,6),(x+2*k,271,12),24)
        rod('909eb9',(x-4*k,254,7),(x,267,11),24.4)
        ball('252941',x,284,16,18,18,20,None,.81,n=16)
        ball('303449',x-k*14,283,30,8,10,7,n=12)
        part('Leg'+side)
        b=147+k*32
        box('282b42',b,307,0,19,22,22)
        box('494e6a',b,322,0,24,6,25)
        ball('24263c',b+3*k,337,6,23,11,31,p=.61,n=20)
        box('141830',b+3*k,347,6,23,3,31)
        part('Weapon' if k>0 else 'WeaponL')
        if k>0:
            box(ink,x,285,57,41,41,69)
            box(gold,x,285,111,43,43,9)
            box('103355',x,285,129,41,41,9)
            for i in [-1,0,1]:
                for j in [-1,0,1]:
                    box(cyan,x+i*22,285+j*22,139,7,7,3)
        else:
            box('09699a',x,285,56,47,45,8)
            for i in [-1,0,1]:
                box(cyan,x,285+i*25,64,39,3,3)
                box(cyan,x+i*25,285,64,3,39,3)
    part('Cube')
    for i in [-1,1]:
        for j in [-1,1]:
            rod(white,(32+i*18,221+j*18,-18),(32+i*18,221+j*18,18),2,n=6)
            rod(white,(32+i*18,203,j*18),(32+i*18,239,j*18),2,n=6)
            rod(white,(14,221+i*18,j*18),(50,221+i*18,j*18),2,n=6)
    box(cyan,32,221,0,17,17,17)


def pink():
    blush='ffafbb'
    rose='ee889f'
    cotton='ffcbda'
    part('Head')
    ball(blush,129,147,0,100,64,75,None,.79,40)
    ball('ffdfd9',130,167,41,65,35,42,p=.82,n=36)
    part('Face')
    for x in [99,160]:
        iris(x,170,78,17,17,'468dc9')
        ball('e79caa',x-2,186,77,10,4,3,n=16)
    plate('873650',[(119,181),(130,184),(142,180),(140,190),(133,196),(124,192)],83,2.4)
    ball('f28d9d',131,190,87,7,3,2,n=12)
    for x in [121,140]:
        plate(white,[(x-3,181),(x+3,181),(x,187)],86,1.6)
    part('Head')
    for x in [108,131,153]:
        loft(blush,[(121,x-15,x+15,8,66),(139,x-17,x+15,11,69),(150,x-11,x+8,8,77),
            (161,x-8,x-2,3,81)],n=16)
    for k in [-1,1]:
        x=129+94*k
        loft(cotton,[(27,x-4,x+4,4),(31,x-11*k-15,x-11*k+15,11),
            (49,x-24*k-29,x-24*k+29,19),(74,x-33*k-34,x-33*k+34,22),
            (93,x-40*k-23,x-40*k+23,17)],cut(29,229,26,92,3),n=24)
        # Side fringe and pointed locks
        loft(blush,[(130,x-40*k-17,x-40*k+17,11,57),(153,x-31*k-23,x-31*k+23,23,54),
            (180,x-33*k-18,x-33*k+18,19,58),(212,x-38*k-12,x-38*k+12,13,55),
            (228,x-43*k-9,x-43*k+9,10,55),(239,x-55*k-2,x-55*k+2,3,51)],
            None,n=24)
        loft(blush,[(123,x-16*k-17,x-16*k+17,7),(140,x-3*k-20,x-3*k+20,12),
            (145,x+2*k-22,x+2*k+22,9),(153,x-6*k-7,x-6*k+7,7)],n=16)
    # Knit hat, tiny sleeping pet and two thought bubbles
    loft('fffdfb',[(37,119,137,15),(45,84,175,40),(60,60,198,63),
        (81,40,216,76),(100,25,226,85),(114,22,229,88),(124,28,221,86),
        (130,56,196,72),(133,81,148,48)],None,n=40)
    ball('e2dff0',127,45,47,35,12,31,n=24)
    ball(white,127,32,46,34,23,29,p=.86)
    part('Face')
    for x in [116,143]:
        ball(ink,x,30,73,3.4,4.5,2.7,n=12)
    part('Head')
    ball(white,162,46,46,10,7,9,n=16)
    for x,y,r in [(187,129,7),(171,136,5)]:
        ball(white,x,y,78,r,r,r,n=12)
    part('Body')
    ball(blush,128,175,-36,95,88,53)
    ball(blush,128,250,-43,93,62,33)
    for k in [-1,1]:
        x=129+k*86
        loft(blush,[(135,x-23*k-20,x-23*k+20,32,-32),(173,x-15*k-26,x-15*k+26,37,-35),
            (210,x-11*k-22,x-11*k+22,34,-30),(248,x-27,x+27,29,-21),
            (270,x-30,x+30,29,-18),(286,x-7*k-25,x-7*k+25,24,-18),
            (300,x-21*k-18,x-21*k+18,18,-17),(308,x-40*k-3,x-40*k+3,4,-17)],n=24)
        loft(blush,[(250,x-13,x+13,13,-20),(277,x+19*k-10,x+19*k+10,11,-17),
            (298,x+22*k-1,x+22*k+1,2,-17)],n=16)
    loft(cotton,[(190,100,159,29),(210,90,169,38),(230,95,165,36),
        (260,91,170,39),(273,89,172,42),(281,91,170,40)],cut(98,163,211,273,24))
    loft(rose,[(276,94,168,38),(290,86,175,44),(298,90,170,43)],cut(88,173,281,297,16))
    for k,side in [(-1,'L'),(1,'R')]:
        part('Arm'+side)
        x=130+k*51
        loft(cotton,[(211,x-20*k-7,x-20*k+7,8),(225,x-14*k-11,x-14*k+11,11),
            (249,x-4*k-12,x-4*k+12,13,4),(265,x-15,x+15,16,8),
            (279,x-2*k-12,x-2*k+12,14,12)],None,n=20)
        rod(rose,(x,271,8),(x,277,11),14)
        ball(skin,x,283,13,10,9,11,n=16)
        part('Leg'+side)
        b=130+k*29
        rod(skin,(b-5*k,291,0),(b,324,0),14,13)
        rod(white,(b,321,0),(b+2*k,342,0),14)
        ball('ff739d',b+2*k,342,6,17,9,21,None,.61,n=20)
        ball('ffbecf',b+2*k,341,25,10,4,3,n=12)
        rod(ink,(b,320,0),(b,323,0),14)
    part('BackFork')
    fork((46,318,-94),(244,181,-94))
    part('WeaponL')
    fork((79,283,-41),(79,283,143))
    part('Weapon')
    rod('d55891',(181,283,-20),(181,283,143),10)
    box('e0e4f9',181,283,135,62,44,38)
    for k in [-1,1]:
        box(gold,181+k*58,283,135,9,48,41)
    ball('6edcff',181,283,174,18,18,6,n=16)


def fork(a,b):
    u=(Vector(b)-Vector(a)).normalized()
    w=Vector((-u.y,u.x,0)) if u.z==0 else Vector((1,0,0))
    a,b=Vector(a),Vector(b)
    rod('ebb64c',a,b,4)
    rod(gold,a,a-22*u,6,.7)
    if u.z==0:
        # The three arrowheads and kinked crossbar are traced separately.
        for x,y,dx,dy in [(239,153,270,126),(244,181,300,126),(269,190,300,154)]:
            base=Vector((x,y,b.z))
            tip=Vector((dx,dy,b.z))
            shaft=(tip-base).normalized()
            rod(gold,base,tip-shaft*16,3.6)
            rod('ffe481',tip-shaft*17,tip,6.5,.5)
            if base!=b:
                rod(gold,b,base,3.5)
        ball('fff1b7',*b,7,7,7,n=12)
        return
    rod(gold,b-w*21,b+w*21,4)
    ball('fff1b7',*b,8,8,8,n=12)
    for i in [-1,0,1]:
        p=b+w*i*21
        q=p+u*(55-20*abs(i))
        rod(gold,p,q,3.4)
        rod('ffe481',q,q+u*19,7,.4)


def flash():
    red='dd4644'
    part('Head')
    ball(red,111,136,0,57,61,55,p=.91,n=48)
    part('Face')
    for x,w,d in [(76,16,44),(116,23,52)]:
        ball(ink,x,138,d,w+2,23,8,n=24)
        ball(white,x,138,d+6,w,20,6,n=24)
        eye_x=x+(8 if x<100 else -6)
        ball(ink,eye_x,144,d+12,4.2,6.8,2.6,n=16)
    ball('ffe3cf',103,169,44,32,17,10,n=24)
    plate(ink,[(80,165),(96,169),(125,160),(122,174),(114,181),(98,184),(87,177)],55,2.3)
    plate(white,[(84,166),(96,170),(122,163),(117,169),(100,174),(89,172)],58,1.9)
    ball('ed7c8b',106,178,58,9,3,1.9,n=16)
    part('Head')
    plate(ink,[(85,185),(99,190),(119,186),(99,214),(96,205),(92,210)],46,5)
    for k in [-1,1]:
        x=112+k*54
        ball('e5e8f2',x,140,0,12,23,21,None,.68,24)
        ball(white,x+5*k,140,0,7,19,17,p=.64,n=16)
    ball('b9262b',150,107,-33,23,21,28,n=20)
    for y in [118,142]:
        rod('aa2028',(159,103,-35),(194,y,-63),11,5)
    crest=[(139,7),(100,21),(81,66),(106,64),(98,97),(147,49),(126,45)]
    plate(ink,crest,36,6)
    plate(gold,[(115+(x-115)*.91,49+(y-49)*.91) for x,y in crest],36,7)
    part('Body')
    # Wind-swept mantle, folded hem, collar and chest badge
    loft('f7f6ff',[(187,87,142,10,-26),(202,60,169,16,-28),(229,42,188,17,-33),
        (256,24,205,18,-40),(278,12,217,17,-48),(291,9,223,15,-53),
        (296,48,189,13,-53),(301,63,177,11,-51),(305,101,153,6,-49)],p=.72)
    for k in [-1,1]:
        rod('d2d6e7',(111+38*k,201,-39),(111+54*k,299,-59),5,9)
    loft(red,[(180,85,136,25),(200,67,155,42),(222,67,154,42),
        (243,71,150,38),(273,71,150,36),(286,80,141,29)],None)
    ball(white,115,199,0,52,12,42,None,.72)
    plate('eeedfb',[(73,195),(97,216),(140,195),(147,199),(97,226),(69,199)],42,3)
    plate('fff4dc',[(84,215),(120,209),(129,224),(98,258),(82,236)],
          42,3)
    plate(gold,[(100,212),(89,231),(100,231),(94,248),(119,222),(108,222),(111,212)],46,2)
    for k,side in [(-1,'L'),(1,'R')]:
        part('Arm'+side)
        x=113+k*65
        rod(red,(x-23*k,213,0),(x,253,6),15,16)
        rod(white,(x-6*k,245,6),(x,256,9),18)
        ball('fbfaff',x,267,11,17,17,18,None,.76,n=20)
        ball(white,x-11*k,268,24,7,8,7,n=12)
        part('Leg'+side)
        b=111+k*26
        rod(red,(b-7*k,265,0),(b,316,0),19,17)
        rod(white,(b,313,0),(b+3*k,339,0),18,19)
        ball('faf9ff',b+10*k,341 if k>0 else 339,7,25,10 if k<0 else 12,33,p=.71)
    part('Weapon')
    ball('fff8d4',178,268,46,14,14,14,n=16)
    rod(gold,(178,268,56),(160,268,93),7,3)
    rod('fffa8a',(160,268,93),(182,268,85),4)
    rod(gold,(182,268,85),(167,268,135),6,.5)


generators={0:dragon,17:fox,18:robot,19:pink,20:flash}
for args in [(0,121,350),(17,91,351),(18,150,350),(19,130,351),(20,111,353)]:
    build(*args)
