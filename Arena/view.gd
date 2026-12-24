extends Node2D

const Battle=preload("res://battle.gd")
const Profile=preload("res://profile.gd")
const Net=preload("res://net.gd")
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
var touch=DisplayServer.is_touchscreen_available()
var clock=0.0
var won_time=0.0
# 本机档案（ID / 头像 / 联机服务器）与房间名单，main 和绘制共用。
var profile=Profile.new()
# 房间名单：[[席位, ID, 头像, 英雄, peer], ...]，席位 0/2/4 红队，1/3/5 蓝队。
var room=[]
var dedicated=false
# 房间码与在线选角状态：选人时实时显示队友当前选中的角色和锁定状态。
var room_code=""
var online_pick=false
var pick_locked=false
var online_picks=[]
var online_locked=[]

var showroom:SubViewport
var model
# 开场阶段：先暗场揭开场景，再 3/2/1 各一秒，最后一并「开战」。warm_e<0 表示没有开场。
const WARM_TOTAL=4.1
const WARM_FIGHT=3.65
var warm_e=-1.0
var board=false
var paused=false
var setup_first=false
var training=null
var exit_button=null
func warming():
	return mode=="play" and warm_e>=0 and warm_e<WARM_FIGHT

func live():
	return mode=="play" and (warm_e<0 or warm_e>=WARM_FIGHT)

func warm_zoom():
	if warm_e<0: return 1.0
	return lerpf(1.55,1.0,smoothstep(0.0,0.95,minf(warm_e,WARM_FIGHT)))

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
	feedback(dt)
	showcase()
	if mode in ["play","training"]:
		for b in game.players:
			if b.dead!=0:
				visual.erase(b.id)
				continue
			var prev=visual.get(b.id,b.p)
			visual[b.id]=b.p if multiplayer.is_server() or prev.distance_to(b.p)>55 else prev.lerp(b.p,1-exp(-dt*37))
	if mode in ["play","training"] and DisplayServer.get_name()!="headless":
		if world==null:
			world=preload("res://field.gd").new()
			add_child(world)
		world.visible=true
		world.sync(self)
	elif world!=null: world.visible=false
	if mode=="end": won_time+=dt
	if exit_button: exit_button.visible=mode=="play" and not warming() and not board and not paused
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
	return Vector2(22+i%6*134,102+floori(i/6.0)*122)

# 档案界面的头像格子（8 列 × 3 行，60px 步长），按钮与绘制共用同一套坐标。
func avatar_cell(i):
	return Vector2(340+(i%11)*60,316+floori(i/11.0)*60)

# 自上传头像的纹理只加载一次；文件被删掉时 has_custom() 为假，自动退回英雄头像。
var custom_tex:Texture2D=null
var custom_tried=false

func custom_texture():
	if custom_tried: return custom_tex
	custom_tried=true
	if not profile.has_custom(): return null
	var img=Image.new()
	if img.load(Profile.AVATAR_PATH)!=OK: return null
	custom_tex=ImageTexture.create_from_image(img)
	return custom_tex

func forget_custom():
	custom_tried=false
	custom_tex=null

# 头像圆片：默认用英雄头像，玩家上传过图片且是自己的位置时用自定义头像。
func avatar_badge(center,size,id,custom=false):
	var c=Color(R.TINT[clampi(id,0,R.DATA.size()-1)])
	disc(center.x,center.y,size*0.5+3,INK)
	disc(center.x,center.y,size*0.5,c.darkened(0.42))
	if custom and custom_texture():
		draw_texture_rect(custom_texture(),Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size),false)
		return
	art.draw_avatar(self,clampi(id,0,R.DATA.size()-1),center,size*0.92)

# 玩家档案展示 ID 和头像。
func setup_screen():
	box(240,96,780,584,INK,32)
	txt("玩家档案",262,172,44,GOLD)
	if setup_first:
		txt("第一次进入，先给自己起个 ID 再选个头像，房间里所有人都会看到",262,204,19,Color("a8c3ee"))
	else:
		txt("ID 和头像所有人可见，联机房间通过 6 位房间码加入",262,204,19,Color("a8c3ee"))
	txt("玩家 ID",262,274,24,MINT)
	txt("头像",262,318,24,MINT)
	for i in R.DATA.size():
		var p=avatar_cell(i)
		var active=profile.avatar==i and not profile.has_custom()
		if active: disc(p.x+30,p.y+30,31,GOLD)
		disc(p.x+30,p.y+30,27,Color(R.TINT[i]).darkened(0.42))
		art.draw_avatar(self,i,p+Vector2(30,30),50)
		if active: draw_arc(p+Vector2(30,30),31,0,TAU,32,Color.WHITE,3,true)
	# 上传区：左侧圆片预览自定义头像（没有就显示虚线位），右侧是按钮本体，由 main 创建。
	var uc=Vector2(302,462)
	if profile.has_custom():
		disc(uc.x,uc.y,34,GOLD)
		disc(uc.x,uc.y,30,INK)
		avatar_badge(uc,58,profile.avatar,true)
	else:
		draw_arc(uc,30,0,TAU,32,Color("4c6f9e"),2,true)
		txt("+",uc.x-11,uc.y+13,32,Color("4c6f9e"))
	txt("也可以上传自己的图片：正方形裁切，圆形显示",574,468,17,Color("a8c3ee"))

# 组队房间几何：view 负责绘制，main 用同一套坐标摆放「换位」等实际按钮。
func room_section(team):
	return Rect2(108,178 if team==0 else 348,1064,162)

func room_team_badge(team):
	return Rect2(126,190 if team==0 else 360,146,138)

func room_slot_card(team,k):
	return Rect2(423+214*k,190 if team==0 else 360,172,92)

func room_slot_button(team,k):
	return Rect2(453+214*k,290 if team==0 else 460,112,32)

# 房间面板：深蓝大厅风格，红蓝两队各三席横排；每个席位下方留出换位按钮位。
# 不显示房主 IP，也没有好友邀请侧栏；是否由 AI 补齐空位由房主在底栏切换。
func room_panel():
	var red=Color("ff6b78")
	var blue=Color("56dbff")
	var dim=Color("6f8cb8")
	box(84,46,1112,600,Color("061733"),30)
	_frame(84,46,1112,600,Color("2f66ab"),30,2)
	txt("潮 汐 乱 斗   /   好 友 房 间",208,82,13,MINT)
	txt("3v3 组队",206,134,36,GOLD)
	txt("红蓝对抗 · 点击空位下方「换位」调整队伍",210,164,16,Color("a8c3ee"))
	# 房间码醒目展示在右上角：创建成功后自动分配，好友输入它即可加入同一房间。
	box(858,66,302,72,Color("0f2b56"),20)
	_frame(858,66,302,72,Color("3b75c4"),20,2)
	draw_line(Vector2(1090,80),Vector2(1090,124),Color("2a4f86"),2)
	txt("房 间 码",872,108,13,MINT)
	txt(room_code if room_code!="" else "------",920,114,30,GOLD,164)
	txt("已入座",1098,92,12,dim,54)
	txt("%d / 6"%room.size(),1098,122,20,Color("dceaff"),54)
	for team in 2:
		var sec=room_section(team)
		var c=red if team==0 else blue
		var bg=Color("281321") if team==0 else Color("0b2140")
		var head=Color("7d2434") if team==0 else Color("15488b")
		box(sec.position.x,sec.position.y,sec.size.x,sec.size.y,bg,20)
		_frame(sec.position.x,sec.position.y,sec.size.x,sec.size.y,c.darkened(0.35),20,2)
		draw_line(Vector2(292,sec.position.y+18),Vector2(292,sec.position.y+sec.size.y-18),Color("24487a"),2)
		var badge=room_team_badge(team)
		box(badge.position.x,badge.position.y,badge.size.x,badge.size.y,head,16)
		box(badge.position.x+4,badge.position.y+4,badge.size.x-8,46,head.lightened(0.12),12)
		_frame(badge.position.x,badge.position.y,badge.size.x,badge.size.y,c.darkened(0.15),16,2)
		var seats=[0,2,4] if team==0 else [1,3,5]
		var filled=0
		for s in seats:
			if _room_entry(s)!=null: filled+=1
		txt("红队" if team==0 else "蓝队",badge.position.x,badge.position.y+64,28,Color.WHITE,badge.size.x)
		txt("%d / 3"%filled,badge.position.x,badge.position.y+98,20,Color("dceaff"),badge.size.x)
		txt("RED TEAM" if team==0 else "BLUE TEAM",badge.position.x,badge.position.y+122,10,c.lightened(0.3),badge.size.x)
		var uid=multiplayer.get_unique_id()
		for k in 3:
			var rect=room_slot_card(team,k)
			var seat=seats[k]
			var e=_room_entry(seat)
			var mine=e!=null and int(e[4])==uid
			if e==null:
				box(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("0c2143"),14)
				_frame(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("2a5790"),14,2)
				txt("?",rect.position.x,rect.position.y+57,44,Color("4b74aa"),rect.size.x)
				txt("空位",rect.position.x,rect.position.y+80,13,dim,rect.size.x)
			else:
				var raw_hero=int(e[3])
				var hero=clampi(raw_hero if raw_hero>=0 else int(e[2]),0,R.DATA.size()-1)
				var hc=Color(R.TINT[hero])
				box(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("173f76") if mine else Color("10294f"),14)
				_frame(rect.position.x,rect.position.y,rect.size.x,rect.size.y,Color("52edcd") if mine else Color("2a4c80"),14,2 if mine else 1)
				box(rect.position.x+9,rect.position.y+10,5,rect.size.y-20,Color("52edcd") if mine else hc.lightened(0.1),2)
				avatar_badge(Vector2(rect.position.x+40,rect.position.y+47),54,hero,profile.has_custom() and mine)
				var pname=str(e[1]) if str(e[1])!="" else "玩家"
				txt(fit(pname,17,92),rect.position.x+74,rect.position.y+38,17,Color("7dffb1") if mine else Color.WHITE,92)
				var hero_text=R.DATA[raw_hero][0] if raw_hero>=0 else "待选角色"
				txt(fit(hero_text,13,92),rect.position.x+74,rect.position.y+61,13,Color("a8c3ee"),92)
				txt("%d 号位"%seat,rect.position.x+74,rect.position.y+80,11,dim,92)
	# 底栏独立区域：房主开关 / 开始按钮 / 等待提示由 main 在这一条内摆放，互不遮挡。
	box(118,540,1044,84,Color("081b39"),18)
	_frame(118,540,1044,84,Color("1e4376"),18,1)

func _room_entry(seat) -> Variant:
	for e in room:
		if int(e[0])==seat: return e
	return null

# 每张卡独立图片区：描边 3、姓名条 30，图片区只占上方剩余空间；22 人按 6 列 × 4 行排布。
func card_area(p):
	return Rect2(p.x+3,p.y+2,122,80)

func picker():
	txt("选择出战角色",192,68,35)
	txt("%d  /  全员开放"%R.DATA.size(),594,65,23,MINT)
	for i in R.DATA.size():
		var p=cell(i)
		var c=Color(R.TINT[i])
		var active=chosen==i
		box(p.x-3,p.y-3,134,118,GOLD if active else Color("09224a"),16)
		box(p.x,p.y,128,112,c.darkened(0.38),14)
		box(p.x,p.y+80,128,32,GOLD if active else INK,10)
		art.draw_card(self,i,card_area(p),clock+i)
		var card_name="壮壮妈" if i==10 else (R.full_name(i) if i==21 else R.DATA[i][0])
		if card_name.length()>12:
			var half=ceili(card_name.length()/2.0)
			txt(card_name.substr(0,half),p.x,p.y+94,10,INK if active else Color.WHITE,128)
			txt(card_name.substr(half),p.x,p.y+107,10,INK if active else Color.WHITE,128)
		else:
			txt(card_name,p.x,p.y+103,16,INK if active else Color.WHITE,128)
	var h=R.DATA[chosen]
	box(835,22,400,682,INK,30)
	var c=Color(R.TINT[chosen])
	disc(1035,150,110,c.darkened(0.38))
	draw_arc(Vector2(1035,150),113,0,TAU,64,c,3,true)
	portrait(1035,151,260)
	if chosen==19:
		txt(R.full_name(chosen),838,285,14,Color.WHITE,394)
		txt(h[1],838,305,16,GOLD,394)
		txt("生命 %d     移速 %d"%[R.HP[chosen],R.SPEED[chosen]],838,324,18,MINT,394)
	elif chosen==21:
		txt(R.full_name(chosen)+"  ·  "+h[1],838,289,20,Color.WHITE,394)
		txt("生命 %d     移速 %d"%[R.HP[chosen],R.SPEED[chosen]],838,322,18,MINT,394)
	else:
		txt(R.full_name(chosen) if chosen==5 else h[0]+"  ·  "+h[1],838,291,23 if chosen!=10 else 19,Color.WHITE,394)
		txt("生命 %d     移速 %d"%[R.HP[chosen],R.SPEED[chosen]],838,322,18,MINT,394)
	for i in 3:
		var y=342+80*i
		box(849,y,372,74,Color("213762"))
		art.draw_icon(self,chosen,i,Vector2(889,y+37),61)
		txt(["A","E","Q"][i]+"   "+h[2+i*2],928,y+29,19,GOLD)
		txt(h[3+i*2],928,y+56,16,Color.WHITE)
	if online_pick:
		online_pick_strip()
	else:
		txt("设计者    "+R.DESIGNERS[chosen],43,663,23,GOLD)
		txt("点击右侧技能可预览动作和音效",418,663,20,Color.WHITE)

# 在线选角底栏：实时列出房内每名玩家当前选中的角色，锁定后显示「已锁定」。
func online_pick_strip():
	box(26,598,794,92,Color("061733"),18)
	_frame(26,598,794,92,Color("2f66ab"),18,1)
	var entries=room.duplicate()
	entries.sort_custom(func(a,b):return int(a[0])<int(b[0]))
	if entries.is_empty():
		txt("等待房间玩家…",26,650,18,Color("a8c3ee"),794)
		return
	var uid=multiplayer.get_unique_id()
	for idx in mini(entries.size(),6):
		var e=entries[idx]
		var seat=int(e[0])
		var peer=int(e[4])
		var mine=peer==uid
		var x=34+idx*130
		var w=124
		var hero=-1
		if seat<online_picks.size(): hero=int(online_picks[seat])
		var ready=seat<online_locked.size() and bool(online_locked[seat])
		var teamc=Color("ff6b78") if seat%2==0 else Color("56dbff")
		box(x,606,w,76,Color("173f76") if mine else Color("0f2850"),12)
		_frame(x,606,w,76,Color("52edcd") if mine else teamc.darkened(0.25),12,2 if mine else 1)
		var av=clampi(hero if hero>=0 else int(e[2]),0,R.DATA.size()-1)
		avatar_badge(Vector2(x+25,636),32,av,profile.has_custom() and mine)
		var pname=str(e[1]) if str(e[1])!="" else "玩家"
		txt(fit(pname,11,70),x+45,624,11,Color.WHITE,72)
		var htxt="选择中…" if hero<0 else R.DATA[hero][0]
		txt(fit(htxt,12,108),x+8,654,12,GOLD if hero>=0 else Color("7f9dc9"),108)
		if ready:
			txt("已锁定",x+8,676,10,MINT,108)
		else:
			txt("%s队 %d 号位"%["红" if seat%2==0 else "蓝",seat],x+8,676,10,Color("7f9dc9"),108)

# 输入房间码加入：界面只负责绘制，输入框和按钮由 main 创建在同一坐标。
func join_code_panel():
	box(300,120,680,480,Color("061733"),30)
	_frame(300,120,680,480,Color("2f66ab"),30,2)
	txt("潮 汐 乱 斗   /   加 入 房 间",338,162,13,MINT)
	txt("加入房间",338,218,42,GOLD)
	txt("输入房主分享的 6 位房间码，加入同一个房间",340,250,18,Color("a8c3ee"))
	txt("房 间 码",382,306,18,MINT)
	txt("房间码不区分大小写，创建后显示在房间右上角",382,434,15,Color("7fa4d4"))
	txt("进房后等房主开始，再统一选角",382,574,15,Color("7fa4d4"))

func server_panel():
	box(300,120,680,480,Color("061733"),30)
	_frame(300,120,680,480,Color("2f66ab"),30,2)
	txt("联机服务器",338,218,42,GOLD)
	txt("输入房主提供的服务器地址，默认端口为 8080",340,252,18,Color("a8c3ee"))
	txt("服务器地址",382,288,18,MINT)
	txt("地址只保存在当前设备，清空后保存可移除",382,552,15,Color("7fa4d4"))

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
		arena(warming())
		warm_overlay()
		feedback_draw()
		if board: scoreboard()
		if paused: pause_overlay()
		return
	if mode=="training":
		arena()
		feedback_draw()
		if board: scoreboard()
		if paused: pause_overlay()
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
		portrait(344,357,566)
		for p in [Vector2(111,237),Vector2(547,179),Vector2(125,477),Vector2(553,453)]:
			spark(p,32,Color.WHITE)
		txt(R.DATA[chosen][0]+"    ·    "+R.DATA[chosen][1],65,646,13 if chosen==19 else 23,Color.WHITE,560)
		box(683,76,487,556,Color("0b2144"),35)
		txt("T I D E    /    A R E N A",683,118,20,MINT,487)
		txt("潮汐乱斗",683,192,74,Color.WHITE,487)
		txt("3v3    •    180 秒    •    团队击杀",683,600,20,Color("a8c3ee"),487)
		# 顶栏档案徽章：底板与头像画在 _draw 里，main 的按钮只负责点击（透明底，不会压暗头像）。
		box(196,28,300,46,Color("0d2149"),23)
		avatar_badge(Vector2(221,51),38,profile.avatar,profile.has_custom())
		txt(fit(profile.id if profile.has_id() else "未设置 ID",21,236),248,59,21,Color.WHITE)
	elif mode=="end":
		results()
	elif mode=="setup":
		setup_screen()
	elif mode=="lobby" or mode=="waiting":
		room_panel()
	elif mode=="join_code":
		join_code_panel()
	elif mode=="server":
		server_panel()
	else:
		box(236,145,808,444,INK,30)
		txt("等待房主开始",240,255,48,GOLD,800)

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
		for i in (clampi(1+floori((2.4-a.bug)/.34),1,4) if a.bug>0 else 1):
			var x=121+i*261
			var y=135+(i%2)*224
			box(x,y,222,61,INK,8)
			box(x,y,222,21,Color("da4753"),6)
			txt("JAVA   /   ERROR",x+9,y+16,13)
			txt(["NETWORK OVERLOAD","NullPointerException","StackOverflowError","OutOfMemoryError"][i],x+9,y+47,16)

func screen(p):
	return CENTER+(p-camera())*SCALE_MAP

# ── 战斗反馈层 ────────────────────────────────────────────
# 伤害数字、击杀/阵亡横幅、白闪、受伤暗角、震屏与阵亡镜头统一在这里维护。
# 数据来自 main 每帧比对生命值变化，所以离线与联机表现一致。
var floats=[]
var banner=[]
var flash=0.0
var hurt=0.0
var shake=0.0
var zoom=1.0
var streak=0

func add_float(pos,value,own=false):
	if floats.size()>=26: return
	floats.append([pos,maxi(1,roundi(value)),0.0,1 if own else 0])

func pop_banner(text,sub,color,life=1.7):
	banner.clear()
	banner.append([text,sub,color,0.0,life])

func zoom_pull():
	return zoom

func feedback(dt):
	for j in range(floats.size()-1,-1,-1):
		floats[j][2]+=dt
		if floats[j][2]>1.05: floats.remove_at(j)
	for j in range(banner.size()-1,-1,-1):
		banner[j][3]+=dt
		if banner[j][3]>=banner[j][4]: banner.remove_at(j)
	flash=maxf(0.,flash-dt*3.2)
	hurt=maxf(0.,hurt-dt*1.4)
	shake=maxf(0.,shake-dt*44.)
	var dead=mode=="play" and game.players.size()>me and game.players[me].dead>0
	zoom=lerpf(zoom,1.17 if dead else 1.0,1.-exp(-dt*4.5))

func vignette(c,strength):
	# 逐层向内收的厚边带，叠出柔和但看得清的红色暗角（每层 16 像素，无缝隙）。
	for i in 8:
		var t=i/7.0
		var a=strength*.36*(1.-t)*(1.-t)
		if a<.005: continue
		draw_rect(Rect2(i*16,i*16,1280-i*32,720-i*32),Color(c,a),false,16)

func feedback_draw():
	for f in floats:
		var pos=screen(f[0])+Vector2(0,-118.-pow(f[2],.62)*42.)
		if pos.x<-40 or pos.x>1320 or pos.y<-40 or pos.y>760: continue
		var a=clampf(1.65-f[2]*1.5,0.,1.)
		if a<.02: continue
		var pop=1.+.36*maxf(0.,.09-f[2])/.09
		var size=roundi((17+mini(15,roundi(f[1]/22.0)))*pop)
		var c=Color(1,.42,.46,a) if f[3]==1 else (Color(1,.86,.36,a) if f[1]>=120 else Color(1,1,1,a))
		outline(str(f[1]),pos,size,c)
	if flash>.01: draw_rect(Rect2(0,0,1280,720),Color(1,.97,.9,.3*flash))
	if hurt>.01: vignette(Color(1,.12,.2),minf(1.,hurt)*.62)
	for b in banner:
		var age=float(b[3])
		var fade=clampf((float(b[4])-age)/.36,0.,1.)
		var pop=1.0+.3*maxf(0.,.14-age)/.14
		# 有副标题时盒子更高；只有主标题时收紧，避免留一大片空白。
		var has_sub=String(b[1])!=""
		box(340,128,600,112 if has_sub else 78,Color(INK,.7*fade),26)
		txt(b[0],350,180 if has_sub else 186,roundi(46*pop),Color(b[2],fade),580)
		if has_sub: txt(b[1],350,214,19,Color(.86,.92,1.,fade),580)

func arena(quiet=false):
	if quiet: return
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
		var pos=Vector2(clampf(base.x,57,1223),maxf(51,base.y-(150 if b.get("dummy",false) else 92)))
		if b.get("dummy",false): target_face(b,base)
		if base.y<80: continue
		if pos.y<120: pos=Vector2(pos.x,base.y+75)
		for other in markers:
			if absf(pos.x-other.x)<102 and absf(pos.y-other.y)<56:
				pos.y=other.y-58 if other.y>177 else other.y+58
		markers.append(pos)
		var label=R.DATA[b.hero][0] if b.hero!=10 else "壮壮妈"
		if b.get("dummy",false): label="木桩" if b.kind==1 else "移动靶"
		if b.id==me: label="我  "+label
		if game.hidden(b) or b.stealth: label="隐  "+label
		if b.rooted>0: label="定身"
		if b.stun>0: label="冰封" if b.freeze>0. else "眩晕"
		if b.ghost>0: label="幽灵"
		if float(b.get("puppet",0.0))>0.0: label="傀儡·"+label
		if b.hero==19: label=fit(label,13,150)
		outline(label,pos-Vector2(0,26),16 if b.hero!=19 else 13,c)
		outline(str(int(b.hp)),pos-Vector2(0,5),20,Color.WHITE)
		box(pos.x-46,pos.y,92,13,INK,6)
		box(pos.x-43,pos.y+3,86*clampf(float(b.hp)/b.maxhp,0,1),7,c,4)
		if b.shield>0: box(pos.x-43,pos.y+14,86*minf(1,b.shield/350.0),5,Color("bffbff"),2)
		if b.id==me:
			poly([pos+Vector2(-8,21),pos+Vector2(8,21),pos+Vector2(0,30)],c)
	ambience(a)
	if mode=="training":
		training_hud(a)
	else:
		hud(a)

func tag(b):
	return ("AI " if b.bot else "P ")+str(b.id+1)

# 训练靶心：按屏幕坐标叠在 3D 靶板上，移动靶带呼吸光圈。
func target_face(b,base):
	var band=Color("ffd166") if b.kind==1 else Color("6fe9ff")
	var o=base+Vector2(0,-70)
	draw_circle(o,27,Color("241a33"))
	draw_circle(o,24,band)
	draw_circle(o,16,Color("fff3cf"))
	draw_circle(o,8,Color("ff6a76"))
	if b.kind==2:
		draw_arc(o,31+2*sin(won_time*4),0,TAU,28,Color(band,0.55),3,true)
	if b.hit>0.07: draw_circle(o,24,Color(1,1,1,0.45))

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
			# 立绘头像（00 潮团、17/18）按圆形头像区域等比内缩；图集角色沿用原比例。
			if b.hero==0 or b.hero>=17:
				art.draw_avatar(self,b.hero,Vector2(px,47),42)
			else:
				art.draw_hero(self,b.hero,Vector2(px,70),.55,Vector2.RIGHT,0,0)
			if b.dead>0: disc(px,47,26,Color("1a142bbf"))
			outline(str(b.k),Vector2(px+21,72),16,Color.WHITE)
	if touch:
		var base=origin if joystick>=0 else Vector2(157,561)
		draw_circle(base,92,Color("13234888"))
		draw_circle(base+stick*75,41,Color("ffffffe0"))
	pads(a)
	var state="眩晕" if a.stun>0 else ("减速" if a.slow>0 else ("幽灵" if a.ghost>0 else ""))
	var details=state+"  "+a.info
	if a.hero==15 and a.ghost>0: details+="  %.1f"%a.ghost
	if a.ult>0 and a.hero not in [1,3]: details+="  大招 %.1f"%a.ult
	box(457,648,366,48,INK)
	txt("%d   %s"%[a.hp,details],457,680,18,MINT,366)
	if a.dead>0:
		box(461,300,358,97,INK)
		txt("复活倒计时   "+str(ceili(a.dead)),461,360,34,GOLD,358)

func pads(a):
	if touch:
		# 手机保留可按住连打的「普攻」触控区，不再显示平 A 图标与 CD 数字。
		var p0=PADS[0]
		draw_circle(p0,65,INK)
		draw_circle(p0,60,Color("2a4270"))
		draw_arc(p0,62,0,TAU,40,Color("6f8fd0"),3,true)
		txt("普攻",p0.x-40,p0.y+9,24,Color.WHITE,80)
	for i in [1,2]:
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
		txt("被动" if a.hero==15 and i==1 else (["技能","大招"][i-1] if touch else ["E","Q"][i-1]),p.x-28,p.y+r+6,16,Color.WHITE,56)

func training_hud(a):
	box(20,18,318,64,INK,22)
	txt("训练场",36,62,30,GOLD,150)
	txt("累计 %d"%training.total,196,58,24,MINT,132)
	box(20,90,236,42,INK,12)
	txt("命中 %d   破防 %d"%[training.hits,training.broken],34,119,19,Color.WHITE,214)
	if touch:
		var base=origin if joystick>=0 else Vector2(157,561)
		draw_circle(base,92,Color("13234888"))
		draw_circle(base+stick*75,41,Color("ffffffe0"))
	pads(a)
	box(457,648,366,48,INK)
	txt("%d   %s"%[a.hp,a.info],457,680,18,MINT,366)
	# 可见伤害数字：普攻/E/Q 命中木桩时从靶子上方浮起。
	for f in training.floats:
		var pos=screen(f[0])
		var age=f[2]
		var alpha=clampf(1.6-age*1.5,0,1)
		var rise=age*46
		if f[3]=="break":
			outline("破防",pos+Vector2(0,-18-rise),24,Color(1,0.95,0.6,alpha))
			continue
		var size=20+mini(12,int(f[1])/40)
		outline(str(f[1]),pos+Vector2(0,-rise),size,Color(1,1,1,alpha))
	if training.moving:
		txt("移动靶：开",1060,60,18,MINT,200)
	else:
		txt("移动靶：关",1060,60,18,Color("9fb9e6"),200)

func hero_pos_target(p):
	return p

func _frame(x,y,w,h,c,r=12,width=3):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(0,0,0,0)
	s.border_color=c
	s.set_border_width_all(width)
	s.set_corner_radius_all(r)
	draw_style_box(s,Rect2(x,y,w,h))

func fit(t,size,w):
	var s=str(t)
	if font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=w: return s
	while s.length()>1 and font.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w:
		s=s.substr(0,s.length()-1)
	return s+"…"

# 记分板面板区域：行数按实际参战者决定，主界面与关闭键都按同一块区域摆放。
func board_rect():
	var n=1
	for team in 2:
		var side=me%2 if team==0 else 1-me%2
		var c=0
		for j in 3:
			var b=game.players[side+j*2]
			if not b.get("dummy",false) and not b.get("parked",false): c+=1
		n=maxi(n,c)
	var h=120+n*66+44
	return Rect2(190,round(360-h*.5),900,h)

# 双队记分板：我方在左，敌方在右，每侧按房间席位顺序列出真实参战者（训练场木桩不计入）。
func scoreboard():
	var rows=[[],[]]
	for team in 2:
		var side=me%2 if team==0 else 1-me%2
		for j in 3:
			var b=game.players[side+j*2]
			if not b.get("dummy",false) and not b.get("parked",false): rows[team].append(b)
	var rect=board_rect()
	var h=rect.size.y
	var y0=rect.position.y
	draw_rect(Rect2(0,0,1280,720),Color("04101fcc"))
	box(190,y0,900,h,Color("0a1c3cf2"),30)
	_frame(190,y0,900,h,Color("356ad0"),30,3)
	txt("记分板",232,y0+48,34,GOLD)
	if mode=="training":
		txt("训练模式",700,y0+46,20,Color("a8c3ee"),266)
	else:
		var t=ceili(maxf(0,game.left))
		txt("剩余  %02d:%02d"%[t/60,t%60],700,y0+46,20,Color("a8c3ee"),266)
	for team in 2:
		var side=me%2 if team==0 else 1-me%2
		var x=214+team*452
		var w=418
		var c=Color("56dbff") if team==0 else Color("ff6577")
		box(x+4,y0+66,w-8,52,Color(c.darkened(0.72),0.92),14)
		_frame(x+4,y0+66,w-8,52,c.darkened(0.2),14,2)
		var label="我方" if team==0 else "敌方"
		var total=game.score(side)
		if team==0:
			txt(label,x+16,y0+101,22,c)
			txt("队伍击杀",x+w-152,y0+99,17,Color("bcd4ff"),104)
			txt(str(total),x+w-46,y0+105,28,Color.WHITE,40)
		else:
			txt(str(total),x+8,y0+105,28,Color.WHITE,40)
			txt("队伍击杀",x+52,y0+99,17,Color("bcd4ff"),104)
			txt(label,x+w-58,y0+101,22,c,58)
		var cols=[x+196,x+248,x+300,x+352]
		for j in 4:
			# 表头独立一行放在 y0+148，首行高亮框从 y0+174 开始，中间保留明确间距。
			txt(["击杀","死亡","助攻","伤害"][j],cols[j]-26,y0+148,17,Color("8fb3e6"),80)
		for k in rows[team].size():
			var b=rows[team][k]
			var y=y0+200+k*66
			var mine=b.id==me
			if mine:
				box(x+6,y-26,w-12,58,Color("1e4482"),12)
				_frame(x+6,y-26,w-12,58,Color("52edcd"),12,2)
			disc(x+32,y+2,22,INK)
			disc(x+32,y+2,19,Color(R.TINT[b.hero]).darkened(.34))
			avatar_badge(Vector2(x+32,y+2),44,b.hero,profile.has_custom() and mine)
			if b.dead>0: disc(x+32,y+2,19,Color("1a142bbf"))
			var entry=_room_entry(b.id)
			var who=str(entry[1]) if entry!=null and str(entry[1])!="" else ""
			var name=fit(R.DATA[b.hero][0] if b.hero!=10 else "壮壮妈",20 if b.hero!=19 else 13,112)
			var shown=(("你  " if mine else "")+(who if who!="" else name))
			txt(fit(shown,20 if b.hero!=19 else 13,132),x+62,y+8,20 if b.hero!=19 else 13,Color("7dffb1") if mine else Color.WHITE,132)
			txt(fit((name+"   "+tag(b)) if who!="" else tag(b),14,132),x+62,y+26,14,Color("93b4e6"),80)
			var values=[b.k,b.d,b.a,b.damage]
			for j in 4:
				txt(str(values[j]),cols[j]-26,y+7,22,Color.WHITE,80)
	txt("VS",632,y0+101,19,GOLD,36)

# Esc 暂停面板：只遮挡画面，不改动对局数据；按钮由 main.pause_menu 创建。
func pause_overlay():
	draw_rect(Rect2(0,0,1280,720),Color(0.02,0.05,0.10,0.72))
	box(420,112,440,500,Color("0a1c3cf6"),30)
	_frame(420,112,440,500,Color("356ad0"),30,3)
	txt("暂 停",420,180,42,GOLD,440)
	txt("按 Esc 也可以继续对局",420,208,17,Color("a8c3ee"),440)
	txt("音乐音量",472,380,18,MINT)
	txt("音效音量",472,440,18,MINT)

func warm_overlay():
	if warm_e<0 or warm_e>=WARM_TOTAL: return
	var e=warm_e
	var fade=clampf(1.0-e/0.65,0.0,1.0)
	if fade>0.01:
		draw_rect(Rect2(0,0,1280,720),Color(0.02,0.04,0.09,0.94*fade))
	# 上下黑边：随暗场淡入，倒计时结束即收回。
	var bars=clampf(1.4-e*2.2,0.0,1.0) if e<WARM_FIGHT else 0.0
	if bars>0.01:
		draw_rect(Rect2(0,0,1280,52*bars),Color(0.01,0.02,0.05,0.92*bars))
		draw_rect(Rect2(0,720-52*bars,1280,52*bars),Color(0.01,0.02,0.05,0.92*bars))
	if e<1.2:
		var a=clampf(1.0-absf(e-0.58)/0.58,0.0,1.0)
		txt("暮 潮 港",340,352,58,Color(1,1,1,a),600)
		txt("T I D E   H A R B O R",440,390,17,Color(0.62,0.88,1.0,a),400)
	if e>=0.65 and e<3.65:
		var idx=int(e-0.65)
		var frac=(e-0.65)-idx
		var n=3-idx
		var pop=1.0+0.22*maxf(0.0,0.22-frac)/0.22
		var a=clampf(frac/0.1,0,1)
		draw_circle(Vector2(640,340),84+frac*64,Color(0.24,0.62,0.92,0.16*(1-frac)))
		draw_arc(Vector2(640,340),84+frac*20,-PI/2,TAU*clampf(frac,0,1)-PI/2,48,Color(MINT,0.5*(1-frac)),5,true)
		txt(str(n),340,380,int(124*pop),GOLD,600)
		var hint=["潮水正在退去","双方在三秒后交火","准备开战"][idx]
		txt(hint,440,596,21,Color(0.78,0.92,1.0,clampf(frac/0.25,0,1)),400)
	elif e>=3.65:
		var a=clampf((e-3.65)/0.08,0,1)
		var k=clampf((WARM_TOTAL-e)/0.2,0,1)
		draw_rect(Rect2(0,100,1280,100),Color(0.01,0.03,0.07,0.9*a))
		draw_rect(Rect2(0,100,1280,3),Color(0.99,0.83,0.35,0.9*a))
		draw_rect(Rect2(0,197,1280,3),Color(0.99,0.83,0.35,0.9*a))
		txt("开 战",390,172,62,Color(1,0.87,0.34,a*k+0.15*(1-k)),500)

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
			if a.hero==19: hero_name=fit(hero_name,12,135)
			var labels=["你" if a.id==me else tag(a),hero_name,a.k,a.d,a.damage]
			for j in 5:
				txt(labels[j],[604,737,888,987,1093][j],y,21 if not (j==1 and a.hero==19) else 12,c,[116,139,99,99,124][j])
			row+=1

var origin=Vector2.ZERO
var stick=Vector2.ZERO
var joystick=-1

func camera():
	var margin=CENTER/SCALE_MAP-Vector2(205,112)
	return hero_pos(game.players[me]).clamp(margin,Battle.SIZE-margin)
