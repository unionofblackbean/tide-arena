extends Node3D

# Each primitive is drawn as a batch. Static terrain is uploaded once.
var batches={}
var shapes={}
var solid=ShaderMaterial.new()
var glass=ShaderMaterial.new()
var lawn=ShaderMaterial.new()
var stage=false
var local_frame=Transform3D.IDENTITY
const DARK="202039"
const WHITE="fff8de"
const GOLD="ffb839"

func setup():
	var code="""shader_type spatial;
render_mode unshaded;
varying vec3 norm;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float diffuse=dot(normalize(norm),normalize(vec3(-0.45,0.76,0.45)));
	float rim=max(0.,dot(normalize(NORMAL),VIEW));
	vec3 shade=mix(vec3(.43,.39,.59),vec3(.98,.99,1.),smoothstep(-.3,.72,diffuse));
	shade+=.15*smoothstep(.60,1.,diffuse);
	shade*=mix(.45,1.,smoothstep(.015,.20,rim));
	ALBEDO=COLOR.rgb*shade;
}"""
	for mat in [solid,glass,lawn]: mat.shader=Shader.new()
	solid.shader.code=code
	glass.shader.code=code.replace("ALBEDO=COLOR.rgb*shade;","ALBEDO=COLOR.rgb*mix(vec3(1.),shade,step(.609,COLOR.a)*step(COLOR.a,.611)); ALPHA=COLOR.a;")
	lawn.shader.code=code.replace("void vertex()", """
uniform vec2 actors[6];
void vertex()""").replace("norm=normalize", """
	vec2 center=MODEL_MATRIX[3].xz;
	float grass=1.;
	for(int i=0;i<6;i++) grass=min(grass,smoothstep(25.,92.,length(center-actors[i])));
	float h=VERTEX.y+.5;
	VERTEX.y=h*(.21+.79*grass)-.5;
	VERTEX.xz*=1.32-.93*h;
	VERTEX.x+=h*.21*sin(TIME*2.8+center.x*.08+center.y*.02);
	COLOR.rgb*=mix(.52,1.,grass)*(.72+.37*h);
	norm=normalize""")
	var ball=SphereMesh.new()
	ball.radial_segments=14
	ball.rings=8
	ball.radius=0.5
	ball.height=1
	shapes.s=ball
	var cone=CylinderMesh.new()
	cone.radial_segments=7
	cone.top_radius=0.01
	cone.bottom_radius=0.5
	cone.height=1
	shapes.c=cone
	var leaf=SphereMesh.new()
	leaf.radius=.5
	leaf.height=1
	leaf.radial_segments=6
	leaf.rings=3
	shapes.g=leaf
	var cyl=CylinderMesh.new()
	cyl.radial_segments=20
	cyl.height=1
	shapes.d=cyl
	var hoop=TorusMesh.new()
	hoop.outer_radius=0.5
	hoop.inner_radius=0.434
	hoop.rings=32
	hoop.ring_segments=6
	shapes.r=hoop
	shapes.x=BoxMesh.new()
	var crystal=SurfaceTool.new()
	crystal.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a=Vector2.RIGHT.rotated(i*TAU/6.)*.5
		var b=Vector2.RIGHT.rotated((i+1)*TAU/6.)*.5
		var lo=Vector3(a.x,-.35,a.y)
		var hi=Vector3(a.x,.26,a.y)
		var next_lo=Vector3(b.x,-.35,b.y)
		var next_hi=Vector3(b.x,.26,b.y)
		for v in [lo,hi,next_hi,lo,next_hi,next_lo,hi,Vector3(0,.5,0),next_hi,next_lo,Vector3(0,-.5,0),lo]:
			crystal.add_vertex(v)
	crystal.generate_normals()
	shapes.i=crystal.commit()
	var block=BoxMesh.new()
	block.size=Vector3.ONE
	block.subdivide_width=3
	block.subdivide_height=3
	block.subdivide_depth=3
	var arrays=block.get_mesh_arrays()
	for i in arrays[0].size():
		var p=arrays[0][i]
		var inner=p.clamp(-Vector3.ONE*.395,Vector3.ONE*.395)
		var n=(p-inner).normalized()
		arrays[0][i]=inner+n*.105
		arrays[1][i]=n
	var bevel=ArrayMesh.new()
	bevel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shapes.b=bevel

func push(k,pos,size,tint,rot=Vector3.ZERO,alpha=1.0):
	var key=("static" if stage else "live")+k+("glass" if alpha<1 else "")
	if not batches.has(key):
		var m=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_colors=true
		m.mesh=shapes[k]
		var node=MultiMeshInstance3D.new()
		node.multimesh=m
		node.material_override=lawn if k=="g" else (glass if alpha<1 else solid)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batches[key]=[m,[],[],stage]
	var b=batches[key]
	b[1].append(local_frame*Transform3D(Basis.from_euler(rot).scaled_local(size),pos))
	var c=Color(tint) if tint is String else tint
	c.a=alpha
	b[2].append(c)

func flush():
	for b in batches.values():
		if stage!=b[3]: continue
		var m:MultiMesh=b[0]
		var n=b[1].size()
		if m.instance_count<n: m.instance_count=n if stage else maxi(24,n*2)
		m.visible_instance_count=n
		for i in n:
			m.set_instance_transform(i,b[1][i])
			m.set_instance_color(i,b[2][i])
		b[1].clear()
		b[2].clear()

func at(p,y=0):
	return Vector3(p.x,y,p.y)
func ring(p,r,c,h=2.0,alpha=1.0):
	push("r",at(p,h),Vector3(r*2,16,r*2),c,Vector3.ZERO,alpha)
func disk(p,r,c,h,alpha):
	push("d",at(p,h),Vector3(r*2,0.8,r*2),c,Vector3.ZERO,alpha)
func pivot(pos,rot=Vector3.ZERO):
	return Transform3D(Basis.from_euler(rot),pos)
