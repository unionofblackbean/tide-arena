extends Node3D
## Static courtyard construction. Rectangles in core.gd remain the gameplay footprints.

const Core=preload("res://core.gd")
const SURFACE=preload("res://terrain/surface.gdshader")
const GRASS_SHADER=preload("res://terrain/grass.gdshader")
const SHADOW_SHADER=preload("res://terrain/shadow.gdshader")
const PAVING=preload("res://terrain/paving.png")
const STONE=preload("res://terrain/stone.png")
const SOIL=preload("res://terrain/forest_floor.png")
const CANOPY=preload("res://terrain/canopy.png")
const BARK=preload("res://terrain/bark.png")
const STONE_CAP=["c9cce4","c4c8da","cbd2e4","b9c1d8","d2cbdb"]
const STONE_FACE=["b0bfd4","a8b9d0","c2c9db","a6b7cb","bcc6d8"]
const GRASS_TINT=["61b992","73c69f","78cbb2","54ae91","92c99f","a3c57e"]
const CROWN_COLORS=["5d918d","6ca586","7ca487","5a9085","a0a777","629a9a","517d7c"]
const FOREST_LEVEL=-27.
const WORLD_CENTER=Vector3(800,0,800)

var rng=RandomNumberGenerator.new()
var geometry={}
var materials={}
var instances={}
var lawn:ShaderMaterial

func build():
	rng.seed=291
	geometry.plane=PlaneMesh.new()
	geometry.plane.size=Vector2.ONE
	geometry.stone=stone_mesh()
	var disc=CylinderMesh.new()
	disc.height=1.
	disc.radial_segments=32
	geometry.disc=disc
	geometry.crown=canopy_mesh()
	geometry.grass=tuft_mesh()
	var stem=CylinderMesh.new()
	stem.height=1.
	stem.radial_segments=8
	stem.rings=1
	stem.top_radius=.30
	stem.bottom_radius=.5
	geometry.branch=stem
	materials.paving=textured(PAVING,Vector3(470,1,470),true,1.04)
	materials.stone=textured(STONE,Vector3(112,78,112),false,1.06)
	materials.soil=textured(SOIL,Vector3(238,1,238),true,1.11)
	materials.meadow=textured(SOIL,Vector3(167,1,167),true,1.16)
	materials.meadow.set_shader_parameter("meadow",true)
	materials.meadow.set_shader_parameter("paving_map",PAVING)
	materials.leaves=textured(CANOPY,Vector3(73,85,73),false,1.1)
	materials.bark=textured(BARK,Vector3(29,185,29),false,1.17)
	materials.shadow=ShaderMaterial.new()
	materials.shadow.shader=SHADOW_SHADER
	lawn=ShaderMaterial.new()
	lawn.shader=GRASS_SHADER
	materials.grass=lawn
	add_plane("soil",WORLD_CENTER+Vector3.UP*(FOREST_LEVEL-2.),Vector2.ONE*4600.,"63907d")
	add_plane("soil",WORLD_CENTER+Vector3.UP*FOREST_LEVEL,Vector2.ONE*2450.,"aec0a1")
	add_part("stone","stone",WORLD_CENTER+Vector3(0,-22,0),Vector3(1618,42,1618),"7d939a")
	add_plane("paving",WORLD_CENTER,Core.SIZE,"f1f2ef")
	build_compass()
	for i in Core.SPAWN.size():
		var tint="bac4ba" if i%2==0 else "cdc4ac"
		add_part("disc","stone",point(Core.SPAWN[i],.27),Vector3(125.,.5,125.),tint)
	for i in Core.WALLS.size(): build_wall(Core.WALLS[i],i)
	for i in Core.GRASS.size(): build_meadow(Core.GRASS[i],i)
	build_forest()
	upload()

func set_actor_positions(positions):
	lawn.set_shader_parameter("actors",positions)

func textured(texture,period,flat,brightness):
	var material=ShaderMaterial.new()
	material.shader=SURFACE
	material.set_shader_parameter("surface_map",texture)
	material.set_shader_parameter("period",period)
	material.set_shader_parameter("horizontal",flat)
	material.set_shader_parameter("brightness",brightness)
	return material

func point(p,y):
	return Vector3(p.x,y,p.y)

func add_instance(shape,material,transform,tint):
	var key=shape+"_"+material
	if not instances.has(key): instances[key]=[shape,material,[],[]]
	instances[key][2].append(transform)
	instances[key][3].append(Color(tint))

func add_part(shape,material,p,size,tint,yaw=0.):
	var transform=Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p)
	add_instance(shape,material,transform,tint)

func add_plane(material,p,size,tint,yaw=0.):
	add_part("plane",material,p,Vector3(size.x,1.,size.y),tint,yaw)

func upload():
	for bin in instances.values():
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=geometry[bin[0]]
		batch.instance_count=bin[2].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,bin[2][i])
			batch.set_instance_color(i,bin[3][i])
		var node=MultiMeshInstance3D.new()
		node.name=bin[0]+"_"+bin[1]
		node.multimesh=batch
		node.material_override=materials[bin[1]]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	instances.clear()

func build_compass():
	# Low-contrast inlaid stone gives the central junction a readable landmark.
	var mid=Vector2(800,800)
	for radius in [101.,119.]:
		for j in 40:
			var angle=float(j)*TAU/40.
			var p=mid+Vector2.RIGHT.rotated(angle)*radius
			add_part("plane","stone",point(p,.48),Vector3(3.2,1.,radius*TAU/40.+.5),
				"7f9996" if radius<110. else "b4bcb1",-angle)
	for i in 8:
		var angle=i*PI/4.
		var length=44. if i%2==0 else 30.
		var p=mid+Vector2.RIGHT.rotated(angle)*(86.-length*.23)
		var tint="b6b999" if i%2==0 else "8ea39e"
		add_part("plane","stone",point(p,.53),Vector3(length,1.,4.),tint,-angle)
		var tip=mid+Vector2.RIGHT.rotated(angle)*92.
		add_part("plane","stone",point(tip,.54),Vector3(11.,1.,11.),tint,PI/4.-angle)
	for i in 4:
		var angle=i*PI/2.
		var p=mid+Vector2.RIGHT.rotated(angle)*48.
		add_part("plane","stone",point(p,.5),Vector3(44.,1.,2.),"adbeae",-angle)
		add_part("plane","stone",point(p,.51),Vector3(22.,1.,3.),"aab6a4",PI*.25-angle)

func build_wall(rect,index,outer=false):
	var horizontal=rect.size.x>=rect.size.y
	var axis=Vector2.RIGHT if horizontal else Vector2.DOWN
	var center=rect.get_center()
	var length=rect.size.x if horizontal else rect.size.y
	var depth=rect.size.y if horizontal else rect.size.x
	var height=37. if outer else 54.
	var start=center-axis*length*.5
	var shadow_size=rect.size+Vector2(66,48)
	add_plane("shadow",point(center+Vector2(11,16),.2),shadow_size,"243d40")
	add_part("stone","stone",point(center,3),Vector3(rect.size.x,6.,rect.size.y),"798b8f")
	add_part("stone","stone",point(center,(height-13.)*.5+4.),Vector3(rect.size.x-7.,height-13.,rect.size.y-7.),"6c8184")
	var course_height=(height-16.)/3.
	for row in 3:
		var distance=0.
		while distance<length-.1:
			var nominal=37. if outer else 42.
			if distance==0. and (row+index)%2==1: nominal*=.61
			var width=minf(length-distance,nominal+rng.randf_range(-6.,7.))
			if length-distance-width<11.: width=length-distance
			var p=start+axis*(distance+width*.5)
			var size=Vector3(width-1.5,course_height-.8,depth-3.)
			if not horizontal: size=Vector3(size.z,size.y,size.x)
			var color=STONE_FACE[rng.randi_range(0,STONE_FACE.size()-1)]
			if row==0: color=Color(color).darkened(.11)
			add_part("stone","stone",point(p,6.+course_height*(row+.5)),size,color)
			distance+=width
	var trim_size=Vector3(rect.size.x-1.,3.,rect.size.y-1.)
	add_part("stone","stone",point(center,height-10.),trim_size,"96a2b7")
	var cap_count=maxi(1,roundi(length/(51. if outer else 61.)))
	var span=length/cap_count
	for i in cap_count:
		var p=start+axis*(i+.5)*span
		var size=Vector3(span-1.9,10.,depth-1.)
		if not horizontal: size=Vector3(size.z,size.y,size.x)
		var cap=STONE_CAP[rng.randi_range(0,STONE_CAP.size()-1)]
		add_part("stone","stone",point(p,height-5.),size,cap)
		if (i+index)%3==0:
			var moss=p+axis.orthogonal()*rng.randf_range(-depth*.29,depth*.29)
			for j in range(2,5):
				var m=moss+axis*rng.randf_range(-span*.22,span*.22)+axis.orthogonal()*rng.randf_range(-4.,4.)
				var width=rng.randf_range(6.,13.)
				add_part("crown","leaves",point(m,height-1.15),Vector3(width,3.,width*.76),"a2a47b",rng.randf()*TAU)
		if not outer and (i==0 or i==cap_count-1):
			var dark=Vector3(13.,.8,5.)
			var pale=Vector3(16.,.5,7.)
			var yaw=0. if horizontal else PI*.5
			add_part("stone","stone",point(p,height+.22),pale,"c3cfbf",yaw)
			add_part("stone","stone",point(p,height+.46),dark,"7e9890",yaw)

func build_meadow(rect,index):
	add_plane("meadow",point(rect.get_center(),.35),rect.size,"477b69")
	for x in range(8,int(rect.size.x)-4,15):
		for y in range(8,int(rect.size.y)-4,15):
			var p=rect.position+Vector2(x+rng.randf_range(-3,3),y+rng.randf_range(-3,3))
			var edge=minf(minf(p.x-rect.position.x,rect.end.x-p.x),minf(p.y-rect.position.y,rect.end.y-p.y))
			var h=rng.randf_range(25.,39.)*lerpf(.73,1.,smoothstep(4.,28.,edge))
			var width=rng.randf_range(37.,45.)
			var color=GRASS_TINT[rng.randi_range(0,GRASS_TINT.size()-1)]
			var yaw=rng.randf_range(-.23,.23)
			if (x+3*y+index)%19==0: yaw+=rng.randf_range(-.13,.13)
			var row=(y-8)/15
			var column=(x-8)/15
			if row%2==0 and (column+row/2+index)%2==0:
				add_part("grass","grass",point(p,.52),Vector3(width,h,width),color,yaw)

func build_forest():
	for i in [Rect2(-33,-36,1666,36),Rect2(-33,1600,1666,36),
			  Rect2(-36,0,36,1600),Rect2(1600,0,36,1600)]:
		build_wall(i,2,true)
	for side in 4:
		var angle=side*PI/2.
		for row in 3:
			for i in range(12+row*2):
				var x=-777.-row*102.+i*(142. if row<2 else 137.)+rng.randf_range(-45,45)
				var z=-878.-row*141.+rng.randf_range(-25,17)
				var offset=Vector2(x,z).rotated(angle)
				var p=Vector2(800,800)+offset
				var scale=rng.randf_range(.72,1.28)*(0.78 if row==0 else 1.)
				build_tree(p,scale,(side+i+row)%4==0)
		for i in 23:
			var offset=Vector2(-862.+i*78.+rng.randf_range(-18,18),-897.+rng.randf_range(-96,26)).rotated(angle)
			var p=Vector2(800,800)+offset
			var size=rng.randf_range(17.,44.)
			add_part("crown","stone",point(p,FOREST_LEVEL+size*.11),Vector3(size,size*.44,size*.73),"94a498",rng.randf()*TAU)

func branch(from,to,width,tint):
	var v=to-from
	var basis=Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(width,v.length(),width))
	add_instance("branch","bark",Transform3D(basis,(from+to)*.5),tint)

func build_tree(p,scale,tall):
	var base=point(p,FOREST_LEVEL)
	var height=(192. if tall else 148.)*scale
	var lean=Vector3(rng.randf_range(-19,19),0.,rng.randf_range(-14,14))*scale
	var fork=base+Vector3.UP*height*.48+lean*.45
	var top=base+Vector3.UP*height*.88+lean
	var phase=rng.randf()*TAU
	var tone=CROWN_COLORS[rng.randi_range(0,CROWN_COLORS.size()-1)]
	var shade=Color(tone).darkened(.19)
	add_plane("shadow",base+Vector3(14.,.45,11.)*scale,Vector2(154.,121.)*scale,"162f30",phase)
	branch(base-Vector3.UP*5.,fork,25.*scale,"ddcabe")
	branch(fork,top,17.*scale,"d4c8be")
	for i in 3:
		var d=Vector3(cos(phase+i*TAU/3.),0.,sin(phase+i*TAU/3.))
		branch(base+Vector3.UP*15.*scale,base+d*32.*scale+Vector3.UP*2.,10.*scale,"c9b8ac")
	var span=41. if tall else 53.
	for i in 5:
		var angle=phase+i*TAU/5.
		var d=Vector3(cos(angle),0.,sin(angle))
		var tip=fork+d*rng.randf_range(span*.61,span)*scale+Vector3.UP*height*rng.randf_range(.12,.32)
		branch(fork+Vector3.UP*i*3.*scale,tip,11.*scale,"d5c2b2")
		var spread=rng.randf_range(60.,85.)*scale
		add_part("crown","leaves",tip+Vector3.UP*18.*scale,Vector3(spread,spread*.81,spread*.96),shade,angle)
		add_part("crown","leaves",tip+d*10.*scale+Vector3.UP*40.*scale,
			Vector3(spread*.81,spread*.77,spread*.84),Color(tone).lightened(.04),angle+.89)
	add_part("crown","leaves",top,Vector3(span*1.79,74.,span*1.67)*scale,tone,phase)
	add_part("crown","leaves",top+Vector3(3.6,29.,-4.2)*scale,
		Vector3(span*1.23,61.,span*1.12)*scale,Color(tone).lightened(.12),phase+.82)

func tuft_mesh():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile=[.075,.146,.185,.202,.209,.198,.165,.126,0.]
	for leaf in [-1,0,1]:
		var height=1. if leaf==0 else (.7 if leaf<0 else .76)
		var root=Vector3(leaf*.106,.015,.08*leaf)
		if leaf==0: root.z=-.12
		var tint=Color.WHITE if leaf==0 else Color("d9ecdf")
		var last_l=root-Vector3.RIGHT*profile[0]
		var last_r=root+Vector3.RIGHT*profile[0]
		for row in range(1,profile.size()):
			var v=float(row)/(profile.size()-1)
			var center=root+Vector3(leaf*.38*v*v,height*v,-(.43 if leaf==0 else .31)*v*v)
			var left=center-Vector3.RIGHT*profile[row]
			var right=center+Vector3.RIGHT*profile[row]
			var prev=float(row-1)/(profile.size()-1)
			leaf_vertex(mesh,last_l,0.,prev,tint)
			leaf_vertex(mesh,left,0.5 if row==profile.size()-1 else 0.,v,tint)
			leaf_vertex(mesh,last_r,1.,prev,tint)
			if row<profile.size()-1:
				leaf_vertex(mesh,last_r,1.,prev,tint)
				leaf_vertex(mesh,left,0.,v,tint)
				leaf_vertex(mesh,right,1.,v,tint)
			last_l=left
			last_r=right
	mesh.index()
	return mesh.commit()

func leaf_vertex(mesh,p,u,v,tint):
	mesh.set_color(tint)
	mesh.set_uv(Vector2(u,v))
	mesh.add_vertex(p)

func canopy_mesh():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 8:
		for sector in 16:
			if band>0:
				crown_vertex(mesh,sector,band)
				crown_vertex(mesh,sector+1,band)
				crown_vertex(mesh,sector+1,band+1)
			if band<7:
				crown_vertex(mesh,sector,band)
				crown_vertex(mesh,sector+1,band+1)
				crown_vertex(mesh,sector,band+1)
	mesh.index()
	return mesh.commit()

func crown_vertex(mesh,sector,band):
	var a=TAU*float(sector%16)/16.
	var b=PI*(float(band)/8.-.5)
	var radius=cos(b)*(.46+.041*sin(a*5.+b*3.)+.042*cos(a*3.-b*4.))
	var p=Vector3(cos(a)*radius,sin(b)*.5,sin(a)*radius)
	mesh.set_normal(p.normalized())
	mesh.add_vertex(p)

# Flat faces and a narrow chamfer keep the masonry joints crisp in the game camera.
func stone_mesh():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner=.466
	for axis in 3:
		var u=(axis+1)%3
		var v=(axis+2)%3
		for sign in [-1.,1.]:
			var normal=Vector3.ZERO
			normal[axis]=sign
			var points=[]
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var p=normal*.5
				p[u]=corner.x*inner
				p[v]=corner.y*inner
				points.append(p)
			stone_face(mesh,points,normal)
		for a in [-1.,1.]:
			for b in [-1.,1.]:
				var normal=Vector3.ZERO
				normal[u]=a
				normal[v]=b
				var p=normal*inner
				p[u]=a*.5
				var q=normal*inner
				q[v]=b*.5
				var along=Vector3.ZERO
				along[axis]=inner
				stone_face(mesh,[p-along,p+along,q+along,q-along],normal.normalized())
	for x in [-1.,1.]:
		for y in [-1.,1.]:
			for z in [-1.,1.]:
				var normal=Vector3(x,y,z)
				var corner=normal*inner
				var edge=.5-inner
				stone_face(mesh,[corner+Vector3(x*edge,0,0),corner+Vector3(0,y*edge,0),
					corner+Vector3(0,0,z*edge)],normal.normalized())
	mesh.index()
	return mesh.commit()

func stone_face(mesh,points,normal):
	if (points[1]-points[0]).cross(points[2]-points[0]).dot(normal)>0.: points.reverse()
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]:
			mesh.set_normal(normal)
			mesh.add_vertex(points[j])
