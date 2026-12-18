extends RefCounted
# Shared meshes and shaders. Each active actor has its own articulated pose.
var pool={}
var used={}
var styles={}
var shaders={}
var rigs={}
var outline={}
var preview=false
var inspect_pose=false

const PAINT="""shader_type spatial;
render_mode unshaded,cull_back;
uniform vec4 pigment:source_color=vec4(1.);
uniform float flash=0.;
varying vec3 normal_world;
void vertex(){
    normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    // glTF COLOR_0 is linear. Compatibility shades in sRGB, including pigment.
    if (OUTPUT_IS_SRGB) {
        vec3 c=COLOR.rgb;
        COLOR.rgb=mix(12.92*c,1.055*pow(c,vec3(1.0/2.4))-.055,step(vec3(.0031308),c));
    }
}
void fragment(){
    vec3 n=normalize(normal_world);
    float sun=dot(n,normalize(vec3(-.48,.78,.48)));
    float edge=dot(normalize(NORMAL), VIEW);
    vec3 shade=mix(vec3(.68,.61,.77),vec3(.945,.94,.99),smoothstep(-.14,.04,sun));
    shade+=vec3(.105,.09,.06)*smoothstep(.56,.69,sun);
    vec3 paint=COLOR.rgb*pigment.rgb;
    vec3 light=paint*shade+vec3(.09,.078,.065)*smoothstep(.93,.995,sun)*smoothstep(.4,.9,paint.r+paint.g+paint.b);
    ALBEDO=mix(mix(vec3(.056,.082,.173),light,smoothstep(.045,.245,edge)),vec3(1.,.96,.81),flash);
}"""
const STROKE="""shader_type spatial;
render_mode unshaded,cull_front;
void vertex(){
    VERTEX+=NORMAL*.81;
}
void fragment(){
    ALBEDO=vec3(.061,.093,.20);
}"""

# Discard the same pixels in both passes. Retaining depth writes prevents
# the back of the head, eyes and clothes from blending in arbitrary order.
const HIDE_FRAGMENT="""void fragment(){
    ivec2 px=ivec2(FRAGCOORD.xy);
    int bayer[16]=int[16](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
    if (bayer[(px.x%4)+4*(px.y%4)]>=10) {discard;}
"""

func style(source,mode):
	var tint=source.albedo_color if source is BaseMaterial3D else Color.WHITE
	var key=tint.to_html()+str(mode)
	if styles.has(key): return styles[key]
	var hide=mode==1
	if not shaders.has(hide):
		var s=Shader.new()
		var line=Shader.new()
		s.code=PAINT.replace("void fragment(){",HIDE_FRAGMENT) if hide else PAINT
		line.code=STROKE.replace("void fragment(){",HIDE_FRAGMENT) if hide else STROKE
		shaders[hide]=s
		outline[hide]=ShaderMaterial.new()
		outline[hide].shader=line
	var m=ShaderMaterial.new()
	m.shader=shaders[hide]
	m.set_shader_parameter("pigment",tint)
	m.set_shader_parameter("flash",.78 if mode==2 else 0.)
	m.next_pass=outline[hide]
	styles[key]=m
	return m

func spawn(parent,h):
	var root=Node3D.new()
	root.name="Player%02d"%h
	parent.add_child(root,true)
	if not rigs.has(h): rigs[h]=load("res://actors/%02d.glb"%h)
	var glb=rigs[h].instantiate()
	root.add_child(glb)
	var nodes={}
	for obj in glb.find_children("*","MeshInstance3D",true,false):
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodes[String(obj.name)]=[obj,obj.transform]
	return {"root":root,"parts":nodes,"mode":-1}

func finish():
	for h in pool:
		for i in range(used.get(h,0),pool[h].size()):
			pool[h][i].root.visible=false
	used.clear()

func around(pos,rot):
	var basis=Basis.from_euler(rot)
	return Transform3D(basis,pos-basis*pos)

func pose(parent,h,p,aim,walk,t,action,phase,form,hidden,hit,factor):
	var idx=used.get(h,0)
	used[h]=idx+1
	if not pool.has(h): pool[h]=[]
	if idx==pool[h].size(): pool[h].append(spawn(parent,h))
	var item=pool[h][idx]
	var root=item.root
	root.visible=true
	var mode=1 if hidden else (2 if hit>.07 else 0)
	var stride=sin(t*15.)*float(walk)
	var swing=sin(PI*phase)
	var atk=swing if action==2 else 0.
	var skill=swing if action==3 else 0.
	var ult=swing if action==4 else 0.
	var wind=sin(PI*minf(phase/.31,1.)) if action>=2 else 0.
	var rise=0. if inspect_pose else absf(stride)*3.+sin(t*4.)*1.1
	var lift=11*ult+7*skill+(3. if h in [2,15] else 0.)
	var melee=h in [0,4,5,7,9,12,14,16]
	var yaw=atan2(aim.x,aim.y)
	root.transform=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),Vector3(p.x,0 if inspect_pose else 3.+lift,p.y))
	var upper=around(Vector3(0,14,0),Vector3(.12*atk-.08*wind,.37*atk if melee else -.11*atk,.07*stride))
	upper.origin+=Vector3(0,rise,4*atk)
	var pitch=0. if inspect_pose else (-.095 if preview else -.52)
	var head=upper*around(Vector3(0,45,0),Vector3(pitch+.035*sin(t*4.)-.05*ult,-.18*atk,.16*skill))
	for k in item.parts:
		var pair=item.parts[k]
		var obj=pair[0]
		if mode!=item.mode:
			for j in obj.mesh.get_surface_count():
				obj.set_surface_override_material(j,style(obj.mesh.surface_get_material(j),mode))
		obj.visible=(k!="Extra" or form) and (k!="Collar" or not form)
		var part=upper
		if k=="Head": part=head
		elif k=="Sleep":
			# Keep the floating letters legible when the actor turns away.
			part=Transform3D(Basis(Vector3.UP,-yaw),Vector3.ZERO)*head
		elif k.begins_with("Leg"):
			var s=1 if k=="LegR" else -1
			part=around(Vector3(9*s,12,0),Vector3(.59*stride*s,0,0))
			part.origin.y+=maxf(stride*s*5,0.)
		elif k.begins_with("Arm") or k=="Weapon":
			var s=-1 if k=="ArmL" else 1
			var reach=(.81 if melee else .34)*atk if s>0 else .23*atk
			var a=.31*stride*s-.91*skill-1.18*ult-reach+.32*wind
			part=upper*around(Vector3(15*s,25,0),Vector3(a,-.55*atk if melee and s>0 else .0,s*(.31*ult+.13*skill)))
			if k=="Weapon" and h in [8,13] and action==2:
				# Grip fixed to the palm. Turn the bore toward local +Z on the shot.
				var turn=smoothstep(.04,.34,phase)*(1.-smoothstep(.63,.97,phase))
				var grip=Vector3(25,14,18) if h==8 else Vector3(26,14,16)
				var bore=part.basis.slerp(Basis(Vector3.UP,-PI*.5),turn)
				var palm=part*grip
				part=Transform3D(bore,palm-bore*grip)
			if k=="Weapon" and melee:
				part=part*around(Vector3(22,15,13),Vector3(.97*atk-.67*wind,0,.34*atk))
		obj.transform=part*pair[1]
	item.mode=mode
