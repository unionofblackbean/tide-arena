extends Node2D

const Battle=preload("res://battle.gd")
const INK=Color("102143")
const BLUE=Color("3560bc")
const GOLD=Color("ffcf45")
const MINT=Color("52edcd")
const COLORS=[MINT,Color("ff645f"),Color("ac86ff"),GOLD]
const CENTER=Vector2(640,360)
const SCALE_MAP=Vector2(1.12,0.9)
const PADS=[Vector2(1160,585),Vector2(997,598),Vector2(1105,445)]
var font=SystemFont.new()
var game=Battle.new()
var me=0
var mode="menu"
var count=1
var local_ip=""
var touch=DisplayServer.is_touchscreen_available()
var clock=0.0
var won_time=0.0

var showroom:SubViewport
var model
func showcase():
	if DisplayServer.get_name()=="headless": return
	if mode not in ["menu","pick","end"]:
		if showroom: showroom.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	if showroom==null:
		showroom=SubViewport.new()
		showroom.own_world_3d=true
		showroom.transparent_bg=true
		showroom.size=Vector2i(512,512)
		showroom.msaa_3d=Viewport.MSAA_2X
		add_child(showroom)
		model=preload("res://field.gd").new()
		model.preview_only=true
		showroom.add_child(model)
	showroom.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var h=chosen if mode!="end" else mvp().hero
	var elapsed=clock-preview_at
	var action=preview_kind if mode=="pick" and elapsed<.76 else 0
	var phase=clampf(elapsed/[1.,1.,.32,.52,.75][action],0,1)
	var angle=(.35 if h==17 else .62)*sin(clock*1.2)
	var form=action==4 and phase<1
	model.cam.size=183 if h==1 and form else (141 if h>=17 else 124)
	model.hero(h,Vector2.ZERO,Vector2(sin(angle),cos(angle)),mode=="end",clock,action,phase,form,false,0)
	model.flush()

func portrait(x,y,w):
	if showroom: draw_texture_rect(showroom.get_texture(),Rect2(x-w/2,y-w/2,w,w),false)

func _process(dt):
	clock+=dt
	showcase()
	if mode=="play":
		for b in game.players:
			if b.dead!=0:
				visual.erase(b.id)
				continue
			var prev=visual.get(b.id,b.p)
			visual[b.id]=b.p if multiplayer.is_server() or prev.distance_to(b.p)>55 else prev.lerp(b.p,1-exp(-dt*37))
	if mode=="play" and DisplayServer.get_name()!="headless":
		if world==null:
			world=preload("res://field.gd").new()
			add_child(world)
		world.visible=true
		world.sync(self)
	elif world!=null: world.visible=false
	if mode=="end": won_time+=dt
	queue_redraw()

func box(x,y,w,h,c,r=12):
	var s=StyleBoxFlat.new()
	s.bg_color=c
	s.set_corner_radius_all(r)
	draw_style_box(s,Rect2(x,y,w,h))

func txt(t,x,y,size,c=Color.WHITE,width=-1):
	draw_string(font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,size,c)

func disc(x,y,r,c):
	draw_circle(Vector2(x,y),r,c,true,-1,true)

func poly(points,color):
	draw_colored_polygon(PackedVector2Array(points),color)

func spark(p,r,c):
	var points=[]
	for i in 8:
		points.append(p+Vector2.RIGHT.rotated(i*PI/4)*r*(1.0 if i%2==0 else 0.32))
	poly(points,c)

const R=preload("res://roster.gd")
var world
var art=preload("res://art.gd").new()
var chosen=0
var preview_at=-10.0
var preview_kind=0
var visual={}
func cell(i):
	return Vector2(39+i%5*156,106+floori(i/5.0)*131)

func picker():
	txt("选择出战角色",192,68,35)
	txt("%d  /  全员开放"%R.DATA.size(),594,65,23,MINT)
	for i in R.DATA.size():
		var p=cell(i)
		var c=Color(R.TINT[i])
		var active=chosen==i
		box(p.x-3,p.y-3,152,126,GOLD if active else Color("09224a"),18)
		box(p.x,p.y,146,120,c.darkened(0.38),16)
		box(p.x,p.y+87,146,33,GOLD if active else INK,12)
		art.draw_hero(self,i,p+Vector2(73,83),.91,Vector2.RIGHT,0,clock+i)
		txt("壮壮妈" if i==10 else R.DATA[i][0],p.x,p.y+111,18,INK if active else Color.WHITE,146)
	var h=R.DATA[chosen]
	box(835,22,400,682,INK,30)
	var c=Color(R.TINT[chosen])
	disc(1035,150,110,c.darkened(0.38))
	draw_arc(Vector2(1035,150),113,0,TAU,64,c,3,true)
	portrait(1035,151,260)
	txt(R.full_name(chosen) if chosen==5 else h[0]+"  ·  "+h[1],838,291,23 if chosen!=10 else 19,Color.WHITE,394)
	txt("生命 %d     移速 %d"%[R.HP[chosen],R.SPEED[chosen]],838,322,18,MINT,394)
	for i in 3:
		var y=342+80*i
		box(849,y,372,74,Color("213762"))
		art.draw_icon(self,chosen,i,Vector2(889,y+37),61)
		txt(["A","E","Q"][i]+"   "+h[2+i*2],928,y+29,19,GOLD)
		txt(h[3+i*2],928,y+56,16,Color.WHITE)
	txt("设计者    "+R.DESIGNERS[chosen],43,663,23,GOLD)
	txt("点击右侧技能可预览动作和音效",418,663,20,Color.WHITE)

func backdrop():
	draw_rect(Rect2(0,0,1280,720),Color("11507f"))
	for i in 18:
		var a=i*TAU/18+clock*0.025
		poly([Vector2(345,355),Vector2(345,355)+Vector2.RIGHT.rotated(a)*1200,Vector2(345,355)+Vector2.RIGHT.rotated(a+0.16)*1200],Color("196299"))
	for i in 32:
		spark(Vector2((i*379)%1280,(i*197)%720),5+3*sin(clock+i),Color("64cfe5"))
	box(15,15,1250,690,Color("09254a33"),32)

func _draw():
	if mode=="play":
		arena()
		return
	backdrop()
	if mode=="pick":
		picker()
	elif mode=="menu":
		disc(344,361,259,INK)
		disc(344,353,250,GOLD)
		disc(344,353,224,Color("ff9238"))
		disc(344,350,205,Color("ffb637"))
		draw_arc(Vector2(344,353),238,3.52,4.9,64,Color("ffef93"),9,true)
		box(187,544,323,52,INK,26)
		portrait(344,357,566)
		for p in [Vector2(111,237),Vector2(547,179),Vector2(125,477),Vector2(553,453)]:
			spark(p,32,Color.WHITE)
		txt(R.DATA[chosen][0]+"    ·    "+R.DATA[chosen][1],65,646,23,Color.WHITE,560)
		box(683,76,487,556,Color("0b2144"),35)
		txt("T I D E    /    A R E N A",683,134,20,MINT,487)
		txt("潮汐乱斗",683,219,74,Color.WHITE,487)
		txt("3v3    •    180 秒    •    团队击杀",683,600,20,Color("a8c3ee"),487)
	elif mode=="end":
		results()
	else:
		box(236,145,808,444,INK,30)
		txt("等待房主开始" if mode=="waiting" else "好友房间    %s / 6"%count,240,255,48,GOLD,800)
		txt("正在连接或等待开局…" if mode=="waiting" else "房主 IP    "+local_ip,240,345,24,MINT,800)
		txt(("你在南队" if me%2==0 else "你在北队")+"    /    空位由机器人补齐" if mode=="lobby" or me!=0 else "正在连接房主",240,409,22,Color.WHITE,800)

func hero_pos(b):
	return visual.get(b.id,b.p)

func tint(i):
	return Color("88fa54") if i==me else (Color("5ee4ff") if Battle.allied(i,me) else Color("ff5363"))

func outline(s,p,size,c):
	var w=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var pos=p-Vector2(w/2,0)
	draw_string_outline(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color("24152f"))
	draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func mvp():
	var result=game.score(0)-game.score(1)
	for b in game.ranking():
		if result==0 or b.id%2==int(result<0): return b

func ambience(a):
	if a.mist>0 or a.blind>0:
		draw_circle(screen(a.p),610,Color("192541c7"),false,910)
	if a.bug>0 or a.lag>0:
		for i in range(4 if a.bug>0 else 1):
			var x=121+i*261
			var y=135+(i%2)*224
			box(x,y,222,61,INK,8)
			box(x,y,222,21,Color("da4753"),6)
			txt("JAVA   /   ERROR",x+9,y+16,13)
			txt(["NETWORK OVERLOAD","NullPointerException","StackOverflowError","OutOfMemoryError"][i],x+9,y+47,16)

func screen(p):
	return CENTER+(p-camera())*SCALE_MAP

func arena():
	var a=game.players[me]
	if a.dead<=0:
		if a.hero==18 and not touch:
			var aim_point=a.p+((get_global_mouse_position()-screen(a.p))/SCALE_MAP).limit_length(467.5)
			draw_rect(Rect2(screen(aim_point)-Vector2(15,12),Vector2(30,24)),MINT,false,2)
		for j in range(5,15):
			var point=a.p+a.aim*j*14
			if not game.clear_line(a.p,point): break
			draw_circle(screen(point),2.5,Color("ffffffaa"))
	var markers=[]
	for b in game.players:
		if b.dead!=0 or not game.visible(a,b): continue
		var base=screen(hero_pos(b))
		if not Rect2(-32,-10,1344,836).has_point(base): continue
		var c=tint(b.id)
		var pos=Vector2(clampf(base.x,57,1223),maxf(51,base.y-92))
		if base.y<80: continue
		if pos.y<120: pos=Vector2(pos.x,base.y+75)
		for other in markers:
			if absf(pos.x-other.x)<102 and absf(pos.y-other.y)<56:
				pos.y=other.y-58 if other.y>177 else other.y+58
		markers.append(pos)
		var label=R.DATA[b.hero][0] if b.hero!=10 else "壮壮妈"
		if b.id==me: label="我  "+label
		if game.hidden(b): label="隐  "+label
		if b.rooted>0: label="定身"
		if b.stun>0: label="眩晕"
		if b.ghost>0: label="幽灵"
		outline(label,pos-Vector2(0,26),16,c)
		outline(str(int(b.hp)),pos-Vector2(0,5),20,Color.WHITE)
		box(pos.x-46,pos.y,92,13,INK,6)
		box(pos.x-43,pos.y+3,86*clampf(float(b.hp)/b.maxhp,0,1),7,c,4)
		if b.shield>0: box(pos.x-43,pos.y+14,86*minf(1,b.shield/350.0),5,Color("bffbff"),2)
		if b.id==me:
			poly([pos+Vector2(-8,21),pos+Vector2(8,21),pos+Vector2(0,30)],c)
	ambience(a)
	hud(a)

func tag(b):
	return ("AI " if b.bot else "P ")+str(b.id+1)

func hud(a):
	box(544,18,192,64,INK,24)
	var t=ceili(game.left)
	txt("%02d:%02d"%[t/60,t%60],544,64,39,GOLD if t<20 else Color.WHITE,192)
	for team in 2:
		var side=me%2 if team==0 else 1-me%2
		var x=403 if team==0 else 745
		var c=Color("56dbff") if team==0 else Color("ff6577")
		box(x,22,132,54,INK,15)
		txt("我方" if team==0 else "敌方",x+13,56,19,c)
		txt(game.score(side),x+56,62,33,c,70)
		for j in 3:
			var b=game.players[side+j*2]
			var px=50+j*76 if not team else 933+j*76
			disc(px,47,29,INK)
			disc(px,47,26,tint(b.id).darkened(.32))
			art.draw_hero(self,b.hero,Vector2(px,70),.55,Vector2.RIGHT,0,0)
			if b.dead>0: disc(px,47,26,Color("1a142bbf"))
			outline(str(b.k),Vector2(px+21,72),16,Color.WHITE)
	if touch:
		var base=origin if joystick>=0 else Vector2(157,561)
		draw_circle(base,92,Color("13234888"))
		draw_circle(base+stick*75,41,Color("ffffffe0"))
	else:
		box(24,635,342,61,INK)
		txt("W A S D   移动    /    鼠标瞄准",42,674,20)
	for i in 3:
		var p=PADS[i] if touch else Vector2(969+i*116,625)
		var r=60 if touch else 50
		draw_circle(p,r+5,INK)
		art.draw_icon(self,a.hero,i,p,r*1.94)
		var charge=i==2 and a.hero in R.CHARGED
		var amount=a.energy/(25.0 if a.hero==12 else 100.0)
		var locked=charge and amount<1.0
		if a.hero==12:
			if i==2: locked=a.buff<=0 or a.energy<15
			if i==1: locked=a.energy<10 and a.ult<=0
		if a.hero==15 and i==2: locked=a.charges<1
		if charge: draw_arc(p,r+3,-PI/2,TAU*amount-PI/2,48,GOLD,5)
		if a.cd[i]>0 or locked:
			draw_circle(p,r,Color("0b1738b0"))
			txt("%.1f"%a.cd[i] if a.cd[i]>0 else str(int(amount*100))+"%",p.x-r,p.y+8,23,Color.WHITE,r*2)
		box(p.x-28,p.y+r-14,56,26,INK,8)
		txt("被动" if a.hero==15 and i==1 else (["普攻","技能","大招"][i] if touch else ["左键","E","Q"][i]),p.x-28,p.y+r+6,16,Color.WHITE,56)
	var state="眩晕" if a.stun>0 else ("减速" if a.slow>0 else ("幽灵" if a.ghost>0 else ""))
	var details=state+"  "+a.info
	if a.hero==15 and a.ghost>0: details+="  %.1f"%a.ghost
	if a.ult>0 and a.hero not in [1,3]: details+="  大招 %.1f"%a.ult
	box(457,648,366,48,INK)
	txt("%d   %s"%[a.hp,details],457,680,18,MINT,366)
	if a.dead>0:
		box(461,300,358,97,INK)
		txt("复活倒计时   "+str(ceili(a.dead)),461,360,34,GOLD,358)

func results():
	var order=game.ranking()
	var b=mvp()
	for i in 72:
		var p=Vector2(i*373%1280,fmod(i*53+won_time*120,770)-30)
		draw_line(p,p+Vector2(6,12),COLORS[i%4],7)
	txt("M V P",28,149,88,GOLD,580)
	portrait(308,380-abs(sin(won_time*5))*32,485*minf(1,won_time*3))
	txt(("你" if b.id==me else tag(b))+"   ·   %d 击杀"%b.k,28,613,36,Color.WHITE,580)
	box(597,52,648,507,INK,32)
	var us=game.score(me)
	var them=game.score(me+1)
	var title="胜利" if us>them else ("战败" if us<them else "平局")
	txt("%s     %d  :  %d"%[title,us,them],597,119,40,GOLD,648)
	txt("玩家                       英雄           击杀       阵亡       伤害",629,168,18)
	var row=0
	for team in 2:
		for a in order:
			if Battle.allied(a.id,me)!=(team==0): continue
			var y=214+row*59
			var c=tint(a.id)
			var hero_name=R.DATA[a.hero][0] if a.hero!=10 else "壮壮妈"
			var labels=["你" if a.id==me else tag(a),hero_name,a.k,a.d,a.damage]
			for j in 5:
				txt(labels[j],[604,737,888,987,1093][j],y,21,c,[116,139,99,99,124][j])
			row+=1

var origin=Vector2.ZERO
var stick=Vector2.ZERO
var joystick=-1

func camera():
	var margin=CENTER/SCALE_MAP-Vector2(205,112)
	return hero_pos(game.players[me]).clamp(margin,Battle.SIZE-margin)
