extends RefCounted
# Shared meshes and shaders. Each active actor has its own articulated pose.
const H=preload("res://held.gd")
var pool={}
var used={}
var styles={}
var shaders={}
var rigs={}
var outline={}
var preview=false
var inspect_pose=false
var crimson:ShaderMaterial

const PAINT="""shader_type spatial;
render_mode unshaded,cull_back;
uniform vec4 pigment:source_color=vec4(1.);
uniform float flash=0.;
uniform bool card_paint=false;
// 有底色贴图的角色把 sRGB 底色乘进基底色，无贴图角色开关保持 false。
uniform sampler2D base_color_texture:source_color,filter_linear_mipmap,repeat_disable;
uniform bool use_base_color_texture=false;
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
    if (card_paint) { shade=mix(shade,vec3(1.),.42); }
    vec3 paint=COLOR.rgb*pigment.rgb;
    if (use_base_color_texture) { paint*=texture(base_color_texture,UV).rgb; }
    vec3 light=paint*shade+vec3(.09,.078,.065)*smoothstep(.93,.995,sun)*smoothstep(.4,.9,paint.r+paint.g+paint.b);
    ALBEDO=mix(mix(vec3(.056,.082,.173),light,smoothstep(.045,.245,edge)),vec3(1.,.96,.81),flash);
}"""
const CRIMSON="""shader_type spatial;
render_mode unshaded,cull_back;
varying vec3 p;
void vertex(){
	p=VERTEX;
	VERTEX+=NORMAL*.45;
}
void fragment(){
	float edge=1.-max(0.,dot(normalize(NORMAL),VIEW));
	float streak=pow(.5+.5*sin(p.y*.43+p.x*.29-p.z*.19-TIME*5.2),5.);
	ALBEDO=mix(vec3(.61,.028,.12),vec3(1.,.33,.38),streak);
	ALPHA=.12+.27*streak+.30*pow(edge,2.);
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

func style(source,mode,card,golden=false,detail=false):
	var tint=source.albedo_color if source is BaseMaterial3D else Color.WHITE
	if golden: tint=Color("ffbe33")
	# 贴图来源同时进缓存键，避免有贴图与无贴图角色共用同一份材质。
	var albedo=source.albedo_texture if source is BaseMaterial3D else null
	var key=tint.to_html()+str(mode)+str(card)+str(detail)+(albedo.resource_path if albedo else "")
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
	m.set_shader_parameter("card_paint",card)
	m.set_shader_parameter("flash",.78 if mode==2 else 0.)
	m.set_shader_parameter("use_base_color_texture",albedo!=null)
	if albedo: m.set_shader_parameter("base_color_texture",albedo)
	if not detail: m.next_pass=outline[hide]
	if mode==3:
		if crimson==null:
			crimson=ShaderMaterial.new()
			crimson.shader=Shader.new()
			crimson.shader.code=CRIMSON
			crimson.next_pass=outline[hide]
		m.next_pass=crimson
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
	return {"root":root,"parts":nodes,"mode":-1,"golden":false}

func finish():
	for h in pool:
		for i in range(used.get(h,0),pool[h].size()):
			pool[h][i].root.visible=false
	used.clear()

func around(pos,rot):
	var basis=Basis.from_euler(rot)
	return Transform3D(basis,pos-basis*pos)

# 选角卡模型按原图比例制作。肩、髋、头部分别绕各自的关节旋转。
const JOINTS={
	0:[Vector3(15,36,0),Vector3(10,13,0),46.],
	17:[Vector3(9,38,0),Vector3(7,25,0),44.],
	18:[Vector3(12,30,0),Vector3(8,13,0),44.],
	19:[Vector3(8,32,0),Vector3(6,15,0),48.],
	20:[Vector3(10,34,0),Vector3(5,21,0),48.],
	21:[Vector3(1.1,42.6,0),Vector3(1.8,20,0),45.],
}

func pose(parent,h,p,aim,walk,t,action,phase,form,hidden,hit,factor,sheathed=false,combo=0,state={},alt_=0.0):
	var idx=used.get(h,0)
	used[h]=idx+1
	if not pool.has(h): pool[h]=[]
	if idx==pool[h].size(): pool[h].append(spawn(parent,h))
	var item=pool[h][idx]
	var root=item.root
	root.visible=true
	var mode=1 if hidden else (3 if h==4 and form else (2 if hit>.07 else 0))
	# 手持物跟着招式窗口出现，动作结束后 phase 停在 1，双手回到空手。
	var held=H.shown(h,action,phase,sheathed)
	var style_id=state.get("pose",1 if h in [2,5] else 0)
	var variant=state.get("seq",0)%2
	if h==1 and style_id==1 and action==2: held.Weapon=false
	if h==8 and state.get("charge",0.)>0.: held.Weapon=true
	var stride=sin(t*15.)*float(walk)
	if h==21 and form: stride=sin(t*22.)*0.85
	var swing=sin(PI*phase)
	var atk=swing if action==2 else 0.
	var skill=swing if action==3 else 0.
	var ult=swing if action==4 else 0.
	var wind=sin(PI*minf(phase/.31,1.)) if action>=2 else 0.
	var rise=0. if inspect_pose else absf(stride)*3.+sin(t*4.)*1.1
	var lift=11*ult+7*skill+(3. if h in [2,15] else 0.)
	if h==21 and form: lift=21.5+sin(t*24.)*1.2
	var melee=h in [0,4,5,7,9,12,14,16,17,19]
	var card=JOINTS.has(h)
	var joints=JOINTS.get(h,[Vector3(17,25,0),Vector3(9,12,0),45.])
	var yaw=atan2(aim.x,aim.y)
	root.transform=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),Vector3(p.x,0 if inspect_pose else 5.2+lift+alt_,p.y))
	var flat_t=float(state.get("flat",0.0))
	if flat_t>0.0:
		# 大运压扁：角色横向摊开、纵向压低，三秒内保持可辨认的压扁轮廓。
		root.transform.basis=root.transform.basis.scaled_local(Vector3(1.34,0.34,1.34))
	if alt_>2.0 and h!=1 and h!=19 and not inspect_pose:
		# 被大运击飞：离地后翻滚，地面阴影仍留在 field.sync 的落点。
		root.transform=root.transform*around(Vector3(0,30,0),Vector3(t*8.5,0,t*4.2))
	var roll=state.get("roll",0.)
	if roll>0.:
		var turn=1.-roll/.42
		root.transform=root.transform*around(Vector3(0,30,0),Vector3(turn*TAU,0,0))
		root.position.y+=sin(turn*PI)*12.
	var drive=sin(PI*smoothstep(.12,.96,phase)) if action==2 else 0.
	var draw=smoothstep(0.,.22,phase)*(1.-smoothstep(.24,.42,phase)) if action==2 else 0.
	var upper=around(Vector3(0,17,0),Vector3(.08*drive-.07*draw,.21*drive if melee else 0.,.05*stride))
	upper.origin+=Vector3(0,rise,3*drive)
	var pitch=0. if inspect_pose else (-.095 if preview else -.52)
	if card: pitch=0. if inspect_pose else (-.21 if preview else -.64)
	var head=upper*around(Vector3(0,joints[2],0),Vector3(pitch+.035*sin(t*4.)-.05*ult,-.18*atk,.16*skill))
	var golden=h==17 and form
	for k in item.parts:
		var pair=item.parts[k]
		var obj=pair[0]
		if mode!=item.mode or item.golden!=golden:
			for j in obj.mesh.get_surface_count():
				obj.set_surface_override_material(j,style(obj.mesh.surface_get_material(j),mode,card,golden and k.begins_with("Weapon"),k=="Face"))
		obj.visible=(k!="Extra" or form) and (k!="Collar" or not form) and held.get(k,true)
		var part=upper
		if k in ["Head","Face"]: part=head
		elif k=="BackFork":
			obj.visible=not held.WeaponL
		elif k=="Cube":
			part=upper*around(Vector3(-28,31,0),Vector3(.32,.48+t*.8,.38))
			part.origin.y+=sin(t*3.)*1.8-.85
		elif k=="Sleep":
			# Keep the floating letters legible when the actor turns away.
			part=Transform3D(Basis(Vector3.UP,-yaw),Vector3.ZERO)*head
		elif k.begins_with("Leg"):
			var s=1 if k=="LegR" else -1
			part=around(joints[1]*Vector3(s,1,1),Vector3(.59*stride*s,0,0))
			part.origin.y+=maxf(stride*s*5,0.)
		elif k.begins_with("Arm") or k.begins_with("Weapon"):
			var s=-1 if k=="ArmL" or k=="WeaponL" else 1
			var reach=(.81 if melee else .34)*atk if s>0 else .23*atk
			var a=.31*stride*s-.91*skill-1.18*ult-reach+.32*wind
			var yaw_arm=-.55*atk if melee and s>0 else 0.
			var spread=s*(.31*ult+.13*skill)
			if action==2 and phase<1.:
				var angles=attack_arm(h,s,drive,draw,style_id,combo,variant)
				if angles!=Vector3.ZERO:
					a=angles.x
					yaw_arm=angles.y
					spread=angles.z
			if roll>0.:
				a=-.96
				yaw_arm=-s*.25
				spread=s*.19
			var shoulder=joints[0]*Vector3(s,1,1)
			if h==17 and s>0: a+=(.47 if combo!=2 else -.48)*atk
			if h==18 and s>0: a+=.34*atk+.86*ult
			if h==19: a+=.38*atk+.85*ult
			if h==21:
				if s<0: a-=.55*skill; spread-=.42*skill
				elif action==4: a-=.20
			part=upper*around(shoulder,Vector3(a,yaw_arm,spread))
			if k=="Weapon" and h in [8,13] and action==2:
				# Grip fixed to the palm. Turn the bore toward local +Z on the shot.
				var turn=smoothstep(.04,.23,phase)*(1.-smoothstep(.66,.97,phase))
				var grip=Vector3(25,14,18) if h==8 else Vector3(26,14,16)
				var bore=part.basis.slerp(Basis(Vector3.UP,-PI*.5),turn)
				var palm=part*grip
				if h==13:
					# 端枪连射后坐：枪口上跳、枪身后挫。
					var kick=maxf(0.,sin(phase*PI*9.))*turn
					palm+=bore.z*(-2.8*kick)
					bore=bore.rotated(bore.x,-.06*kick)
				part=Transform3D(bore,palm-bore*grip)
			if h==17 and k=="Weapon" and atk>0.:
				var turn=lerpf(-1.15,1.30,phase) if combo!=2 else 0.
				var tilt=-.85+phase*1.55 if combo==0 else (1.2*atk if combo==2 else -.1)
				part=part*around(Vector3(14,24,4),Vector3(tilt,turn,0))
			elif h==17 and k=="WeaponL":
				part=part*around(Vector3(-14,24,4),Vector3(1.55,sin(t*30)*1.42,0))
			elif h==9 and k=="Weapon" and atk>0.:
				var wrist=lerpf(-.55,.83,smoothstep(.19,.54,phase))*atk
				part=part*around(Vector3(26.3,15.75,18),Vector3(wrist,-.42*drive,.41*draw))
			elif h==19 and k=="Weapon":
				part=part*around(Vector3(12,16,3),Vector3(lerpf(-1.15,1.45,phase) if action==2 else 2.2*ult,0,0))
			elif h==19 and k=="WeaponL":
				part=part*around(Vector3(-12,16,3),Vector3(1.1*ult,0,0))
			elif k=="Weapon" and h in [4,5,12,14,16] and not card:
				part=part*around(Vector3(22,15,13),Vector3(.97*atk-.67*wind,0,.34*atk))
		obj.transform=part*pair[1]
		# 统一修正头大身扁：头部按比例缩小，躯干加宽，四肢拉长，保持原分件与肩轴。
		if not card and k!="Sleep" and k!="Extra" and k!="Collar":
			var fit=Vector3.ONE
			match k:
				"Head": fit=Vector3(.86,.86,.86)
				"Body": fit=Vector3(1.12,1.05,1.08)
				"ArmL","ArmR","Weapon","WeaponL","WeaponSkill": fit=Vector3(1.05,1.09,1.05)
				"LegL","LegR": fit=Vector3(1.08,1.17,1.08)
			obj.transform.basis=obj.transform.basis.scaled_local(fit)
	item.mode=mode
	item.golden=golden

# X raises the arm into the strike, Y cuts across the body, Z opens or closes the stance.
func attack_arm(h,side,drive,draw,style_id,combo,variant):
	var right=side>0
	match h:
		0:
			return Vector3(-1.52*drive+.48*draw,-.20*drive,-.35*drive) if right else Vector3(-.55*draw,.31*draw,.21*drive)
		1:
			if style_id==1:
				return Vector3(-1.03*drive-.72*draw,-1.38*drive+.46*draw,.69*drive) if right else Vector3(-.8*draw,.17*drive,.24*drive)
			return Vector3(-1.91*drive+.63*draw,-.25*drive,-.07*drive) if right else Vector3(-.86*drive,-.16*drive,.14*drive)
		2:
			if style_id==1:
				var lead=(variant==0)==right
				return Vector3(-1.62*drive+.45*draw,-side*(.91*drive-.55*draw),side*.37*drive) if lead else Vector3(-.57*draw,side*.42*drive,side*.54*draw)
			return Vector3(-1.21*drive,-side*.36*drive,side*(.53*draw+.31*drive))
		3,6,11,15:
			var lift=1.22 if h==3 else (1.60 if h==6 else 1.78)
			return Vector3(-lift*drive+.64*draw,-.24*drive,.26*draw) if right else Vector3(-.58*draw,.31*drive,-.18*drive)
		4,12,16:
			var reverse=combo%2==1
			var cut=1. if reverse else -1.
			if combo==2: return Vector3(-1.55*drive,-side*.11*drive,side*.16*drive)
			return Vector3(-1.13*drive-.35*draw,cut*(1.17*drive-.85*draw),.58*drive*cut) if right else Vector3(-.86*draw,.51*drive,-.28*draw)
		5:
			return Vector3(-1.38*drive-1.45*draw,-.52*drive,.61*draw) if right and style_id==1 else Vector3(-1.14*drive,-side*.63*drive,side*.31*drive)
		7:
			return Vector3(-1.32*drive+.37*draw,-side*.86*drive,side*.52*draw)
		8:
			return Vector3(-1.08*drive,-side*.18*drive,-side*.14*drive)
		9:
			return Vector3(-1.84*draw-1.43*drive,-side*(.48*drive-.40*draw),side*.39*draw)
		10:
			return Vector3(-1.42*drive-.35*draw,-side*(.79*drive-.48*draw),side*.34*draw)
		13:
			return Vector3(-1.12*drive,-side*.26*drive,side*.09*drive)
		14:
			return Vector3(-.86*drive-1.19*draw,-1.09*drive+.65*draw,.49*draw) if right else Vector3(-.97*draw,.31*drive,-.28*draw)
		18,20:
			return Vector3(-1.45*drive-.53*draw,-side*.28*drive,side*.4*draw) if right else Vector3(-.66*drive,-side*.43*draw,side*.26*drive)
		21:
			# 画饼：右手把大饼举到身前再向前甩出，左手自然后摆。
			return Vector3(-1.58*drive+.42*draw,-side*.34*drive,-.22*draw) if right else Vector3(-.42*draw,.28*drive,.18*draw)
	return Vector3.ZERO
