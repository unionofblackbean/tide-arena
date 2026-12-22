extends "res://combat_fx.gd"

const B=preload("res://battle.gd")
const R=preload("res://roster.gd")
var cam=Camera3D.new()
const Terrain=preload("res://terrain.gd")
var landscape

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
	landscape=Terrain.new()
	add_child(landscape)
	landscape.build()
	stage=true
	for i in 6:
		var p=B.SPAWN[i]
		ring(p,52,"ff7d8a" if i%2 else "59c6ff")
		ring(p,42,"c2ccc7")
	flush()
	stage=false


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

# 21 号 Q：大运重卡（蓝驾驶室、红橙货斗、黄色保险杠与车灯），角色站在货斗中央随车冲撞。
func truck_model(p,aim,t,live=true,scale=1.0,base_y=0.0):
	var yaw=atan2(aim.x,aim.y)
	var bob=sin(t*30.)*1.6 if live else 0.0
	local_frame=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),at(p,base_y+bob))
	var tire="171522"; var hub="ffd35e"; var cab="2f86e8"; var cab_hi="69bcff"
	var bed="f05c3b"; var bed_hi="ff8660"; var trim="ffd35e"; var glass="a6ecff"
	part("b",Vector3(0,21,-4),Vector3(52,10,104),"24263b")
	part("b",Vector3(0,29,-18),Vector3(58,5,64),bed)
	part("b",Vector3(-27,38,-18),Vector3(6,18,64),bed)
	part("b",Vector3(27,38,-18),Vector3(6,18,64),bed)
	part("b",Vector3(0,38,-49),Vector3(58,18,6),bed_hi)
	part("b",Vector3(0,47,-49),Vector3(62,5,8),trim)
	for k in [-1,1]:
		part("b",Vector3(k*30.5,38,-18),Vector3(1.4,6,50),trim)
	part("b",Vector3(0,34,34),Vector3(52,34,34),cab)
	part("b",Vector3(0,52,32),Vector3(48,8,28),cab_hi)
	part("b",Vector3(0,41,51.5),Vector3(42,17,3),glass)
	for k in [-1,1]:
		part("b",Vector3(k*26.5,42,36),Vector3(2,14,18),glass)
		part("b",Vector3(k*18,30,52),Vector3(10,8,3),"ffe66b")
		part("b",Vector3(k*25,52,19),Vector3(6,22,6),"454a66")
		part("b",Vector3(k*25,64,19),Vector3(7,4,7),"d4dced")
	part("b",Vector3(0,27,52.5),Vector3(28,10,3),"22253a")
	for j in [-1,0,1]: part("b",Vector3(j*8,27,54.4),Vector3(4,9,1.5),trim)
	part("b",Vector3(0,20,53),Vector3(58,7,7),cab_hi)
	part("b",Vector3(0,22,-54),Vector3(56,6,6),"24263b")
	for k in [-1,1]:
		for z in [-34.0,10.0,44.0]:
			part("s",Vector3(k*30.5,15,z),Vector3(20,30,30),tire)
			part("s",Vector3(k*38.5,15,z),Vector3(5,13,13),hub)
			part("s",Vector3(k*41.5,15,z),Vector3(2,5,5),tire)
	if live:
		for k in [-1,1]:
			push("s",Vector3(k*18,30,68+sin(t*28)*3),Vector3(11,13,22),"fff2a8",Vector3.ZERO,.35)
			push("s",Vector3(k*18,30,25),Vector3(7,7,7),"ff6969",Vector3.ZERO,.85)
	local_frame=Transform3D.IDENTITY

func whip_trace(p,aim,phase,t):
	var fade=clampf(sin(PI*clampf(phase,0.,1.))+.25,0.,1.)
	var head=-1.25+phase*2.35
	for k in 5:
		var d=aim.rotated(head-k*0.12)
		stroke3(at(p+d*52.0,45.0-k*1.5),at(p+d*172.0,25.0-k*1.0),maxf(2.0,9.0-k*1.4),"d890ff" if k%2 else "f4dcff",fade*(1.-k*.15))
	var tip=p+aim.rotated(head)*172.0
	push("s",at(tip,26),Vector3.ONE*(13+8*absf(sin(phase*PI*2))),"ffe9a8",Vector3(t*5,t*3,0),.85*fade)
	ring(p+aim*90,46,"c987ff",3,.35*fade)

func hero(h,p,aim,walk,t,action,phase,form,hidden,hit,scale_factor=1.0,combo=0,sheathed=false,alt_=0.0,state={}):
	puppets.preview=preview_only
	if not (h==1 and alt_>=40.0 and not preview_only):
		puppets.pose(self,h,p,aim,walk,t,action,phase,form,hidden,hit,scale_factor,sheathed,combo,state,alt_)
	if form and h==2:
		ring(p,34,"e292ff",96)
	if h==1 and (form or alt_>0.5):
		fade=.85 if hidden else 1.
		aircraft(p,aim,t,alt_,form)
		fade=1.
	if preview_only and h==21 and form:
		truck_model(p,aim,t,false,.68,2.0)

const GLYPH={"0":["111","101","101","101","111"],"1":["010","110","010","010","111"]}
func _glyph(bit:int,center:Vector3,tangent:Vector3,col:String):
	var rows=GLYPH["1" if bit else "0"]
	for r in 5:
		for c in 3:
			if rows[r][c]=="1":
				var pos=center+tangent*(c-1)*3.6+Vector3.UP*(2-r)*3.8
				push("x",pos,Vector3(3.2,3.4,3.2),col,Vector3.ZERO,.92)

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
	cam.size=(1280/1.12)*view.warm_zoom()*view.zoom_pull()
	cam.position=at(view.camera())+cam.basis.z*2100
	# 打击震屏：直接偏移相机基向量，按 view.shake 衰减，不需要额外节点。
	if view.shake>0.02:
		var amp=minf(view.shake,24.)
		cam.position+=cam.basis.x*(sin(t*96.)*amp)+cam.basis.y*(cos(t*73.)*amp*.72)
	# 场地机关画在最底层：减速泥沼 + 跳板，位置与服务端共用同一份常量。
	for z in B.SLOW_ZONES: mud_field(z.p,z.r,t)
	for pad in B.JUMPS:
		var hot=0.0
		for b in game.players:
			if b.dead==0 and b.p.distance_squared_to(pad.p)<B.JUMP_R*B.JUMP_R*1.6: hot=1.0
		jump_field(pad.p,pad.p.direction_to(pad.to),t,hot)
	var actors=PackedVector2Array()
	for b in game.players:
		var seen=b.dead==0 and game.visible(a,b)
		actors.append(b.p if seen else Vector2(-600,-600))
		if not seen: continue
		var p=view.hero_pos(b)
		if b.get("dummy",false):
			target_post(b,p,t)
			if b.freeze>0.: ice_prison(p,t)
			continue
		var c=team_color(b.id,me)
		var hiding=game.hidden(b)
		disk(p+Vector2(12,5),33,"160e2e",2.3,.52)
		var alt=float(b.get("alt",0.0))
		if b.hero==1 and alt>44.: disk(p,33,"160e2e",2.3,.52)
		if alt>4.0: ring(p,27.+18.*(1.-clampf(alt/150.,0.,1.)),"e8d7ff",2,.40)
		disk(p,36,c,3,.44)
		ring(p,37,c,4)
		# 踩在减速泥沼里：脚下持续冒泥泡，一眼能看出「这里走得慢」。
		if game.mud_at(b.p)!=null:
			ring(p,30.,"8f7a55",2.6,.24+.1*sin(t*3.4))
			for k in 3:
				var ma=t*1.4+k*TAU/3.
				var mq=p+Vector2.RIGHT.rotated(ma)*22.
				var mb=.5+.5*sin(t*3.+k*2.1)
				push("s",at(mq,8.+mb*7.),Vector3(9.+mb*5.,7.+mb*6.,9.+mb*5.),"6b5847",Vector3(0,ma,0),.55)
		var puppet_t=float(b.get("puppet",0.0))
		if puppet_t>0.0:
			ring(p,45,"c56dff",4,.55+.2*sin(t*9.))
			for k in 3: push("s",at(p+Vector2.RIGHT.rotated(t*2.4+k*TAU/3.)*26.,80.+sin(t*6.+k)*4.),Vector3.ONE*6,"e7b8ff",Vector3.ZERO,.8)
			var master_id=int(b.get("puppet_by",-1))
			if master_id>=0 and master_id<game.players.size() and game.visible(a,game.players[master_id]):
				var mp=view.hero_pos(game.players[master_id])
				stroke3(at(p,40.),at(mp,40.),3.5,"d284ff",.45+.2*sin(t*8.))
		if float(b.get("flat",0.0))>0.0:
			for k in 4: push("s",at(p+Vector2.RIGHT.rotated(t*3.2+k*TAU/4.)*33.,14.+7.*sin(t*8.+k)),Vector3.ONE*7,"ffe178",Vector3.ZERO,.85)
		if b.hero==13 and b.ult>0: sound_wall(p,215.,t)
		if b.hero==12 and b.buff>0:
			ring(p,150.,"80e8b2",4.,.32)
			for k in (2 if b.ult>0 else 1):
				dragon_model(p,t*4.+k*PI,t,k)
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
		var attack_span=.46 if b.hero in [9,10,19] else .32
		var phase=minf(1,b.time/[1.0,1.0,attack_span,.52,.75][b.action])
		if b.charge>0. and b.action==2:
			phase=.27+.32*(1.-b.charge/b.charge_len)
			frost_charge(p,b.cast_aim,(phase-.27)/.32)
		if b.freeze>0.: ice_prison(p,t)
		if b.hero==3 and b.ult>0.:
			for j in 4:
				flames(p+Vector2.RIGHT.rotated(j*TAU/4.+t*.5)*29.,8.,37.,t+j)
		var actor_aim=b.cast_aim if b.roll>0. or (b.action==2 and phase<1. and b.hero!=13) else b.aim
		# 17 号格挡姿态不再覆盖动作：buff 期间重新普攻时按最近一次实际释放的招式显示。
		hero(b.hero,p,actor_aim,b.moving,t,b.action,phase,b.ult>0 or (b.hero==13 and b.buff>0),hiding or b.ghost>0 or b.stealth,b.hit,1.0,b.form,b.hero==12 and b.ult>0,alt,b)
		if b.hero==21:
			if b.action==3 and phase<1.0: whip_trace(p,actor_aim,phase,t)
			if b.ult>0.0: ring(p,58.,"ffd35e",3,.4)
		if b.hero==13 and b.action==2 and phase<.9:
			var mz=p+b.aim*52
			push("s",at(mz,46),Vector3.ONE*(13+5*sin(t*66)),"ffe66b",Vector3(0,0,t*30),.85)
			push("s",at(mz+b.aim*8,46),Vector3.ONE*(7+3*sin(t*50)),"ff9f3a",Vector3(0,0,-t*20),.7)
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
		if b.safe>0 or (b.shield>0 and b.hero!=4): push("s",at(p,37),Vector3.ONE*96,"93e5ff",Vector3.ZERO,.17)
		if b.action==2 and phase>.28 and phase<.83:
			attack_trace(b,p,actor_aim,phase)
	landscape.set_actor_positions(actors)
	for s in game.shots:
		var h=game.players[s[2]].hero
		var dir=s[1].normalized()
		var p=s[0]
		var c=R.TINT[h]
		var y=41+5*s[3]
		var size=9+s[3]*3
		if s[6] in ["missile","raid_rocket"]:
			rocket(p,dir,float(s[8].get("alt",0.))+8.,t)
			continue
		var kind=s[6]
		if kind=="pancake":
			var pk=B.DIRTY_PANCAKE_SCALE
			disk(s[0],16.0*pk,"160e2e",2.4,.30)
			local_frame=pivot(at(s[0],34.5+3.5*pk+5.*sin(t*14.)),Vector3(0,atan2(dir.x,dir.y),0))
			local_frame=local_frame*pivot(Vector3.ZERO,Vector3(.25*sin(t*9.),t*12.,.25*cos(t*11.)))
			push("s",Vector3.ZERO,Vector3(31,7,25)*pk,"ff6f2b")
			push("s",Vector3(0,2.4,0)*pk,Vector3(25,4.5,19.5)*pk,"ff9d46")
			for i in 9:
				var sa=t*2.+i*2.3
				var sr=2.2+float(i%3)*2.4
				push("s",Vector3(cos(sa)*sr*2.2,5.4,sin(sa)*sr*1.5)*pk,Vector3(3.6,1.6,4.2)*pk,"ffe14a",Vector3(0,sa,0))
			for j in 3:
				push("s",Vector3(sin(t*17+j)*7,-3,-20-j*8)*pk,Vector3(5-j,4,7)*pk,"ffd76a",Vector3(0,t*4+j,0),.55-j*.12)
			local_frame=Transform3D.IDENTITY
			continue
		if kind in ["basketball","yarn","flame","chicken","ice","lantern"] or (h==2 and kind in ["a","echo"]):
			y+=float(s[8].get("alt",0.))
			disk(p,11,DARK,2,.36)
			local_frame=pivot(at(p,y),Vector3(0,atan2(dir.x,dir.y),0))
			match kind:
				"basketball","yarn": ball_model(t,kind=="basketball")
				"flame":
					push("s",Vector3(0,0,4),Vector3(16,15,24),"ffe391")
					for i in 4:
						var f=sin(t*34.+i*2.1)
						push("c",Vector3(f*6,f*5,-9-i*7.),Vector3(14-i*2.,24.,14-i*2.),"f95030" if i>1 else "ff903f",Vector3(-PI/2.,.16*f,.35*f),.83-i*.12)
				"chicken":
					local_frame=local_frame*pivot(Vector3.ZERO,Vector3(t*11.,0,.4*sin(t*10.)))
					chicken_model()
				"ice":
					push("i",Vector3.ZERO,Vector3(19,42,20),"84dfff",Vector3(PI/2,0,t*11.),.91)
					push("i",Vector3(0,1,0),Vector3(8,26,9),"effcff",Vector3(PI/2,0,t*11.))
					for i in 4:
						push("i",Vector3(sin(t*15.+i)*8.,cos(t*13.+i)*6.,-18.-i*8.),Vector3(5,7,5),"bcf7ff",Vector3(t,i,0),.67-i*.11)
				"lantern":
					local_frame=local_frame*pivot(Vector3.ZERO,Vector3(t*6.,t*3.,.17))
					lantern_model()
				_:
					for i in 4:
						var angle=t*13.+i*TAU/4.
						push("i",Vector3(cos(angle)*(6.+i),sin(angle)*(6.+i),-i*7.),Vector3(7,25.-i*3.,7),"a49dff" if i%2 else "d9b7ff",Vector3(PI*.5,0,angle),.98-i*.13)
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
		push("s",Vector3(0,4,3),Vector3.ONE*size,WHITE)
		for j in 3: push("s",Vector3(0,0,-11-j*7),Vector3(11-j*3,10-j*3,18),c,Vector3.ZERO,.75-j*.18)
		local_frame=Transform3D.IDENTITY
	for o in game.objects:
		if o.type in ["hp","armor"]:
			item_pickup(o.p,o.type,float(o.get("fraction",0.0)),float(o.get("life",0.0))/100.0,t)
			continue
		if o.type in ["void","burn","blood"] and not game.visible(a,game.players[o.id]): continue
		var h=game.players[o.id].hero
		var c=R.TINT[h]
		var p=o.p
		var y=18+sin(t*4)*5
		if o.type=="truck":
			var tdir=o.get("dir",Vector2.DOWN)
			disk(p+Vector2(8,5),56,"100b22",2.4,.5)
			for k in 3:
				var dq=p-tdir*(56.+k*17.+18.*fposmod(t*3.2+k*.37,1.))
				push("s",at(dq+Vector2(sin(t*9.+k)*10.,0),9.+7.*k),Vector3(13.+k*3.,10.+k*2.,13.+k*3.),"d9c8e6",Vector3(0,t*3.+k,0),.24-k*.05)
			ring(p,56.+.8*sin(t*18.),"ffd35e",3,.42)
			truck_model(p,tdir,t,true,1.0,0.0)
			continue
		if h==18:
			construction(o,t,B.allied(o.id,me))
			continue
		match o.type:
			"shadow","echo": hero(h,p,Vector2.RIGHT,true,t,0,1,false,true,0,.79)
			"cube":
				var age=o.get("age",o.get("fraction",0.))
				push("x",at(p,25),Vector3.ONE*50,"fff8ee")
				var f=clampf(age/1.25,0.,1.)
				ring(p,44.,"fff4cd",4,.44+.25*sin(t*(10.+f*26.)))
				push("x",at(p,52),Vector3(41.*(1.-f),3.,7.),"ffb36e")
			"cat","tiger":
				cat_model(p,o.get("dir",Vector2.DOWN),t+o.id*.4,o.type=="tiger")
			"egg":
				var owner=game.players[o.id]
				if game.visible(a,owner): p+=view.hero_pos(owner)-owner.p
				disk(p,16,"6e4524",3.5,.53)
				push("s",at(p,38.+sin(t*6.)*3.),Vector3(28,35,28),"fff4b9")
				push("s",at(p+Vector2(1,3),34.+sin(t*6.)*3.),Vector3(14,13,12),"ffad48")
				ring(p,19.,"ffe580",33.,.52)
			"light","burn": push("s",at(p,y),Vector3.ONE*12,c)
			"ring":
				var age=o.get("age",o.get("fraction",0.))
				var flight=clampf(age/.45,0.,1.)
				var ht=24.+sin(flight*PI)*53.
				var tilt=Vector3(.65*flight+(1.-flight)*sin(t*28.),t*7. if flight<1. else .7,0)
				push("r",at(p,ht),Vector3(69,12,69),"6e9ade",tilt)
				push("r",at(p,ht+4),Vector3(66,8,66),"d3edff",tilt,.88)
				disk(p,24,"263257",3,.38)
			"raid":
				var dir=o.get("dir",Vector2.DOWN)
				for side in [-1,1]:
					var edge=p+dir.orthogonal()*o.r*side
					stroke3(at(edge,5),at(edge+dir*610.,5),4.,"ffbd79",.78)
			"fire": fire_field(p,o.r,t)
			"blood":
				if o.r<250.: hexagram(p,o.r,t)
			"ice_box":
				square_frame(p,o.r,2.*o.r,"9beaff",.21)
				for side in [-1,1]:
					for i in 4:
						var d=Vector2.RIGHT.rotated(i*PI/2.)
						var q=p+d*o.r+d.orthogonal()*o.r*.68*side
						push("i",at(q,21),Vector3(19,48,18),"b3f9ff",Vector3(0,t*.8,0),.65)
			"rain":
				square_frame(p,o.r,132.,"69f4b6",.16)
				var age=o.get("age",o.get("fraction",0.))
				for side in 4:
					var d=Vector2.RIGHT.rotated(side*PI/2.)
					var tangent=d.orthogonal()
					for col in 6:
						for row in 4:
							var q=p+d*(o.r+2.)+tangent*((col-2.5)*27.)
							var height=12.+fposmod(28.*row-42.*age+4.*col,112.)
							_glyph((col+row+side)%2,at(q,height),at(tangent),"b7ffd4" if row%2 else "40eeaa")
			"void":
				area(p,o.r,"a37eff",t)
				push("s",at(p,28),Vector3(82,53,82),"211845")
				for i in 3:
					push("r",at(p,26.+i*4.),Vector3.ONE*(98.+i*42.),"9e72ff",Vector3(.12+i*.12,t*4.,.31),.61-i*.13)
			_: area(p,o.r,c,t)
	for f in game.effects:
		var c=R.TINT[f[3]]
		var progress=1.-f[1]/f[4]
		if f.size()>5 and f[5] is String:
			if f[5]=="smoke":
				smoke(f[0],f[2],progress,t,c)
			elif f[5]=="launch":
				var lc=f[0]
				for k in 3:
					var la=t*2.+k*TAU/3.
					var lq=lc+Vector2(cos(la)*30.,sin(la)*17.)
					stroke3(at(lq,30.+20.*progress),at(lq+Vector2(0,-26.-22.*progress),35.),5.,"ffd76a",.85*(1.-progress))
				ring(lc,44.+progress*36.,"ffcf55",5.,.7*(1.-progress))
			elif f[5]=="flatten":
				var fc=f[0]
				ring(fc,44.+progress*34.,"ffb13b",6.,.8*(1.-progress))
				for k in 4:
					var fa=progress*3.+k*TAU/4.
					var fq=fc+Vector2.RIGHT.rotated(fa)*(24.+progress*38.)
					push("c",at(fq,14.+12.*sin(PI*progress)),Vector3(11,9,11),"ffe08a",Vector3(0,fa,0),.8*(1.-progress*.6))
			elif f[5]=="impact":
				impact(f[0],float(f[2]),progress,t,c,float(f[6]),int(f[7])>0)
			elif f[5]=="cast":
				cast_flare(f[0],float(f[2]),progress,t,c,int(f[6]))
			elif f[5]=="heal" or f[5]=="armor":
				pickup_fx(f[0],progress,t,f[5]=="heal")
			elif f[5]=="pad":
				pad_burst(f[0],progress,t)
			elif f[5]=="land":
				land_puff(f[0],progress,t)
			elif f[5]=="mud":
				mud_splash(f[0],54.,progress,t)
			elif f[5]=="kill":
				kill_burst(f[0],float(f[2]),progress,t,c,int(f[6]))
			elif f[5]=="fangs":
				var lift=sin(PI*progress)
				var p=f[0]
				var dir=f[6]
				local_frame=pivot(at(p),Vector3(0,atan2(dir.x,dir.y),0))
				for side in [-1,1]:
					push("x",Vector3(side*9,5.,0),Vector3(8,9,30),"40303c")
					push("c",Vector3(side*9,13.+20.*lift,0),Vector3(15,42.*lift+2.,21),"edf0dd",Vector3(side*.19,0,side*.24))
					push("c",Vector3(side*14,8.+13.*lift,-10),Vector3(11,29.*lift+2.,16),"a7b2ac",Vector3(-.31,0,side*.41))
				local_frame=Transform3D.IDENTITY
		elif f.size()>5:
			if f[3]==21:
				stroke3(at(f[0],34.),at(f[5],34.),10.*(1.-progress)+3.,"b76bff",.75*(1.-progress*.5))
				stroke3(at(f[0],34.),at(f[5],34.),3.,"f3dcff",.9*(1.-progress*.5))
			elif f[3]==8:
				var width=(25. if f.size()>6 and f[6] else 15.)*(1.-progress*.8)
				stroke3(at(f[0],42.),at(f[5],42.),width*1.9,"64d7ef",.32*(1.-progress))
				stroke3(at(f[0],42.),at(f[5],42.),width,"bdfcff",.8*(1.-progress))
				stroke3(at(f[0],42.),at(f[5],42.),width*.22,"efffff",.92*(1.-progress))
			else:
				stroke3(at(f[0],32.),at(f[5],32.),11.,c)
		else:
			pulse_fx(f[0],float(f[2]),progress,t,c)
	# 单机/房主本机：道具直接读 battle.items；联机客户端从 scenery 里读（id 为 -1）。
	for it in game.items:
		item_pickup(it.p,it.kind,it.age,it.ttl,t)
	flush()

# 血包/护甲在地面上的样子：全息底座 + 光柱 + 悬浮图标，快消失时闪烁提醒。
func item_pickup(p,kind,age,ttl,t):
	var heal=kind=="hp"
	var main="5ef2a0" if heal else "6fc4ff"
	var pale="dcffef" if heal else "dcf1ff"
	var blink=1.0 if ttl>3.0 else (.35+.65*absf(sin(t*11.)))
	var spawn=clampf(age/0.45,0.0,1.0)
	var bob=sin(t*3.2)*4.0
	disk(p,B.ITEM_R*1.2,"08110e" if heal else "081018",2.8,.62*blink)
	disk(p,B.ITEM_R*.86,("123a29" if heal else "10304a"),2.2,.6*blink)
	ring(p,B.ITEM_R,"4dffb0" if heal else "5cc8ff",6.,.8*blink)
	ring(p,B.ITEM_R*(.55+.45*spawn),"fffdf2",3.,.6*blink)
	# 光柱：从地面托起图标，远处也能看见这里有东西。
	push("d",at(p,34.+bob),Vector3(28,74,28),main,Vector3.ZERO,.3*blink)
	push("d",at(p,30.+bob),Vector3(11,66,11),pale,Vector3.ZERO,.62*blink)
	var y=52.+bob+12.*(1.-spawn)
	if heal:
		# 十字药囊：两层棱柱拼出来的红十字，放大到一眼可读。
		push("s",at(p,y),Vector3(30,38,30),"f4fff8",Vector3(0,t*1.4,0),.95*blink)
		push("x",at(p,y),Vector3(38,11,11),"ff5f7a",Vector3(0,t*1.4,0),.98*blink)
		push("x",at(p,y),Vector3(11,38,11),"ff5f7a",Vector3(0,t*1.4,0),.98*blink)
	else:
		# 护盾：立起来的盾牌 + 中央棱面高光。
		push("b",at(p,y),Vector3(34,40,12),main,Vector3(0,t*1.1,0),.95*blink)
		push("b",at(p,y-4.),Vector3(23,24,6),"e9fbff",Vector3(0,t*1.1,0),.92*blink)
		push("x",at(p,y+20.),Vector3(20,9,15),main,Vector3(.35,t*1.1,0),.95*blink)
	for i in 4:
		var a=t*1.7+i*TAU/4.
		var q=p+Vector2.RIGHT.rotated(a)*(B.ITEM_R*.78)
		push("i",at(q,20.+8.*sin(t*3.+i)),Vector3(7,20,7),pale,Vector3(0,a,0),.8*blink)

func attack_trace(b,p,aim,phase):
	var fade=(1.-smoothstep(.55,.83,phase))*.83
	var col=R.TINT[b.hero]
	if b.hero==21:
		var q=p+aim*(54.+22.*phase)
		for k in [-1,0,1]:
			stroke3(at(p+aim*34.,46.),at(q+aim.orthogonal()*k*11.,50.-absf(k)*4.),6.-absf(k)*1.5,"ffb23a" if k==0 else "ffe16a",fade)
		return
	if b.hero==2 and b.pose==0: return
	if b.hero==1 and b.pose==0: return
	if b.hero==9:
		for i in 8:
			var d=aim.rotated((i-4)*.18)
			var q=aim.rotated((i-3)*.18)
			var radius=61.+(phase-.28)*54.
			stroke3(at(p+d*radius,33.-phase*14.),at(p+q*radius,32.-phase*14.),4.+4.*fade,"ffdda6",fade)
	elif b.hero in [0,1,7,10]:
		var q=p+aim*61.
		var w=1.+14.*fade
		for i in [-1,0,1]:
			var flank=aim.orthogonal()*i*14.
			stroke3(at(q+flank-aim*23.,29.+i*4.),at(q+flank+aim*(24.-abs(i)*7.),20.+i*4.),w*(1.-abs(i)*.23),"ffdeaa",fade)
	elif b.hero in [2,4,5,12,14,16,17,19] and (b.hero!=5 or b.pose==1):
		for i in 8:
			var a=aim.rotated(-1.03+(phase-.28)*2.95-i*.122)
			var d=aim.rotated(-1.03+(phase-.28)*2.95-(i+1)*.122)
			var y=32.+sin(i*.38)*12.
			stroke3(at(p+a*78.,y),at(p+d*78.,y-2.),maxf(2.,9.-i*.83),col,fade*(1.-i*.077))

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
