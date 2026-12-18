"""Blender --background --factory-startup --python build.py -- [block|forms|final]"""
import bpy,bmesh,sys,math
from pathlib import Path
from mathutils import Vector,Matrix
from math import sin,cos,pi,copysign,sqrt
P=Path(__file__).resolve().parent
stage=sys.argv[-1]
block=stage=='block'
out=P/stage
out.mkdir(exist_ok=True)
ink='121e3e'; gold='ffb322'; pearl='fff7e8'; skin='ffd6ae'; coffee='60281a'
def rgb(h):
 return tuple(((k/255+.055)/1.055)**2.4 if k>10 else k/3294.6 for k in bytes.fromhex(h))+(1,)
def power(a,e):
 return copysign(abs(a)**e,a)
def obj(c,vs,fs,smooth=True):
 me=bpy.data.meshes.new('Detail')
 me.from_pydata(vs,[],fs)
 bm=bmesh.new();bm.from_mesh(me)
 bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free()
 for f in me.polygons:f.use_smooth=smooth
 col=me.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
 col.data.foreach_set("color",list(rgb(c))*len(vs))
 ob=bpy.data.objects.new('Detail',me)
 bpy.context.collection.objects.link(ob);parts.setdefault(group,[]).append(ob)
 return ob
def grid(c,rows,smooth=True,loop=False):
 n=len(rows[0]); k=len(rows)
 fs=[(i*n+j,i*n+(j+1)%n,(i+1)%k*n+(j+1)%n,(i+1)%k*n+j) for i in range(k if loop else k-1) for j in range(n)]
 if not loop:fs+=[list(range(n))[::-1],list(range((k-1)*n,k*n))]
 return obj(c,[v for row in rows for v in row],fs,smooth)
def ring(x,y,z,a,b,n,e):
 return [(x+a*power(sin(2*pi*j/n),e),y-b*power(cos(2*pi*j/n),e),z) for j in range(n)]
def loft(c,sections,e=.8,n=20,smooth=True):
 return grid(c,[ring(x,y,z,a,b,n,e) for x,y,z,a,b in sections],smooth)
def pod(c,x,y,z,a,b,h,e=.88,n=16,k=8):
 rows=[]
 for i in range(k+1):
  t=(i/k-.5)*3.02; r=power(cos(t),e)
  rows.append((x,y,z+h*power(sin(t),e),a*r,b*r))
 return loft(c,rows,e,n)
def trim(c,x,y,z,a,b,r,n=28,e=.9):
 return grid(c,[ring(x,y,z+r*sin(i*pi/4),a+r*cos(i*pi/4),b+r*cos(i*pi/4),n,e) for i in range(8)],loop=True)
def tube(c,path,n=10,thin=1):
 rows=[]; normal=Vector((0,1,0))
 for i,(x,y,z,r) in enumerate(path):
  tangent=(Vector(path[min(i+1,len(path)-1)][:3])-Vector(path[max(i-1,0)][:3])).normalized()
  side=tangent.cross(normal).normalized();normal=side.cross(tangent).normalized()
  rows.append([Vector((x,y,z))+r*(normal*cos(j*2*pi/n)*thin+side*sin(j*2*pi/n)) for j in range(n)])
 return grid(c,rows)
def flag(c,poly,y,d=1,bev=.25,smooth=False):
 # Closed swept panels. Front may follow the curvature of a face.
 def pos(x,z): return y(x,z) if callable(y) else y
 n=len(poly); vs=[(x,pos(x,z)+offset,z) for offset in (0,d) for x,z in poly]
 ob=obj(c,vs,[list(range(n)),list(range(n,n*2))[::-1]]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],smooth)
 if bev:
  mod=ob.modifiers.new('edge roll','BEVEL'); mod.width=bev;mod.segments=2;mod.harden_normals=True
 return ob
def star(x,y,z,r,c):
 flag(c,[(x+sin(i*pi/4)*r*(.34 if i%2 else 1),z+cos(i*pi/4)*r*(.34 if i%2 else 1)) for i in range(8)],y,1,.16)
def cloth(c,z0,z1,rx,ry,dip=0):
 rows=[]
 for w,z in [(.94,z0+.3),(1,z0),(1.01,z0+1),(1,z1-.6),(.98,z1),(.89,z1-.35)]:
  rows.append([(x,y,t-dip*max(0,-y/ry)**2*(1-abs(x)/rx)) for x,y,t in ring(0,0,z,rx*w,ry*w,32,.8)])
 return grid(c,rows)
def body(i):
 global group
 color,shade,accent,glove=[('c72b48','752044','79f4ff','82eeff'),('85bfdd','37648d','d9f7ff',skin),('344c80','1c2e5b','7795c4',skin),('a13035','662032','ffb529','ffb52c')][i-8]
 group='Body'
 # The torso is tailored individually at the waist, yoke and seam.
 waist,shoulder,depth=[(12,14,11),(14,15,12),(15,16,12),(13,14,10)][i-8]
 loft(shade,[(0,0,6,8,6),(0,0,9,14,9),(0,1,15,13,9),(0,1,17,10,8)])
 loft(color,[(0,0,9,waist-3,depth-2),(0,0,10,waist,depth),(0,0,13,waist+1,depth+1),(0,0,18,waist,depth),(0,0,25,shoulder,depth),(0,0,29,shoulder-1,depth-1),(0,0,33,8,7)],.66)
 # Cut each scarf from its original profile. The two hanging panels are folded in depth.
 for sign in (-1,1):
   tail=[(4,32),(20,34),(27,25),(33,9),(21,11),(15,6),(5,13)] if i==8 else [(4,34),(17,35),(25,33),(35,30),(27,24),(35,17),(21,18),(9,21)]
   pts=[(sign*x,z) for x,z in tail]
   if sign==1 and i!=8:continue
   flag(shade,pts,lambda x,z:9+(30-z)*.42,3,1)
   tube(color,[(sign*12,10,28,1),(sign*22,15,23,1.5),(sign*29,19,14,.15)] if i==8 else [(sign*10,10,30,1),(sign*19,12,29,1.4),(sign*28,13,29,.2)])
 if i in (8,11):
  cloth(ink,11.4,17,waist+1.4,depth+1.6)
  pod(gold,1,-depth-2,14.3,3.3,1,1.9,.45,12,5)
  flag(ink,[(-15,31),(0,18),(15,31)],-depth-1,4)
  flag(pearl if i==8 else 'e33d44',[(-14,31),(0,20),(14,31)],-depth-1.5,3)
  pod(ink,1,-depth-2,22,3.6,2,3.6)
  pod(accent,1,-depth-3,22,2.7,1.6,2.7)
  star(1,-depth-4.65,22,1.7,pearl)
 elif i==9:
  for x in range(-10,11,5):
   y=-12.45*(1-(abs(x)/15)**3)**.33
   tube('b6e4f7',[(x,y+.7,10,.5),(x,y-1,13,.82),(x,y,20,.9),(x,y,29,.65)],8)
  pod(pearl,1,-13.5,18.7,1.65,1,2.6)
  cloth(shade,26,31,15,12.4,2)
 else:
  cloth(shade,22,31,17,13)
  for a in range(20):
   x,y,_=ring(0,0,0,16.8,13.1,20,.8)[a]
   tube(accent,[(x,y,23,.6),(x,y,29,1)],6)
  trim('516592',0,0,22,16,12.6,1)
 for s in [-1,1]:
  group='Leg'+('R' if s>0 else 'L')
  x=s*9
  loft(ink,[(x,-2,0,5.2,8),(x,-2,.5,7.6,10),(x,-2,2,8,10.6),(x,-2,4,8,10),(x,0,8,7.3,7.6),(x,0,13,6,6)],.69,16)
  loft(shade,[(x,-2,2,7.9,10.7),(x,-2,4,8.2,11),(x,-2,6,7.9,10),(x,0,8,7,7),(x,0,11,6.6,7)],.68,16)
  trim(pearl if i==8 else color,x,0,7.4,6.9,7.6,1.4,16)
  flag(pearl if i==8 else accent,[(x-5,4),(x+5,4),(x+4,6),(x-4,6)],-13,3,.42)
  group='Arm'+('R' if s>0 else 'L')
  x=(20 if s>0 else -18)
  loft(color,[(x,-6,14,6,7),(x,-5,18,7,7.4),(x,-4,23,7.3,8),(x*.92,-2,28,6.5,6.6),(x*.8,-1,30,4,4)],.84,16)
  trim(ink,x,-6,18,6.4,6.8,1.3,16)
  trim(pearl if i!=11 else gold,x,-7,16.9,6.4,6.7,1.25,16)
  pod(glove,x+s,-10,13.8,6.8,6.6,5.5,.74)
  pod(glove,x-3.5*s,-15,15.3,2.6,2.8,3)
  if not block:
   for q in [-1,0,1]:pod(glove,x+s+q*2.65,-15.3,13.3,1.7,1.3,2.6,.82,10,5)

def java():
 # Porcelain vessel profile includes the underside, lip, inner wall and liquid.
 loft(pearl,[(0,0,31,14,13),(0,0,32,18,16),(0,0,35,20,18),(0,0,46,22,20),(0,0,60,22.6,20.6),(0,0,63,22.9,21),(0,0,64.2,22,20),(0,0,64,20.4,18.9),(0,0,62,19.7,18.5),(0,0,59,19,18)],.92,40)
 trim(ink,0,0,62,22.45,20.55,.9,40)
 trim(pearl,0,0,63.5,21.3,19.8,1.35,40)
 loft(coffee,[(0,0,60,19.6,18.3),(0,0,62.7,20.25,18.8),(0,0,62.2,17.7,16.4)],.92,36)
 tube(pearl,[(20.7+10.4*sin(j*pi/16),0,49+9.25*cos(j*pi/16),4.05-.5*sin(j*pi/16)) for j in range(17)],12)
 cloth('db3642',33,44,22.9,21,5.8)
 tube('ac2232',[(-20,-11,35,1),(-14,-19,33,1.3),(1,-21.1,28,1.6),(16,-17,33,1),(20,-11,35,.3)])
 for s in [-1,1]:
  flag(ink,[(1+s*u,z) for u,z in [(1.5,48),(17.5,55),(14.5,42.5),(4,40.5)]],lambda x,z:-22+.021*x*x,3,.55)
  flag('ffb015',[(1+s*u,z) for u,z in [(4.7,47),(14.6,52),(12,44),(6.5,43)]],lambda x,z:-22.8+.021*x*x,1.9,.32)
 flag('ffb111',[(-14,62),(3,80),(0,71),(11,72),(3,63)],-4,6,.62)
 flag('ffde47',[(-12,63),(2.3,78),(-2,68)],-4.4,1,.16)
 if not block:
  for j in (0,1):
   tube('d28a50',[(16*sin(t),-15*cos(t),62.75,.54) for t in [.4+j*3+i*.14 for i in range(9)]],6)
  # stitched knot at back
  pod('ec4350',0,21,37,6,4,5,.68)
  for s in (-1,1):flag('ac2232',[(0,37),(12*s,33),(16*s,26),(8*s,29),(5*s,25)],20,4,.7)
def stone():
 # Front ring and lateral fractures share vertices, rear is hand-offset.
 boundary=[(-24,35),(-27,57),(-16,70.5),(5,73.5),(20,63),(26,47),(22,32),(-5,29)]
 rings=[]
 for factor,dz,y in [(.74,-.5,-19),(.99,0,-12),(.95,1,7),(.75,0,16),(.43,1,21)]:
  rings.append([(x*factor,(y+(j%3-1)*1.35 if y>-19 else y),51+(z-51)*factor+dz) for j,(x,z) in enumerate(boundary)])
 ob=grid('9694aa',rings,False)
 attr=ob.data.color_attributes.active_color
 for j,v in enumerate(ob.data.vertices):
  attr.data[j].color=rgb(['9895ab','b8b6c6','777b94','74718a','9599ae'][j//8] if j not in (9,10,11,26) else 'c5c2ce')
 mod=ob.modifiers.new('chip','BEVEL');mod.width=.83;mod.segments=2
 for k,(x,z) in enumerate([(-5,57),(3,56),(9,58),(-5,48),(5,47),(16,48),(2,39),(12,39)]):
  # Basalt vent rings with a dark recessed centre.
  rows=[]
  for r,y in [(3.7,-16),(3.8,-19.14),(3.25,-19.75),(2.65,-19.15)]:
   rows.append([(x+r*sin(j*pi/6),y,z+r*cos(j*pi/6)) for j in range(12)])
  ob=grid(ink,rows)
  for j,v in enumerate(ob.data.color_attributes.active_color.data):
   v.color=rgb(['656680','575970','23314e','0c1732'][j//12])
 if not block:
  flag('bab6cb',[(-14,55),(-8,57),(-11,55)],-19.1,.3,.05)
  for s in [-1,1]:tube('5d6178',[(s*4,21.6,57,.3),(s*8,21,52,.75),(s*5,21.7,48,.2)],6)
def face(i):
 snow=i==8
 hair,shadow,shine=('702c55','481f43','97416d') if snow else ('ce773b','8a4123','f4b67c')
 # Lower face and hair are shaped by different skull and cheek sections.
 jaw=[(0,-5,34,10,11),(0,-4,35,15,15),(0,-3,39,20,17.3),(0,-3,44,21,18),(0,-2,53,20,18.5),(0,0,60,16,16),(0,0,63,11,10)] if snow else [(0,-4,31,8,9),(0,-4,33,15,14),(0,-3,37,19,17),(0,-3,42,21,18),(0,-3,51,20.6,17.4),(0,0,61,18,15),(0,1,64,12,11)]
 loft(skin,jaw,.7 if snow else .82,32)
 loft(shadow,[(0,5,29 if snow else 32,13,10),(0,5,36,23,14),(0,4,49,26,18),(0,2,58,24,18),(0,1,64,17,16),(0,1,67,11,10)],.79)
 loft(hair,[(0,5,41,22,14),(0,4,51,26,19),(0,1,57,26,21),(0,1,62,24,20),(0,1,67 if snow else 69,17,15),(-3,1,68 if snow else 71,10,8)],.8,28)
 for s in [-1,1]:
  # Sculpted swept temple locks taper into pointed tips.
  tube(hair,[(s*15,0,59,7),(s*19,-6,57,8),(s*22,-8,52,6),(s*23,-10,45,4.8),(s*22,-11,38,3.6),(s*22,-13,31 if snow else 35,.55)],12,1.4)
  if snow:
   tube(hair,[(s*16,7,50,7),(s*18,8,34,8),(s*22,8,25,6),(s*27,6,19,.4)],12)
  for j in range(3):
   a=.2+j*.45
   tube(hair,[(s*13*sin(a),9*cos(a),63,6),(s*19*sin(a),15*cos(a)+3,52,8),(s*20*sin(a),15*cos(a)+3,40,6),(s*19*sin(a),14*cos(a)+4,28+j*2 if snow else 32+j,.5)])
  x=s*9+3; z=45 if snow else 44.5
  y=-21.3+.012*x*x
  pod(ink,x,y,z,3.65 if snow else 3.95,1.68,6.1 if snow else 5.65,.91)
  pod('77f6ff' if snow else '47689a',x+.4,y-1.15,z-.8,2.14 if snow else 2.25,1.2,3.4 if snow else 3.05)
  pod(pearl,x-.65,y-2,z+2.28,1.15,.67,1.42,n=10,k=6)
  pod('ff9087',s*15.1+1,-18.1 if snow else -17.7,40.1,3.35,1.45,1.65)
  if snow:
   tube(ink,[(x+3*s,y,47,.8),(x+4.7*s,y,49,.22)],8)
  else:
   tube('84391f',[(2+6*s,-22,49.7,1.25),(2+10*s,-21,51,1.7),(2+15*s,-18.5,53,.82)],9)
 # Hair panels flow along the forehead, separate undercuts keep the fringe legible.
 for j,(x,z,tip,low,w) in enumerate([(-11,60,-17,48,8),(-1,61,-13,47 if snow else 48,9),(10,62,2,49,8),(15,61,20,51,6)]):
  tube(hair,[(x, -10,z+1,w*.6),(x,-15,z,w),(x*.55+tip*.45,-18,z-4,w*.76),(tip*.8+x*.2,-20+(tip**2)*.009,low+3,w*.38),(tip,-21+(tip**2)*.009,low,.28)],12,.63)
 if snow:
  loft('c62943',[(0,0,59,26,22),(1,0,65,24,21),(4,1,69,20.5,18),(9,1,73,13,12),(11,1,74.4,7,5)],.84,32)
  tube('c62943',[(12,1,68,5),(19,-2,67,5.3),(24,-5,66,4),(26,-8,62,2)])
  cloth(pearl,58,65.5,26,23)
  pod(pearl,26,-11,62,6.6,6.6,6.6)
  star(-12,-22.6,61.7,5.2,'73faff')
  star(-12,-23,61.7,2,pearl)
 else:
  tube(hair,[(-17,-16,42,1.3),(-13,-18,36,2),(-5,-18.6,32,2.2),(7,-18.7,32,2.25),(14,-17,35,2.1),(20,-13,41,1.45)],10)
  tube('923f36',[(-1,-21,38,.73),(3,-21.5,39,.94),(10,-20,38,.83)])
  tube(shine,[(-16,-16,59,.38),(-12,-19.4,62,1.02),(-7,-19.25,63,.48)],8)
def build(i):
 global group,parts
 bpy.ops.wm.read_factory_settings(use_empty=True)
 parts={}
 body(i)
 group='Head'
 if i==11:java()
 elif i==9:stone()
 else:face(i)
 if i==11:
  for ob in parts['Head']:
   for v in ob.data.vertices:
    x,y,z=v.co
    v.co.z+=max(0,min(1,(z-52)/9))*.245*y
    v.co.x*=.996
    if z>68: v.co.z-=.135*(z-68)
 if i==9:
  for ob in parts['Head']:
   for v in ob.data.vertices:
    v.co.x*=1.025
    v.co.z=50+(v.co.z-51)*1.048
 group='Weapon'
 tools(i)
 for g,objects in parts.items():
  if g.startswith('Arm') or g=='Body':
   for ob in objects:
    for v in ob.data.vertices:
     v.co.x*=1.04 if i!=8 else 1.01
     v.co.z=20+(v.co.z-20)*1.08
  if g=='Head' and i in (8,10):
   for ob in objects:
    for v in ob.data.vertices:
     x,y,z=v.co
     v.co.x*=.959 if i==8 else .946
     if i==8 and z>65 and x<0:v.co.z-=min(1,(z-65)/3)*max(0,-x-4)*.115
     if i==10 and z>57:v.co.z-=min(1,(z-57)/8)*(.65+.055*x)
  if g.startswith('Arm'):
   for ob in objects:
    for v in ob.data.vertices:
     v.co.x*=.941
     v.co.z+=1.8
  if g=='Weapon' and i==8:
   for ob in objects:
    for v in ob.data.vertices:v.co.z-=1.
  if g=='Weapon' and i==11:
   for ob in objects:
    for v in ob.data.vertices:
     v.co.z+=.45+.31*(v.co.y+17)*min(1,max(0,(v.co.z-8)/8))-.09*(v.co.x-28)
     v.co.x+=.9

def tools(i):
 if i==11:
  loft(pearl,[(28,-17,6,5,5),(28,-17,7,7,7),(28,-17,19,8,8),(28,-17,20,7,7),(28,-17,17,6,6)],.97,24)
  trim(pearl,28,-17,19.6,7.4,7.4,.79)
  pod(coffee,28,-17,19.6,6.8,6.8,.45)
  tube(pearl,[(34+6*sin(j*pi/12),-17,13+5.5*cos(j*pi/12),1.32) for j in range(13)])
  flag(gold,[(23,19),(31,29),(29,24),(34,25),(28,19)],-19,3)
 if i==9:
  def page(w,h,y,d,c,dx=0):
   flag(c,[(x+dx,z) for x,z in [(-w,-h),(w,-h),(w,h),(-w,h)]],y,d,.7)
  page(10,13,-1,7,'236783')
  page(9.6,12.4,-3.5,8.5,pearl)
  page(10.2,13.2,-4.6,1.5,'287483')
  page(6,11.7,-5,.5,'fff2bc')
  pod('154768',-9,0,0,2,5.1,13.1,.45)
  if not block:
   font=bpy.data.fonts.load('C:/Windows/Fonts/msyhbd.ttc')
   for j,ch in enumerate('讲界史'):
    cu=bpy.data.curves.new(ch,'FONT');cu.body=ch;cu.font=font;cu.align_x='CENTER';cu.align_y='CENTER';cu.size=6.8;cu.extrude=.2;cu.resolution_u=2
    o=bpy.data.objects.new('letters',cu);bpy.context.collection.objects.link(o)
    o.location=(0,-5.3,7-j*7);o.rotation_euler[0]=pi/2
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False)
    col=o.data.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
    col.data.foreach_set('color',list(rgb(ink))*len(col.data));parts[group].append(o)
  for o in parts[group]:
   o.matrix_world=Matrix.Translation((26.3,-18,15.75))@Matrix.Rotation(.32,4,'Y')@o.matrix_world
 if i==10:
  for w,y,c in [(7.8,-20,ink),(5.85,-21,'a9ed4a')]:
   flag(c,[(31+x+.12*z,18+z-.12*x) for x,z in [(-w,-w-1),(w,-w-1),(w,w+1),(-w,w+1)]],y,6,1.4)
  star(31,-21.5,18,5.5,pearl)
 if i==8:
  pod(ink,29,-16,15,4.2,4.5,7,.52)
  pod('ca2947',34,-19,15,15,6,6.8,.4,16,7)
  tube(ink,[(41,-19,15,4.3),(56,-19,15,4.3)])
  for s in (-1,1):
   flag('7dfaff',[(34,15),(38,18),(53,18),(53,13),(38,13)],-19+s*5.6,1.6)
  star(34,-26,15,5.25,pearl)
  tube(pearl,[(52,-19,15,6),(53,-19,15,7),(57,-19,15,7),(58,-19,15,6)],16)
  tube(ink,[(57,-19,15,4.7),(58.5,-19,15,4.7)],16)
  tube('78faff',[(58,-19,15,3),(59,-19,15,3)],16)
  pod(ink,34,-19,24,8,4,3.4,.54)
  pod('78faff',41,-22,24,2.2,3,2.25)
def finish(i):
 dg=bpy.context.evaluated_depsgraph_get()
 mat=bpy.data.materials.new('Palette');mat.use_nodes=True
 nt=mat.node_tree
 v=nt.nodes.new('ShaderNodeVertexColor');v.layer_name='Color'
 nt.links.new(v.outputs[0],nt.nodes.get('Principled BSDF').inputs['Base Color'])
 for g,obs in parts.items():
  for o in obs:
   if o.modifiers:
    o.data=bpy.data.meshes.new_from_object(o.evaluated_get(dg));o.modifiers.clear()
   o.select_set(True)
  bpy.context.view_layer.objects.active=obs[0]
  bpy.ops.object.join()
  ob=bpy.context.object;ob.name=ob.data.name=g
  ob.data.materials.clear();ob.data.materials.append(mat)
  ob.data.color_attributes.active_color_index=0
  bpy.ops.object.select_all(action='DESELECT')
 sc=bpy.context.scene
 sc.render.engine='BLENDER_WORKBENCH'
 sh=sc.display.shading
 sh.color_type='VERTEX';sh.light='FLAT';sh.show_object_outline=True;sh.object_outline_color=(.006,.015,.049)
 sh.show_cavity=False;sh.cavity_type='WORLD'
 sc.view_settings.view_transform='Standard'
 sc.render.film_transparent=True
 sc.render.resolution_x=480;sc.render.resolution_y=330;sc.render.resolution_percentage=100
 sc.render.image_settings.color_mode='RGBA'
 if stage=='final':
  bpy.ops.export_scene.gltf(filepath=str(P.parent/'export'/f'{i:02}.glb'),export_format='GLB',export_animations=False,export_vertex_color='ACTIVE',export_yup=True)
 cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'))
 sc.collection.objects.link(cam);sc.camera=cam
 cam.data.type='ORTHO';cam.data.ortho_scale=160
 for az,el,tag in [(0,0,'front'),(45,0,'angle'),(90,0,'side'),(180,0,'back'),(0,53.47,'play')]:
  a,e=map(math.radians,(az,el))
  d=Vector((sin(a)*cos(e),-cos(a)*cos(e),sin(e)))
  cam.location=Vector((0,0,45))+d*300
  cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
  sc.render.filepath=str(out/f'{i:02}_{tag}.png')
  bpy.ops.render.render(write_still=True)
 if stage=='final':
  bpy.context.preferences.filepaths.save_version=0
  bpy.ops.wm.save_as_mainfile(filepath=str(P/f'{i:02}.blend'))
for i in [11,8,9,10]:
 build(i);finish(i)
