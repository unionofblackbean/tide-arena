extends "res://volume.gd"

const B=preload("res://battle.gd")
const R=preload("res://roster.gd")
const H=preload("res://held.gd")
var cam=Camera3D.new()
var random=RandomNumberGenerator.new()

var preview_only=false
var puppets=preload("res://actors/puppets.gd").new()

func flush():
	puppets.finish()
	super.flush()

func _ready():
	setup()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.size=1280/1.12
	cam.far=5200
	cam.rotation.x=-asin(0.9/1.12)
	add_child(cam)
	cam.current=true
	if preview_only:
		cam.size=124
		cam.rotation.x=-0.21
		cam.position=Vector3(0,39,0)+cam.basis.z*400
		return
	stage=true
	random.seed=291
	terrain()
	flush()
	stage=false

func terrain():
	push("b",Vector3(800,-108,800),Vector3(4200,100,4200),"152f54")
	push("b",Vector3(800,-47,800),Vector3(1650,81,1650),"424473")
	push("b",Vector3(800,-6,800),Vector3(1600,12,1600),"674e72")
	for i in 520:
		var p=Vector2(random.randf_range(0,1600),random.randf_range(0,1600))
		var size=random.randf_range(3,18)
		push("d",at(p,0.12),Vector3(size*1.65,0.2,size),"5b486c" if i%3 else "73587d")
	for i in 4:
		local_frame=pivot(Vector3(800,0,800),Vector3(0,i*PI/2,0))
		for j in 24:
			var x=-782+j*68
			push("b",Vector3(x,5,-818),Vector3(66,32,44),"556593")
			if j%3==0:
				push("b",Vector3(x,9,-817),Vector3(46,34,35),"75b8c8")
			for k in 3:
				push("c",Vector3(x+random.randf_range(-34,34),-19,-875-random.randf_range(0,55)),Vector3(50,random.randf_range(70,172),50),["386a92","2a908e","36558c"][k],Vector3(0,0,random.randf_range(-.38,.38)))
	local_frame=Transform3D.IDENTITY
	for w in B.WALLS:
		var nx=maxi(1,roundi(w.size.x/74))
		var nz=maxi(1,roundi(w.size.y/74))
		var x=w.size.x/nx
		var z=w.size.y/nz
		push("b",at(w.get_center()+Vector2(9,13),0.7),Vector3(w.size.x+12,1,w.size.y+10),"44385b")
		for i in nx:
			for j in nz:
				var Vector3=at(w.position+Vector2((i+.5)*x,(j+.5)*z))
				push("b",Vector3+Vector3(0,20,0),Vector3(x-1,42,z-1),"646597")
				push("b",Vector3+Vector3(0,43,0),Vector3(x-2,17,z-2),"bcbce0")
				push("b",Vector3+Vector3(0,51,0),Vector3(x-11,4,z-11),"999ed1")
				if (i+j)%3==0:
					for side in [-1,1]:
						push("b",Vector3+Vector3(8*side,54,0),Vector3(7,2,24),"686da5",Vector3(0,side*.7,0))
	for g in B.GRASS:
		push("b",at(g.get_center(),1),Vector3(g.size.x,2,g.size.y),"155963")
		for i in range(6,int(g.size.x),14):
			for j in range(6,int(g.size.y),14):
				var Vector3=g.position+Vector2(i+random.randf_range(-4,4),j+random.randf_range(-4,4))
				var ht=random.randf_range(24,39)
				push("g",at(Vector3,ht/2),Vector3(28,ht,29),["23ceac","25bcab","4ee0b4","34d8c3"][random.randi()%4],Vector3(.21,random.randf_range(0,6.28),.25))
	for i in 6:
		var p=B.SPAWN[i]
		ring(p,52,"ff7d8a" if i%2 else "59c6ff")
		ring(p,42,"b6bbdc")
	for i in 12:
		var angle=i*TAU/12
		push("b",at(B.SIZE/2+Vector2.RIGHT.rotated(angle)*115,0.65),Vector3(10,0.5,41),"8e769a",Vector3(0,-angle,0))


const SUIT=["ffcf38","7132a0","523b88","ffad21","ab2140","19655b","ed8a40","a1dfff","ba2649","80c6dd","743585","a42f2a","237ba7","ff65aa","c3abf4","8c97cb","344468","ff8629","e0edf4","ff8fc2","e2352e"]
const HAIR=["fff15c","302240","352a55","ffb72c","ffccd1","153e40","fb974b","fff0d3","57daca","908698","aa5d36","fff4d6","1c394f","ff77c4","dabafe","9199cd","293457","ff892d","374459","ff9ec7","ffd63b"]
var fade=1.0

func part(k,p,size,col,rot=Vector3.ZERO):
	push(k,p,size,col,rot,fade)

# 科奇曼 Q：RAH-66 隐身直升机（蓝青座舱、紫黑折面机身、单主旋翼、涵道尾桨、短翼挂架、三管机炮与起落架）。
func aircraft(p,aim,t,alt_,live):
	var yaw=atan2(aim.x,aim.y)
	var sh=p+Vector2(-alt_*0.24,alt_*0.32)
	disk(sh,26.0*(1.0-alt_/300.0),"090616",2.4,.5)
	local_frame=pivot(at(p,alt_+18.),Vector3(0,yaw,0))
	var blue="5fe7ff"; var dark="140d20"; var body="281a3a"; var hi="5f3f86"; var cold="3b275a"; var orange="f0a53e"
	part("b",Vector3(0,6,-2),Vector3(34,26,104),body)
	part("b",Vector3(0,20,-4),Vector3(30,10,88),hi)
	part("b",Vector3(0,-6,2),Vector3(28,16,76),dark)
	part("b",Vector3(0,10,34),Vector3(30,17,22),cold,Vector3(.18,0,0))
	part("s",Vector3(0,22,18),Vector3(23,17,38),blue)
	part("s",Vector3(0,21,30),Vector3(17,11,17),"b8f8ff",Vector3(.3,0,0))
	part("b",Vector3(0,22,-2),Vector3(22,14,18),dark)
	part("s",Vector3(0,26,-20),Vector3(21,14,30),"8fdcf0",Vector3(-.12,0,0))
	part("b",Vector3(0,8,52),Vector3(12,10,14),orange)
	part("d",Vector3(0,8,62),Vector3(4,4,17),"d8dde0",Vector3(PI/2,0,0))
	part("d",Vector3(0,-8,44),Vector3(13,13,13),dark,Vector3(PI/2,0,0))
	for k in [-1,0,1]: part("d",Vector3(k*4,-8,58),Vector3(2.5,13,2.5),"c1c7ca",Vector3(PI/2,0,0))
	if alt_<62.:
		for k in [-1,1]:
			part("d",Vector3(k*14,-18,16),Vector3(4,10,4),hi,Vector3(0,0,k*.2))
			part("d",Vector3(k*17,-23,16),Vector3(7,8,7),dark,Vector3(PI/2,0,0))
			part("d",Vector3(k*10,-15,-24),Vector3(6,7,6),dark,Vector3(PI/2,0,0))
	for k in [-1,1]:
		part("b",Vector3(k*26,2,-2),Vector3(34,7,26),body,Vector3(0,0,k*.06))
		part("b",Vector3(k*40,2,-2),Vector3(8,5,16),orange)
		for j in [-1,1]:
			part("b",Vector3(k*34,2,-2+j*7),Vector3(5,8,5),dark)
			part("d",Vector3(k*34,-5,-2+j*7),Vector3(5,4,17),hi,Vector3(PI/2,0,0))
	part("b",Vector3(0,12,-62),Vector3(13,13,62),dark)
	part("b",Vector3(0,22,-86),Vector3(5,28,22),body,Vector3(.35,0,0))
	part("b",Vector3(0,8,-96),Vector3(20,14,14),cold,Vector3(-.25,0,0))
	part("r",Vector3(0,22,-90),Vector3(19,26,19),hi,Vector3(PI/2,0,0))
	part("d",Vector3(0,22,-90),Vector3(15,2,15),dark,Vector3(PI/2,0,0))
	for j in 4: part("b",Vector3(0,22,-90),Vector3(15,2,2),cold,Vector3(0,t*26+j*PI/4,0))
	part("d",Vector3(0,36,2),Vector3(5,16,5),hi,Vector3(PI/2,0,0))
	part("s",Vector3(0,46,2),Vector3.ONE*9,orange)
	var spin=t*(34. if live else 2.)
	for j in 2:
		part("b",Vector3(0,46,2),Vector3(8,3,164),dark,Vector3(0,spin+j*PI/2,0))
		if live and alt_>60.:
			for q in 4:
				var ra=spin+j*PI/2
				part("b",Vector3(sin(ra)*q*18,46,2+cos(ra)*q*18),Vector3(6,1,22),body,Vector3(0,ra,0))
	for k in [-1,1]:
		part("b",Vector3(k*17.5,7,10),Vector3(1,5,36),WHITE)
		part("b",Vector3(k*17.6,7,10),Vector3(1.2,2,30),dark)
	part("b",Vector3(0,-14,-8),Vector3(10,3,30),cold)
	if live and alt_>20.:
		part("s",Vector3(0,4,-30),Vector3(15,12,18),"ffb04a")
		part("s",Vector3(0,4,-42-6*sin(t*30)),Vector3(9,8,20),"ff7a2f")
	local_frame=Transform3D.IDENTITY

func hero(h,p,aim,walk,t,action,phase,form,hidden,hit,scale_factor=1.0,combo=0,sheathed=false,alt_=0.0):
	if h>=0 and h<17:
		puppets.preview=preview_only
		if not (h==1 and alt_>=40.0 and not preview_only):
			puppets.pose(self,h,p,aim,walk,t,action,phase,form,hidden,hit,scale_factor,sheathed)
		if form and h==2:
			ring(p,34,"e292ff",96)
		if h==1 and (form or alt_>0.5):
			fade=.85 if hidden else 1.
			aircraft(p,aim,t,alt_,form)
			fade=1.
		return
	# 程序建模的 17/18 号同样按招式窗口显示手持物。
	var held=H.shown(h,action,phase)
	var color=SUIT[h] if hit<=0.07 else WHITE
	var hair=HAIR[h]
	var stride=sin(t*15)*float(walk)
	var bounce=absf(stride)*4+sin(t*4)*1.5
	var cast=0. if phase<=0. or phase>=1. else sin(phase*PI)
	var atk=cast if action==2 else 0.
	var skill=cast if action==3 else 0.
	var ult=cast if action==4 else 0.
	var melee=h in [0,4,7,9,12,14,16,17,19]
	var yaw=atan2(aim.x,aim.y)
	var body=pivot(at(p,8+11*ult+7*skill),Vector3(0,yaw,0))
	body.basis=body.basis.scaled_local(Vector3.ONE*scale_factor)
	local_frame=body
	fade=0.61 if hidden else 1.
	for k in [-1,1]:
		var leg_base="fff8f4" if h==19 else ("e2352e" if h==20 else DARK)
		var shoe_col="ff78ab" if h==19 else ("fffaf2" if h==20 else color)
		part("s",Vector3(k*10,8+maxf(0,stride*k*7),stride*k*10),Vector3(18,20,25),leg_base)
		part("b",Vector3(k*10,9+maxf(0,stride*k*7),stride*k*10+7),Vector3(16,10,13),shoe_col)
		if h==19:
			part("d",Vector3(k*10,3+maxf(0,stride*k*7),stride*k*10+4),Vector3(16,5,18),"fffdf8")
		elif h==20:
			part("d",Vector3(k*10,8+maxf(0,stride*k*7),stride*k*10+4),Vector3(17,6,20),"fffaf2")
	local_frame=body*pivot(Vector3(0,30+bounce,atk*6),Vector3(.1+atk*.22,atk*.42 if melee else 0,stride*.08))
	var trunk=local_frame
	part("s",Vector3.ZERO,Vector3(40,40,35),color)
	if h==1:
		for k in [-1,1]:
			part("b",Vector3(k*5,4,16),Vector3(5,12,3),GOLD)
			part("b",Vector3(k*5,4,-26),Vector3(5,12,3),GOLD)
	if h not in [19,20]:
		part("d",Vector3(0,-6,0),Vector3(37,6,34),DARK)
		part("b",Vector3(0,-6,17),Vector3(11,7,4),GOLD)
		part("b",Vector3(0,0,-15),Vector3(27,27,13),DARK)
		part("b",Vector3(0,0,-21),Vector3(21,18,7),color)
	if h==13:
		for k in [-1,1]:
			part("d",Vector3(13*k,2,-25),Vector3(26,13,26),DARK,Vector3(PI/2,0,0))
			part("d",Vector3(13*k,2,-32),Vector3(17,4,17),"ef3f9f",Vector3(PI/2,0,0))
	if h==5 or h==10:
		for k in [-1,1]: part("c",Vector3(k*24,5,-18),Vector3(23,51,10),hair,Vector3(0,0,-k*.8))
	if h==9:
		for j in 3: part("b",Vector3(0,j*6,16),Vector3(23,3,4),WHITE)
	if h==17:
		var swish=sin(t*4)*.33+stride*.23
		for j in 6:
			var f=j/5.
			part("s",Vector3(13+f*(20+swish*22),-6+14*f,-17-23*f),Vector3.ONE*(17+f*7),DARK if j>3 else color)
		for k in [-1,1]:
			part("s",Vector3(17*k,6,-17),Vector3(20,34,19),"b79ea0",Vector3(0,0,-k*.32))
			part("b",Vector3(9*k,-28-stride*k*3,6),Vector3(16,12,20),WHITE)
			part("b",Vector3(k*10,-12,2),Vector3(18,7,28),"ffe2cf",Vector3(0,0,k*.16))
		part("b",Vector3(0,1,-26),Vector3(29,6,8),GOLD,Vector3(.1,0,-.31))
	if h==18:
		for j in 12:
			var a=t*.67+TAU*j/12.
			var pos=Vector3(sin(a)*42,20+cos(a)*38,-22)
			part("b",pos,Vector3.ONE*8,["53edff","147eba","c026ff","93e5ff"][j%4],Vector3(a,t,a))
		part("b",Vector3(0,2,16),Vector3(22,19,8),DARK)
		part("b",Vector3(0,3,21),Vector3(12,11,5),"1bcbfd",Vector3(0,0,t))
		for k in [-1,1]:
			part("b",Vector3(k*15,-10,0),Vector3(12,22,29),color,Vector3(0,0,k*.14))
			part("b",Vector3(k*15,-14,0),Vector3(14,6,30),GOLD)
		part("b",Vector3(-11,-20,10),Vector3.ONE*10,"bc14fe")
	if h==7 and not form: part("r",Vector3(0,12,0),Vector3(69,80,69),"91edff")
	if h==19:
		# 粉色连帽卫衣、短裙、白色抽绳与小樱桃胸饰；长粉发与白色团子帽在头部。
		part("d",Vector3(0,-13,0),Vector3(40,12,36),"ff6fa8")
		part("d",Vector3(0,-18,0),Vector3(41,3,37),"ffb4d1")
		part("b",Vector3(0,-4,17),Vector3(20,9,4),"ffb2d0")
		for k in [-1,1]: part("b",Vector3(k*3.6,2,19),Vector3(1.8,10,2),"fffdf8")
		part("s",Vector3(0,7,19),Vector3(6,6,3),"ff476b")
		part("b",Vector3(2.4,10,19),Vector3(4,2,2),"65c96f",Vector3(0,0,-.5))
		part("s",Vector3(0,16,-11),Vector3(34,12,17),color)
	if h==20:
		# 红色紧身衣、白色 V 形胸肩与黄色闪电标志、白色高领与三片式短披风。
		for k in [-1,1]:
			part("b",Vector3(k*8,9,16),Vector3(9,24,5),"fffaf2",Vector3(0,0,-k*.62))
			part("b",Vector3(k*19,-11,-11),Vector3(19,34,6),"fff6ea",Vector3(-.1,0,k*.38))
		part("b",Vector3(-1.5,5,20),Vector3(6,12,3),"ffd63b",Vector3(0,0,-.42))
		part("b",Vector3(2.5,-1,20),Vector3(6,10,3),"ffd63b",Vector3(0,0,.72))
		part("d",Vector3(0,17,-2),Vector3(35,7,28),"fffaf2",Vector3(.2,0,0))
		part("s",Vector3(0,8,-16),Vector3(42,24,8),"fffaf2")
		part("s",Vector3(0,-9,-19),Vector3(42,38,7),"fffaf2",Vector3(-.12,0,0))
		for k in [-1,1]:
			part("s",Vector3(k*14,-24,-21),Vector3(21,26,6),"fffaf2")
	local_frame=trunk*pivot(Vector3(0,30,0),Vector3((-.17 if preview_only else -.52)+sin(t*4)*.05,-.18*atk,skill*.25))
	var head=local_frame
	head.basis=head.basis.scaled_local(Vector3(.84,.84,.84))
	local_frame=head
	if h==18:
		part("b",Vector3.ZERO,Vector3(58,45,44),"47546a")
		part("b",Vector3(0,0,20),Vector3(54,42,11),"adbacc")
		part("b",Vector3(0,0,23),Vector3(48,35,9),"0c2133")
		for k in [-1,1]:
			part("b",Vector3(k*12,5,28),Vector3(11,6,3),GOLD if k<0 else "16faff",Vector3(0,0,k*.32))
			part("b",Vector3(k*15,22,0),Vector3(4,29,6),GOLD,Vector3(0,0,k*.38))
			part("c",Vector3(k*19,35,0),Vector3(9,13,10),"4ef3ff",Vector3(0,0,k*.38))
		for j in [-2,-1,1,2]:
			part("c",Vector3(j*5,-6-abs(j)*2,28),Vector3(5,6,3),WHITE,Vector3(0,0,PI))
		part("b",Vector3(0,22,3),Vector3(40,9,25),GOLD)
		part("b",Vector3(0,26,14),Vector3(12,14,7),"ff234d",Vector3(0,0,.785))
		part("b",Vector3(0,36,0),Vector3(6,19,7),GOLD,Vector3(0,0,-.4))
		for j in 4: part("b",Vector3(15+5*(j%2),14+5*(j/2),28),Vector3(5,5,3),"d927ff" if j in [0,3] else DARK)
	elif h==19:
		# 粉色长发猫耳少女：白色团子小生物帽、亮蓝大眼、小虎牙与粉色长侧发。
		part("s",Vector3.ZERO,Vector3(46,42,44),"ff9ec7")
		part("s",Vector3(0,-36,-4),Vector3(30,22,24),"ff9ec7")
		for k in [-1,1]:
			part("s",Vector3(k*24,-20,-4),Vector3(14,42,18),"ff9ec7")
			part("s",Vector3(k*26,-39,-3),Vector3(11,18,14),"ffb3d5")
		part("s",Vector3(0,-2,13),Vector3(38,32,26),"ffe2d8")
		for j in range(-2,3):
			part("s",Vector3(j*7,13-absf(j)*1.2,21),Vector3(10,15+2*sin(j*1.7),9),"ffb2d3",Vector3(0,0,j*.16))
		for k in [-1,1]:
			part("c",Vector3(k*20,24,0),Vector3(21,25,16),"ff9ec7",Vector3(0,0,-k*.22))
			part("c",Vector3(k*20,22,6),Vector3(11,15,7),"fff2f7",Vector3(0,0,-k*.22))
		# 白色团子小生物帽子：圆团身体、两个小黑点眼和侧边小尾巴。
		part("s",Vector3(0,22,4),Vector3(44,22,36),"fffaf7")
		part("s",Vector3(0,30,3),Vector3(29,20,27),"fffaf7")
		part("s",Vector3(13,26,4),Vector3(11,11,11),"fffaf7")
		for k in [-1,1]: part("s",Vector3(k*5,29,16),Vector3(4,4,2),"342436")
		# 亮蓝色大眼、小嘴与小虎牙。
		for k in [-1,1]:
			part("s",Vector3(k*9,-2,24),Vector3(12,14,5),"3f8cff")
			part("s",Vector3(k*9,-3,26),Vector3(8,10,3),"8de2ff")
			part("s",Vector3(k*9,-2,27),Vector3(4,6,2),"1c2a55")
			part("s",Vector3(k*9-1.6,1,28),Vector3(2.4,2.4,1.5),WHITE)
		part("s",Vector3(0,-10,24),Vector3(7,4,3),"ff7f9e")
		part("b",Vector3(3,-9,25),Vector3(2.5,3,1.5),WHITE)
		part("s",Vector3(17,12,18),Vector3(5,5,3),"ff4d6d")
		part("b",Vector3(19,15,18),Vector3(4,2,2),"65c96f",Vector3(0,0,-.5))
	elif h==20:
		# 闪电英雄：红色头套、白色大眼罩与黑瞳、笑口白牙、黑山羊胡、白护耳、头顶折线黄闪电。
		part("s",Vector3(0,2,0),Vector3(50,44,46),"e2352e")
		for k in [-1,1]:
			part("s",Vector3(k*11,6,24),Vector3(16,19,9),"fffdf6")
			part("s",Vector3(k*11,5,30),Vector3(5.5,7,3),"222038")
			part("s",Vector3(k*11-1.8,8,32),Vector3(2.2,2.2,1.4),WHITE)
			part("d",Vector3(k*25,3,0),Vector3(13,7,16),"fffdf6",Vector3(0,0,PI/2))
			part("d",Vector3(k*29,3,0),Vector3(7,2,9),"d9e4f0",Vector3(0,0,PI/2))
		part("s",Vector3(0,-7,24),Vector3(22,10,5),"fffdf6")
		part("s",Vector3(0,-7,27),Vector3(14,5,2.4),"7d1f27")
		part("b",Vector3(0,-5,28.5),Vector3(15,2.6,1.6),"fffdf6")
		part("b",Vector3(0,-15,25),Vector3(7,11,4),"25202a")
		for k in [-1,1]:
			part("b",Vector3(k*4,-15,24),Vector3(4,8,3),"25202a",Vector3(0,0,k*.35))
		part("b",Vector3(-2,21,2),Vector3(8,16,5),"ffd63b",Vector3(0,0,.55))
		part("b",Vector3(4,30,2),Vector3(8,14,5),"ffd63b",Vector3(0,0,-.62))
		part("s",Vector3(-21,9,-10),Vector3(12,10,10),"c92b2b")
		part("b",Vector3(-27,1,-13),Vector3(7,17,4),"c92b2b",Vector3(0,0,.42))
	else:
		part("b" if h in [2,9,15] else "s",Vector3.ZERO,Vector3(54,48,50),hair)
		var skin="ffd1a1"
		if h in [2,3,5,12,16]: skin="212038"
		if h==1: skin="8a4f3d"
		if h in [0,6,7,9,11,15]: skin=hair
		part("s",Vector3(0,-3,13),Vector3(46,37,30),skin)
		for k in [-1,1]:
			part("s",Vector3(k*9,-2,27),Vector3(6,10,4),("8bfcee" if h!=2 else "c47dff") if skin=="212038" else DARK)
			part("s",Vector3(k*9-1,1,29),Vector3(2.5,3,2),WHITE)
			if h in [6,7,4,12,2,16]:
				part("c",Vector3(k*18,20,3),Vector3(19,26,17),DARK if h==4 else hair,Vector3(0,0,-k*.38))
				part("c",Vector3(k*18,20,9),Vector3(10,15,8),"ff95ab" if h in [6,7] else GOLD,Vector3(0,0,-k*.38))
			if h in [4,8,14,13]:
				part("s",Vector3(k*22,-3,9),Vector3(14,38,21),hair,Vector3(0,0,k*.17))
			if h==0:
				part("s",Vector3(k*15,16,4),Vector3(23,22,24),hair)
				part("s",Vector3(k*14,-9,25),Vector3(8,4,3),"ff8f6b")
			if h==5:
				part("r",Vector3(k*23,14,6),Vector3(25,133,25),"c4a575",Vector3(PI/2,0,0))
				part("r",Vector3(k*10,-1,28),Vector3(19,32,19),"66d5bb",Vector3(PI/2,0,0))
			if h in [6,7]:
				part("s",Vector3(k*5,-10,26),Vector3(12,8,6),WHITE)
			if h in [9,15]:
				part("s",Vector3(k*15,14,25),Vector3(6,6,3),DARK)
	if h==17:
		part("s",Vector3(0,1,-3),Vector3(64,57,57),color)
		for k in [-1,1]:
			part("c",Vector3(k*21,21,0),Vector3(22,30,17),"492936",Vector3(0,0,-k*.37))
			part("c",Vector3(k*21,21,6),Vector3(14,19,12),"ffbaac",Vector3(0,0,-k*.37))
			part("s",Vector3(k*21,-4,19),Vector3(11,33,13),"dac4ba",Vector3(0,0,k*.12))
			part("s",Vector3(k*15,-6,25),Vector3(6,4,5),"ff9180")
		for j in range(-2,3):
			part("s",Vector3(7*j,12-abs(j)*.8,23),Vector3(12,17+sin(j*3.)*3,11),"e7d3c7",Vector3(0,0,.36))
		part("s",Vector3(0,21,16),Vector3(24,13,14),WHITE)
		for k in [-1,1]: part("s",Vector3(k*5,21,23),Vector3(3,4,3),DARK)
	if h in [0,6,7,1,8,14]: part("s",Vector3(0,-9,28),Vector3(7,4,4),DARK)
	if h in [1,6,12,16]:
		part("d",Vector3(0,10,0),Vector3(56,8,54),GOLD if h==1 else "2b8fc8")
		part("b",Vector3(0,10,26),Vector3(11,9,4),WHITE)
	if h==3:
		part("c",Vector3(0,21,-4),Vector3(53,38,47),color,Vector3(-.33,0,.22))
		part("s",Vector3(0,0,-15),Vector3(60,58,43),color)
	if h==8:
		part("c",Vector3(0,22,0),Vector3(52,37,49),color,Vector3(0,0,-.55))
		part("s",Vector3(14,36,0),Vector3.ONE*14,WHITE)
		part("d",Vector3(0,14,0),Vector3(60,10,56),WHITE)
	if h==11:
		part("d",Vector3(0,21,0),Vector3(47,4,44),"673220")
		part("r",Vector3(28,0,0),Vector3(24,67,24),WHITE,Vector3(PI/2,0,0))
		for k in 3: part("s",Vector3(k*7-7,28+k*3,0),Vector3(7,14,7),"ffc876")
	if h==13:
		part("b",Vector3(0,1,26),Vector3(50,17,10),DARK)
		for k in [-1,1]: part("b",Vector3(k*10,2,32),Vector3(5,11,2),"ff68ed",Vector3(0,0,-.5))
		part("s",Vector3(6,29,0),Vector3(11,28,12),color,Vector3(0,0,t*15 if form else -.75))
	if h==14: part("b",Vector3(0,15,19),Vector3(16,16,11),"7ae8ff",Vector3(0,0,.785))
	if h==15:
		part("c",Vector3(8,26,-4),Vector3(42,33,42),color,Vector3(0,0,-.72))
		part("s",Vector3(24,34,0),Vector3.ONE*10,GOLD)
	for k in [-1,1]:
		var lift=-skill*1.45-ult*1.8+stride*k*.35-atk*.4
		var sway=k*(.3-atk*.8) if melee else 0
		# 18 号 E 用左手控制装置，抬手到胸前才看得见装置本身；收招后随道具收起。
		if h==18 and k<0 and held.WeaponL: lift=-.35
		local_frame=trunk*pivot(Vector3(k*(21 if h>=17 else 19),8,0),Vector3(lift,sway,k*ult*.5))
		part("s",Vector3(0,-4,5),Vector3(14,17,21) if h<17 else Vector3(16,19,23),color)
		if h==19:
			part("d",Vector3(0,-4,12),Vector3(16,5,15),"fffdf8",Vector3(PI/2,0,0))
			part("s",Vector3(0,-5,17+atk*10),Vector3.ONE*13,"ffe2d8")
		elif h==20:
			part("d",Vector3(0,-4,12),Vector3(16,5,16),"fffaf2",Vector3(PI/2,0,0))
			part("s",Vector3(0,-5,18+atk*10),Vector3.ONE*15,"fffaf2")
		else:
			part("s",Vector3(0,-5,15+atk*10),Vector3.ONE*(22 if h==0 else 14),GOLD if h==0 else DARK)
		if h==2:
			for j in (2 if form else 1): part("b",Vector3(k*9,j*18-9,atk*17),Vector3.ONE*15,hair)
		if k<0 and h not in [5,7,17,18,19,20]: continue
		local_frame=local_frame*pivot(Vector3(0,-4,17+atk*9),Vector3(0,-k*.19,0))
		match h:
			17:
				if not (held.Weapon if k>0 else held.WeaponL): continue
				var reach=48 if k>0 else 29
				var turn=k*.48
				var tilt=-.55 if k>0 else -.85
				if k>0 and action==2 and phase<1:
					turn=lerpf(-1.15,1.3,phase) if combo!=2 else .0
					tilt=-.85+phase*1.55 if combo==0 else -.1
				if k<0 and action==3:
					turn=sin(t*30)*1.42
					tilt=1.55
				local_frame=local_frame*pivot(Vector3(0,1,atk*13 if combo==2 else 0),Vector3(tilt,turn,0))
				part("b",Vector3(0,0,3),Vector3(16,5,5),GOLD)
				part("b",Vector3(0,0,reach*.5+5),Vector3(6,4,reach),WHITE if not form else "ffbe33")
				part("b",Vector3(2,2,reach*.5+5),Vector3(2,2,reach),"ee8134")
				part("c",Vector3(0,0,reach+8),Vector3(6,10,4),WHITE,Vector3(PI/2,0,0))
			18:
				if k>0:
					if not held.Weapon: continue
					part("b",Vector3(0,0,7),Vector3(23,24,47),DARK)
					part("b",Vector3(0,0,25),Vector3(24,25,6),GOLD)
					part("b",Vector3(0,0,32),Vector3(24,24,6),"112d4a")
					part("b",Vector3(0,12,7),Vector3(7,3,28),"00ddff")
					for j in 9:
						part("b",Vector3(6*(j%3-1),6*(j/3-1),35),Vector3(4,4,3),"50f6ff")
					part("b",Vector3(0,0,46+atk*19),Vector3.ONE*10,"34dfff",Vector3(t,t,0))
				else:
					if not held.WeaponL: continue
					part("b",Vector3(0,-2,19),Vector3(25,28,8),"006fae")
					for j in [-1,0,1]:
						part("b",Vector3(j*6,-2,23),Vector3(1,21,1),WHITE)
						part("b",Vector3(0,j*6-2,23),Vector3(20,1,1),WHITE)
					part("b",Vector3(-7,-10,24),Vector3(6,5,1),"ff3947")
			19:
				if k>0:
					if not held.Weapon: continue
					var hsw=lerpf(-1.15,1.45,phase) if action==2 else (cast*2.2 if action==4 else 0.)
					local_frame=local_frame*pivot(Vector3(0,0,8),Vector3(hsw,0,0))
					part("b",Vector3(0,0,6),Vector3(6,36,6),"e998b9")
					part("b",Vector3(0,0,27),Vector3(36,27,34),"d7e0ea")
					part("b",Vector3(0,0,45),Vector3(40,8,38),"ffd15c")
					part("b",Vector3(0,0,35),Vector3(31,22,4),"f4f8fc")
					part("b",Vector3(0,0,46),Vector3(10,10,5),"55b9ff")
					part("s",Vector3(0,10,10),Vector3(8,6,6),"ff6fa8")
				else:
					if not held.WeaponL: continue
					var tsw=cast*1.1 if action==4 else 0.
					local_frame=local_frame*pivot(Vector3(0,0,8),Vector3(tsw,0,0))
					part("b",Vector3(0,0,5),Vector3(7,8,52),"e9b84a")
					part("b",Vector3(0,0,31),Vector3(15,6,5),"fff2b0")
					for j in [-1,0,1]:
						part("b",Vector3(j*6,0,58),Vector3(4,4,28),"ffd86b")
						part("c",Vector3(j*6,0,73),Vector3(5,5,11),"fff0b8",Vector3(PI/2,0,0))
			20:
				if not held.Weapon: continue
				part("s",Vector3(0,0,8),Vector3(16,16,16),"fbf7ee")
				part("c",Vector3(0,0,18),Vector3(10,10,10),"e2352e")
				part("b",Vector3(0,0,24+atk*8),Vector3(6,11,3),"ffd63b",Vector3(0,0,t*6))
			1:
				part("s",Vector3(0,3,6),Vector3.ONE*27,"ff8335")
				part("r",Vector3(0,3,6),Vector3(28,25,28),DARK,Vector3(.5,0,.55))
			4,12,16:
				var blade="ff4164" if h==4 else "8efcff"
				part("b",Vector3(0,0,5),Vector3(19,6,5),GOLD)
				part("b",Vector3(0,1,28),Vector3(9,6,43),blade)
				part("c",Vector3(0,1,53),Vector3(10,14,6),blade,Vector3(PI/2,0,0))
			5:
				if k<0:
					part("d",Vector3(0,8,2),Vector3(5,39,5),GOLD,Vector3(.25,0,.2))
					part("b",Vector3(-4,24,6),Vector3(27,14,13),"4ac7af",Vector3(0,0,.2))
					part("b",Vector3(-4,24,6),Vector3(11,17,16),DARK,Vector3(0,0,.2))
				else:
					part("d",Vector3(0,8,4),Vector3(5,41,5),"ab672c",Vector3(.32,0,-.3))
					part("d",Vector3(6,27,10),Vector3(10,8,9),GOLD)
					part("c",Vector3(9,37,13),Vector3(13,23,11),"35ffd0",Vector3(.32,0,-.3))
			14:
				part("d",Vector3(0,0,13),Vector3(5,50,5),GOLD,Vector3(PI/2,0,0))
				part("b",Vector3(0,2,35),Vector3(20,22,18),"8cfeff" if h==14 else DARK)
				part("d",Vector3(0,14,35),Vector3(23,5,23),GOLD)
			6: part("s",Vector3.ZERO,Vector3.ONE*21,"65bdff")
			7:
				if form:
					for j in 3: part("c",Vector3(j*5-5,0,9),Vector3(4,20,5),WHITE,Vector3(PI/2,0,0))
			9:
				part("b",Vector3(0,0,7),Vector3(27,12,34),"245486")
				part("b",Vector3(0,1,7),Vector3(25,8,35),WHITE)
				part("b",Vector3(0,8,7),Vector3(11,2,19),"ffc452")
			11: part("d",Vector3.ZERO,Vector3(18,21,18),WHITE)
			3,8,13:
				part("b",Vector3(0,3,12),Vector3(15,16,34),color)
				part("d",Vector3(0,3,32),Vector3(9,30,9),DARK,Vector3(PI/2,0,0))
				part("d",Vector3(0,3,48),Vector3(14,8,14),GOLD,Vector3(PI/2,0,0))
				if h==13: part("s",Vector3(0,4,24),Vector3.ONE*20,"ffabd9")
				if h==8: part("d",Vector3(0,15,8),Vector3(9,28,9),"92e7ff",Vector3(PI/2,0,0))
	if form and h==1:
		local_frame=body
		part("s",Vector3(0,31,0),Vector3(85,53,107),"544b7d")
		part("s",Vector3(0,42,30),Vector3(69,49,65),"4e9fc7")
		part("b",Vector3(0,74,0),Vector3(159,5,12),DARK,Vector3(0,t*20,0))
		part("d",Vector3(0,62,0),Vector3(10,23,10),GOLD)
	if form and h==2:
		local_frame=head
		part("r",Vector3(0,39,0),Vector3(75,64,75),"e292ff")
	local_frame=Transform3D.IDENTITY
	fade=1.0



const GLYPH={"0":["111","101","101","101","111"],"1":["010","110","010","010","111"]}
func _glyph(bit:int,center:Vector3,col:String):
	var rows=GLYPH["1" if bit else "0"]
	for r in 5:
		for c in 3:
			if rows[r][c]=="1":
				var pos=center+Vector3((c-1)*4.8,0,(r-2)*5.2)
				# 深色描边底板垫在笔画后，草地或亮色地形上也能读出空心 0 与 1。
				push("b",pos+Vector3(0,-1.0,0),Vector3(4.7,2.1,4.7),"07130f",Vector3.ZERO,.78)
				push("b",pos,Vector3(3.8,2.9,4.2),col,Vector3.ZERO,.98)

# 石页 Q 双石位置：两块石头相隔 180°、半径 58，随时间持续绕石页旋转并随他移动。
func rock_positions(p,t):
	var orbit=t*3.2
	var out=[]
	for j in [-1,1]:
		var ang=orbit+(PI if j>0 else 0.0)
		out.append(p+Vector2.RIGHT.rotated(ang)*58.0)
	return out

func team_color(i,me):
	return "73ff50" if i==me else ("42caff" if B.allied(i,me) else "ff535e")

func sync(view):
	var game=view.game
	var t=view.clock
	var me=view.me
	var a=game.players[me]
	cam.size=(1280/1.12)*view.warm_zoom()
	cam.position=at(view.camera())+cam.basis.z*2100
	var actors=PackedVector2Array()
	for b in game.players:
		var seen=b.dead==0 and game.visible(a,b)
		actors.append(b.p if seen else Vector2(-600,-600))
		if not seen: continue
		var p=view.hero_pos(b)
		if b.get("dummy",false):
			target_post(b,p,t)
			continue
		var c=team_color(b.id,me)
		var hiding=game.hidden(b)
		disk(p+Vector2(12,5),33,"160e2e",2.3,.52)
		var alt=float(b.get("alt",0.0))
		if b.hero==1 and alt>44.: disk(p,33,"160e2e",2.3,.52)
		disk(p,36,c,3,.44)
		ring(p,37,c,4)
		if b.hero==13 and b.ult>0: area(p,215,"ff46c9",t)
		if b.hero==12 and b.buff>0:
			area(p,150,"38ffe4",t)
			for k in (2 if b.ult>0 else 1):
				for j in 8:
					var q=p+Vector2.RIGHT.rotated(t*4+k*PI-j*.14)*91
					push("s",at(q,32+14*sin(t*5-j*.32)),Vector3.ONE*(22-2*j),"66edff" if k else "53e780")
		if b.hero==9 and b.ult>0:
			# 双石护体：两块石头一前一后绕石页持续环绕，位置每帧跟随本人；Q 挡伤结束（ult 归零）时一起收掉。
			var orbit=t*3.2
			var rps=rock_positions(p,t)
			for j in 2:
				var ang=orbit+(PI if j>0 else 0.0)
				var q=rps[j]
				var by=30.0+sin(t*5.0+ang)*5.0
				disk(q+Vector2(5,4),16,"160e2e",2.0,.4)
				push("b",at(q,by),Vector3(36,54,32),"8b92b8",Vector3(0,-ang+j*.35,.08*j))
				push("s",at(q,by+18),Vector3(11,9,9),"c9cee4",Vector3(0,t*2+j,0))
				push("s",at(q,by-5),Vector3(6,7,17),"5b6187",Vector3(0,ang*2+j,0),.9)
				ring(q,19,"ffd35e",3,.32)
		var phase=minf(1,b.time/[1.0,1.0,.32,.52,.75][b.action])
		# 17 号格挡姿态不再覆盖动作：buff 期间重新普攻时按最近一次实际释放的招式显示。
		hero(b.hero,p,b.aim,b.moving,t,b.action,phase,b.ult>0 or (b.hero==13 and b.buff>0),hiding or b.ghost>0,b.hit,1.0,b.form,b.hero==12 and b.buff>0,alt)
		if b.hero==13 and b.action==2 and phase<.9:
			var mz=p+b.aim*52
			push("s",at(mz,46),Vector3.ONE*(13+5*sin(t*66)),"ffe66b",Vector3(0,0,t*30),.85)
			push("s",at(mz+b.aim*8,46),Vector3.ONE*(7+3*sin(t*50)),"ff9f3a",Vector3(0,0,-t*20),.7)
		if b.hero==11 and b.ult>0:
			# 大招全程：多列「01010101」像素数字从高空持续降落到地面并扩散落地环，不依赖命中。
			var rain_spots=[Vector2(-255,-150),Vector2(125,-175),Vector2(-230,125),Vector2(175,130)]
			for si in rain_spots.size():
				var g2=p+rain_spots[si]
				var fall=fmod(t*(.52+.04*si)+si*.27,1.0)
				var yy=lerpf(238.,14.,fall)
				ring(g2,27,"6dff9c",3,.3+.18*sin(t*8+si))
				if fall>.82:
					var kk=(fall-.82)/.18
					ring(g2,24.+kk*58.,"c6ffd6",4,.42*(1.-kk))
					push("r",at(g2,2.0),Vector3(26.+kk*70.,14,26.+kk*70.),"7dff9c",Vector3.ZERO,.5*(1.-kk))
				for ci in 8:
					var bit=(ci+si)%2
					var cx=g2.x+(ci-3.5)*24.5
					var col="d8ffe4" if bit else "55ff9a"
					_glyph(bit,Vector3(cx,yy,g2.y),col)
				# 落地面留一圈数字残影，表明落点位置
				push("s",at(g2+Vector2(0,2),1.2),Vector3(9,2,9),"8dffae",Vector3.ZERO,.45)
		if b.hero==20:
			# 客户端快照没有 extra，只从 ball_n 读取绘制数量；本地则按 extra.balls 剩余时间过滤。
			var ball_n=0
			var ex=b.get("extra",{})
			if ex is Dictionary and ex.has("balls") and ex["balls"] is Array:
				for e in ex["balls"]:
					if float(e)>game.elapsed: ball_n+=1
			else:
				ball_n=int(b.get("ball_n",0))
			for bi in ball_n:
				var ang=t*3.2+TAU*float(bi)/float(maxi(1,ball_n))
				var q=p+Vector2.RIGHT.rotated(ang)*62
				var by=42+sin(t*7+float(bi)*1.9)*6
				push("s",at(q,by),Vector3.ONE*15,"8df3ff",Vector3(t+bi*.7,t+bi,0))
				push("r",at(q,by),Vector3(19,19,19),"ffd257",Vector3(t*2+bi,t,0),.65)
				push("s",at(q,by),Vector3.ONE*7,WHITE,Vector3.ZERO,.8)
		if b.hero==19 and b.ult>0: ring(p,150,"ffd35e",5,.5)
		if b.locked>0:
			for j in 4:
				push("b",at(p+Vector2(33 if j%2 else -33,33 if j>1 else -33),34),Vector3(3,68,3),"45ecff")
		if b.hero==17:
			if b.ult>0: ring(p,48,"ffab36",8)
			if b.buff>0:
				for j in 21:
					var q=p+b.aim.rotated(-PI/2+j*PI/20)*115
					push("s",at(q,25+sin(t*18+j*.2)*9),Vector3.ONE*12,"ffcf60" if j%2 else WHITE)
		if b.safe>0 or b.shield>0: push("s",at(p,37),Vector3.ONE*96,"93e5ff",Vector3.ZERO,.17)
		if b.action==2 and phase<.8 and b.hero in [0,4,5,7,9,12,14,16,17,19]:
			for j in 7:
				var d=b.aim.rotated(-1.2+phase*3.1-j*.105)
				push("s",at(p+d*77,31),Vector3.ONE*(13-j),R.TINT[b.hero])
	lawn.set_shader_parameter("actors",actors)
	for s in game.shots:
		var h=game.players[s[2]].hero
		var dir=s[1].normalized()
		var p=s[0]
		var c=R.TINT[h]
		var y=41+5*s[3]
		var size=9+s[3]*3
		if s[6]=="missile":
			# AGM-114K：细长弹体、橄榄灰涂装、黄棕识别带、X 形前翼与尾翼、尾焰。
			var yy=y+float(s[8].get("alt",0.0))
			disk(p,12,"0b0a18",2.,.35)
			local_frame=pivot(at(p,yy),Vector3(0,atan2(dir.x,dir.y),0))
			push("d",Vector3.ZERO,Vector3(5,5,34),"6e735f",Vector3(PI/2,0,0))
			push("s",Vector3(0,0,17),Vector3(6,6,10),"2a2f2a")
			push("d",Vector3(0,0,-8),Vector3(6.4,6.4,5),"d8a23c",Vector3(PI/2,0,0))
			push("d",Vector3(0,0,4),Vector3(7,7,4),"8c7a3a",Vector3(PI/2,0,0))
			for j in 2:
				push("b",Vector3(0,0,13),Vector3(20,1.6,5),"20242a",Vector3(0,j*PI/4,0))
				push("b",Vector3(0,0,-14),Vector3(16,1.6,4),"20242a",Vector3(0,j*PI/4,0))
			var fl=10.+6.*sin(t*40)
			push("s",Vector3(0,0,-21-fl*.5),Vector3(7,7,fl),"ffd35e")
			push("s",Vector3(0,0,-21-fl*1.2),Vector3(4,4,fl*1.2),"ff7b2e")
			push("s",Vector3(0,0,-21-fl*2.),Vector3(2,2,fl*1.5),"fff3b0",Vector3.ZERO,.5)
			local_frame=Transform3D.IDENTITY
			continue
		disk(p,10,DARK,2,.4)
		local_frame=pivot(at(p,y),Vector3(0,atan2(dir.x,dir.y),0))
		if h==13:
			for k in [-1,1]: push("s",Vector3(k*4,0,0),Vector3(11,13,16),c,Vector3(0,-k*.55,0))
		elif h==11 and s[6] in ["bean","code"]:
			# 中间带槽的咖啡豆。
			var bsize=1.25 if s[6]=="bean" else .8
			push("s",Vector3.ZERO,Vector3(27,17,16)*bsize,"a8632f",Vector3(t*5+.4,0,t*3))
			push("d",Vector3(0,0,1),Vector3(4.5,4.5,19)*bsize,"3d2113",Vector3(t*5+.4,0,t*3))
			push("d",Vector3(0,8,0),Vector3(2.4,2.4,17)*bsize,"e2a95f",Vector3(t*5+.4,0,t*3))
		else:
			push("b" if h in [14,18] else "s",Vector3.ZERO,Vector3.ONE*size*2,c,Vector3(t*8,0,t*7))
			if h==1: push("r",Vector3.ZERO,Vector3(size*2.2,20,size*2.2),DARK,Vector3(t*6,0,.4))
		push("s",Vector3(0,4,3),Vector3.ONE*size,WHITE)
		for j in 3: push("s",Vector3(0,0,-11-j*7),Vector3(11-j*3,10-j*3,18),c,Vector3.ZERO,.75-j*.18)
		local_frame=Transform3D.IDENTITY
	for o in game.objects:
		if o.type in ["void","burn","blood"] and not game.visible(a,game.players[o.id]): continue
		var h=game.players[o.id].hero
		var c=R.TINT[h]
		var p=o.p
		var y=18+sin(t*4)*5
		if h==18:
			construction(o,t,B.allied(o.id,me))
			continue
		match o.type:
			"shadow","echo": hero(h,p,Vector2.RIGHT,true,t,0,1,false,true,0,.79)
			"cube":
				push("b",at(p,26),Vector3.ONE*49,[WHITE,GOLD,"64ffe5"][o.stage-1],Vector3(0,t*.5,0))
				ring(p,32,c)
			"cat","tiger","egg":
				var f=1.25 if o.type=="tiger" else .82
				push("s",at(p,y),Vector3(34,39,32)*f,c)
				for k in [-1,1]:
					push("s",at(p+Vector2(k*6,11)*f,y+9*f),Vector3(5,7,6)*f,DARK)
					if h==6: push("c",at(p+Vector2(k*11,0)*f,y+17*f),Vector3(13,19,14)*f,c)
			"light","burn": push("s",at(p,y),Vector3.ONE*12,c)
			"ring": ring(p,32,c,9)
			_:
				area(p,o.r,c,t)
				if o.type=="void": push("s",at(p,34),Vector3.ONE*70,DARK)
				if o.type=="rain": push("b",at(p,145-fmod(t*300,142)),Vector3.ONE*25,c,Vector3(t,0,t))
	for f in game.effects:
		var c=R.TINT[f[3]]
		if f.size()>5:
			var mid=(f[0]+f[5])*.5
			var d=f[0].direction_to(f[5])
			push("b",at(mid,32),Vector3(11,11,maxf(2,f[0].distance_to(f[5]))),c,Vector3(0,atan2(d.x,d.y),0))
		else:
			var r=maxf(5,f[2]*(1-f[1]/f[4]))
			ring(f[0],r,c,6,clampf(f[1]/f[4],.07,.96))
			for j in 6:
				push("c",at(f[0]+Vector2.RIGHT.rotated(j*TAU/6)*r,11+20*sin(PI*f[1]/f[4])),Vector3(9,19,9),c,Vector3(.4,j,0))
	flush()

# 训练场木桩与移动靶：不渲染角色模型，改用带靶心的木质立柱。
func target_post(b,p,t):
	var hurt=b.hit>.07
	var body="fff8de" if hurt else ("c98f43" if b.kind==1 else "9d6fd0")
	var band="ffd166" if b.kind==1 else "6fe9ff"
	disk(p+Vector2(13,8),38,"160e2e",2.2,.48)
	push("d",at(p,4),Vector3(66,10,66),"4c3427")
	push("d",at(p,12),Vector3(50,14,50),"63708f")
	push("d",at(p,58),Vector3(22,96,22),body)
	# 竖向靶板只做背板与边框，靶心圆环由 UI 层按屏幕坐标绘制，保证任何镜头下都清晰。
	push("b",at(p,84),Vector3(58,58,6),body)
	push("b",at(p,84),Vector3(64,64,3),"3b2a1c")
	for k in [-1,1]:
		push("b",at(p+Vector2(k*31,2),84),Vector3(5,58,7),band)
	push("c",at(p,124),Vector3(15,12,15),band)
	if b.hit>0: ring(p,44,"fff8de",8,clampf(b.hit/0.13,.2,.9))
	if b.kind==2:
		for j in 3:
			push("s",at(p+Vector2.RIGHT.rotated(t*2+j*TAU/3)*48,12),Vector3.ONE*7,band,Vector3.ZERO,.7)
		push("r",at(p,6),Vector3(52,52,52),band,Vector3.ZERO,.5)

func area(p,r,c,t):
	disk(p,r,c,3,.18)
	ring(p,r,c,5,.75)
	for i in 10:
		var q=p+Vector2.RIGHT.rotated(t+i*TAU/10)*r*.94
		push("c",at(q,11),Vector3(11,25+10*sin(t*6+i),11),c,Vector3(0,i,.24))

func construction(o,t,friendly):
	var cyan="40eaff" if friendly else "ff607d"
	var p=o.p
	var age=o.get("age",o.get("fraction",0.))
	match o.type:
		"expired":
			push("b",at(p,21),Vector3(51,42,51),"ff4053",Vector3.ZERO,.67+.24*sin(t*41))
		"floor","plan","site":
			var width=o.r*2
			var n=9 if o.type=="site" else 3
			push("b",at(p,3),Vector3(width,1,width),cyan,Vector3.ZERO,.14)
			for i in n+1:
				var d=width*i/n-o.r
				var line=4 if i==0 or i==n else 1
				push("b",at(p+Vector2(d,0),5),Vector3(line,2,width),cyan)
				push("b",at(p+Vector2(0,d),5),Vector3(width,2,line),cyan)
			if o.type=="plan":
				push("b",at(p,maxf(6,152-age*400)),Vector3(width,10,width),cyan,Vector3.ZERO,.5)
		"giant":
			var y=60+sin(t*6)*5
			push("b",at(p,y),Vector3(75,78,64),"17426e")
			push("b",at(p,y+46),Vector3(60,51,59),DARK)
			push("b",at(p,y+48)+Vector3(0,0,29),Vector3(47,12,6),cyan)
			push("b",at(p,y+76),Vector3(62,9,60),GOLD)
			for k in [-1,1]:
				push("b",at(p+Vector2(k*56,4),y+sin(t*6)*k*14),Vector3.ONE*39,cyan)
				push("b",at(p+Vector2(k*24,0),14),Vector3.ONE*30,"227cae")
		"drop","slam":
			disk(p,o.r,cyan,6,.28)
			ring(p,o.r,cyan,8)
			if o.type=="drop": push("b",at(p,maxf(12,185-age*500)),Vector3.ONE*49,cyan,Vector3(t,0,0))
		_:
			var y=75 if o.type=="pillar" else 46
			push("b",at(p,y*.5),Vector3(51,y,51),"14598c" if friendly else "8c3158")
			push("b",at(p,y),Vector3(50,5,50),cyan)
			push("b",at(p,y+3),Vector3(33,4,33),DARK)
			push("b",at(p,y+6),Vector3(18,4,18),cyan,Vector3(0,.785,0))
	var hp=o.get("hp",o.get("life",0))
	if hp>0:
		var top=151 if o.type=="giant" else (90 if o.type=="pillar" else 62)
		var width=48.*hp/(1550. if o.type=="giant" else 180.)
		push("b",at(p,top),Vector3(52,4,7),DARK)
		push("b",at(p,top+3),Vector3(width,4,5),cyan)
