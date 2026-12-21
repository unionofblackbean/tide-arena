extends "res://view.gd"

const PORT=27641
var slots={1:0}
var picks={}
var route=0
var server_ip=""
var sound=preload("res://sound.gd").new()
var audio_state=0
var heard=[]
var step_time=0.0
var join_timeout=0.0
var inputs=[]
var stale=[]
var frame=0
var pending=0
var fingers={}
var args=OS.get_cmdline_user_args()
var panel=Control.new()
var address
var notice
var board_button=null
var warm_beat=-1
var warm_send=0.0

var error_text=""
var last_frame=-1

func _ready():
	font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","Droid Sans Fallback","Arial"])
	font.font_weight=800
	var theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=23
	panel.theme=theme
	add_child(panel)
	add_child(sound)
	for i in 6:
		inputs.append([Vector2.ZERO,Vector2.ZERO,0])
		stale.append(0.0)
	var keys=[KEY_A,KEY_D,KEY_W,KEY_S,KEY_E,KEY_Q,KEY_ESCAPE]
	var names=["left","right","up","down","burst","nova","back"]
	for i in keys.size():
		var ev=InputEventKey.new()
		ev.physical_keycode=keys[i]
		InputMap.add_action(names[i])
		InputMap.action_add_event(names[i],ev)
	var mouse=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	InputMap.add_action("attack")
	InputMap.action_add_event("attack",mouse)
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(disconnected)
	multiplayer.connected_to_server.connect(func():print("connected_to_server"))
	multiplayer.server_disconnected.connect(host_left)
	multiplayer.connection_failed.connect(func():leave("连接失败，请检查 IP 和网络"))
	menu()
	if "--pick" in args: select_screen(0)
	if "--hero" in args: select_hero(clampi(int(args[args.find("--hero")+1]),0,R.DATA.size()-1))
	if "--host" in args: host()
	if "--join" in args: join_room()
	if "--touch" in args: touch=true
	if "--play" in args: start()
	if "--train" in args: start_training()
	if "--demo" in args:
		chosen=13
		start()
		for i in 6:
			game.players[i].p=Vector2(800,800)+[Vector2(0,155),Vector2(122,-100),Vector2(-205,175),Vector2(-152,-70),Vector2(234,165),Vector2(286,-30)][i]
		game.players[0].aim=Vector2.UP
		if "--grass" in args:
			game.players[0].p=Vector2(792,1098)
			game.players[2].p=Vector2(504,781)
			game.players[1].p=Vector2(1100,800)
			for b in game.players: b.bot=false
		if "--results" in args: finish()
	if "--nowarm" in args: warm_e=-1
	if "--capture" in args and OS.has_feature("editor"): capture()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().auto_accept_quit=false
		shutdown()
	# 窗口失焦时收起记分板，避免按住 Tab 时切窗导致面板常驻。
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if board: close_board()

func shutdown():
	sound.silence()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func capture():
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../"+mode+".png"))
	shutdown()

func clear_panel():
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	board_button=null
	fingers.clear()
	stick=Vector2.ZERO
	joystick=-1
	pending=0

func button(title,x,y,w,h,tint,action):
	var b=Button.new()
	b.text=title
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.focus_mode=Control.FOCUS_NONE
	for state in ["normal","hover","pressed"]:
		var box=StyleBoxFlat.new()
		box.set_corner_radius_all(16)
		box.bg_color=tint.lightened(0.13 if state=="hover" else 0.0)
		box.border_color=tint.darkened(0.35)
		box.border_width_bottom=2 if state=="pressed" else 6
		b.add_theme_stylebox_override(state,box)
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,INK if tint==GOLD or tint==MINT else Color.WHITE)
	b.pressed.connect(func(): sound.play(chosen,"ui"))
	b.pressed.connect(action)
	panel.add_child(b)
	return b

func menu():
	clear_panel()
	mode="menu"
	warm_e=-1
	warm_beat=-1
	board=false
	training=null
	sound.music("menu")
	audio_button()
	button("快速试玩   ▶",735,246,384,70,GOLD,select_screen.bind(0))
	button("训练场",735,328,384,64,MINT,select_screen.bind(3))
	button("创建房间",735,404,384,58,BLUE,select_screen.bind(1))
	address=LineEdit.new()
	address.position=Vector2(735,474)
	address.size=Vector2(233,56)
	address.text=server_ip
	address.placeholder_text="输入房主 IP"
	address.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_DEFAULT
	panel.add_child(address)
	button("加入",982,474,137,56,BLUE,select_screen.bind(2))
	notice=Label.new()
	notice.position=Vector2(735,548)
	notice.text=error_text
	notice.add_theme_font_size_override("font_size",18)
	panel.add_child(notice)

func audio_button():
	var b=button("",32,28,150,46,INK,func():pass)
	b.text=["声音  开","仅音效","静音"][audio_state]
	b.pressed.connect(func():
		audio_state=(audio_state+1)%3
		b.text=["声音  开","仅音效","静音"][audio_state]
		sound.set_levels(0.8 if audio_state==0 else 0.0,0.0 if audio_state==2 else 0.9))

func select_screen(path):
	if mode=="menu": server_ip=address.text.strip_edges()
	if path==2 and not server_ip.is_valid_ip_address():
		notice.text="请输入有效的房主 IP"
		return
	route=path
	clear_panel()
	mode="pick"
	button("返回",42,28,115,52,INK,menu)
	for i in R.DATA.size():
		var b=Button.new()
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.position=cell(i)
		b.size=Vector2(128,112)
		b.pressed.connect(select_hero.bind(i))
		panel.add_child(b)
	for i in 3:
		var b=Button.new()
		b.flat=true
		b.position=Vector2(851,342+i*80)
		b.size=Vector2(370,78)
		b.pressed.connect(preview.bind(i))
		panel.add_child(b)
	button(["开始试玩","创建房间","加入房间","进入训练场"][route],861,613,348,69,GOLD,confirm_pick)
	select_hero(chosen)

func select_hero(id):
	chosen=id
	preview_at=-10
	sound.play(id,"ui")
	sound.speech.stop()
	sound.say(id,"pick")

func preview(i):
	sound.say(chosen,["a","e","q"][i])
	preview_at=clock
	preview_kind=i+2
	sound.play(chosen,["a","e","q"][i])

func confirm_pick():
	if route==0: start()
	elif route==1: host()
	elif route==3: start_training()
	else: join_room()

func leave(reason=""):
	picks.clear()
	join_timeout=0

	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	slots={1:0}
	me=0
	last_frame=-1
	error_text=reason
	warm_e=-1
	training=null
	menu()

func host():
	var peer=ENetMultiplayerPeer.new()
	if peer.create_server(PORT,5)!=OK:
		leave("开房失败，端口可能已被占用")
		return
	multiplayer.multiplayer_peer=peer
	clear_panel()
	mode="lobby"
	local_ip=""
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			local_ip+=ip+"  "
	button("开始对战",458,475,364,72,GOLD,start)
	button("返回",44,40,124,54,BLUE,leave)

func join_room():
	var ip=server_ip
	if "--join" in args: ip="127.0.0.1"
	if not ip.is_valid_ip_address():
		notice.text="请输入有效的 IP 地址"
		return
	var peer=ENetMultiplayerPeer.new()
	if peer.create_client(ip,PORT)!=OK:
		leave("无法创建连接")
		return
	multiplayer.multiplayer_peer=peer
	clear_panel()
	mode="waiting"
	join_timeout=10
	button("返回",44,40,124,54,BLUE,leave)

func connected(id):
	print("peer_connected ",id)
	if not multiplayer.is_server():
		if id==1: register.rpc_id(1,chosen)
		return

@rpc("any_peer","call_remote","reliable")
func register(hero:int):
	var id=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or slots.has(id) or hero<0 or hero>=R.DATA.size(): return
	for i in range(1,6):
		if i not in slots.values():
			slots[id]=i
			picks[i]=hero
			registered.rpc_id(id,i)
			if mode=="play":
				var old=game.players[i]
				var fresh=game.dict_player(i,hero)
				for k in ["k","d","a","damage","p"]: fresh[k]=old[k]
				game.players[i]=fresh
				game.init_hero(fresh)
				game.objects=game.objects.filter(func(o):return o.id!=i)
				game.shots=game.shots.filter(func(s):return s[2]!=i)
				game.players[i].bot=false
				# 迟到玩家：房主还在开场则按剩余进度对齐倒计时；已开打则不重播开场，直接进入实战。
				begin.rpc_id(id,i,game.players.map(func(p):return p.hero),warming())
			return

@rpc("authority","call_remote","reliable")
func registered(seat:int):
	me=seat
	join_timeout=0

func disconnected(id):
	print("peer_disconnected ",id)
	if slots.has(id):
		var i=slots[id]
		slots.erase(id)
		picks.erase(i)
		game.players[i].bot=true
		inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]

func start():
	var pool=range(R.DATA.size())
	pool.erase(chosen)
	pool.shuffle()
	var ids=[chosen]
	for i in range(1,6): ids.append(picks.get(i,pool.pop_back()))
	if "--demo" in args: ids=[13,6,4,1,0,8]
	game=Battle.new(ids)
	if "--smoke" in args: game.left=8
	for id in slots:
		game.players[slots[id]].bot=false
		if id!=1: begin.rpc_id(id,slots[id],ids,true)
	begin(0,ids,true)

const Training=preload("res://training.gd")

# 独立训练场：单人本地，走自己的入口与规则，不占用实战倒计时，也不写入任何对局数据。
func start_training():
	clear_panel()
	training=Training.new()
	training.setup(chosen)
	game=training
	mode="training"
	me=0
	warm_e=-1
	board=false
	frame=0
	visual.clear()
	heard=[]
	for seat in 6: heard.append([0,0,0])
	seen_hp=[]
	for seat in 6: seen_hp.append([0,0])
	previous_kills=0
	previous_energy=0
	inputs[0]=[Vector2.ZERO,Vector2.ZERO,0]
	sound.music("play")
	sound.play(chosen,"spawn")
	button("重置训练",20,150,182,48,MINT,func(): training.reset())
	button("技能就绪",20,206,182,48,GOLD,func(): training.ready_skills())
	button("移动靶  开/关",20,262,182,48,BLUE,func(): training.toggle_movers())
	button("换角色",1090,18,170,50,BLUE,reopen_pick)
	button("退出",1090,76,170,50,INK,leave)

func reopen_pick():
	training=null
	mode="pick"
	route=3
	select_screen(3)

# 鼠标悬停在界面按钮上时，左键点击只作用于按钮，不算战斗输入。
func over_button():
	return get_viewport().gui_get_hovered_control()!=null

func open_board():
	if board or mode not in ["play","training"]: return
	board=true
	stick=Vector2.ZERO
	pending=0
	joystick=-1
	fingers.clear()
	# 面板期间隔离下层 GUI：原有按钮全部隐藏并禁用，只保留记分板自己的关闭键。
	for c in panel.get_children():
		if c is BaseButton and not c.has_meta("board_hidden"):
			c.set_meta("board_hidden",c.visible)
			c.visible=false
			c.disabled=true
	# PC 端不提供右上角关闭叉：按住 Tab 显示、松开即关；触屏保留可点按的「收起」入口。
	if board_button==null and touch:
		var r=board_rect()
		board_button=button("收起",r.end.x-116,r.position.y+14,90,54,INK,close_board)
		board_button.add_theme_font_size_override("font_size",22)

func close_board():
	if not board and board_button==null: return
	board=false
	if board_button:
		panel.remove_child(board_button)
		board_button.queue_free()
		board_button=null
	# 收起面板后恢复下层的按钮（退出键的显隐仍由 _process 按状态接管）。
	for c in panel.get_children():
		if c.has_meta("board_hidden"):
			c.visible=c.get_meta("board_hidden")
			c.disabled=false
			c.remove_meta("board_hidden")
	stick=Vector2.ZERO
	pending=0
	joystick=-1
	fingers.clear()

func toggle_board():
	if board: close_board()
	else: open_board()

func warm_tick(dt):
	var was=warm_e
	# 房主按自己的时钟推进开场；客户端 3/2/1 按本地时钟播放，但停在开战线前等房主的可靠开战信号 go()。
	if multiplayer.is_server() or warm_e<WARM_FIGHT-0.12 or warm_e>=WARM_FIGHT:
		warm_e+=dt
	if was<WARM_FIGHT and warm_e>=WARM_FIGHT and multiplayer.is_server():
		go.rpc()
	# 只在真正的倒计时阶段清零本地输入；开战后 warm_e 还要走完 0.65 秒的淡出尾巴，这期间不能再吞按键。
	if warm_e<WARM_FIGHT:
		pending=0
		stick=Vector2.ZERO
		if joystick>=0: joystick=-1
		fingers.clear()
	if warm_e<WARM_FIGHT and warm_e>=0.65:
		var beat=3-int(minf(2.99,warm_e-0.65))
		if beat!=warm_beat:
			warm_beat=beat
			sound.play(chosen,"ui")
	elif warm_e>=WARM_FIGHT and warm_beat!=-9:
		warm_beat=-9
		sound.play(chosen,"spawn")
	if multiplayer.is_server():
		warm_send-=dt
		if warm_send<=0.0:
			warm_send=0.18
			stage.rpc(roundi(warm_e*100))
	if warm_e>=WARM_TOTAL: warm_e=-1.0

# 房主下发开场阶段，客户端据此对齐同一个倒计时进度（不越过开战线）。
@rpc("authority","call_remote","unreliable_ordered")
func stage(centi:int):
	if mode!="play" or warm_e<0 or warm_e>=WARM_FIGHT: return
	warm_e=maxf(warm_e,minf(centi*0.01,WARM_FIGHT-0.12))

# 房主真正解除开场（可以出招）那一刻下发的可靠开战信号，客户端据此对齐到同一开战时刻。
@rpc("authority","call_remote","reliable")
func go():
	if mode!="play" or warm_e<0 or warm_e>=WARM_FIGHT: return
	warm_e=WARM_FIGHT

@rpc("authority","call_remote","reliable")
func begin(i:int,ids:Array,warm:bool):
	if i!=0: game=Battle.new(ids)
	sound.music("play")
	sound.play(ids[i],"spawn")
	heard=[]
	previous_kills=0
	previous_energy=0
	for seat in 6: heard.append([0,0,0])
	seen_hp=[]
	for seat in 6: seen_hp.append([0,0])
	streak=0
	visual.clear()
	join_timeout=0
	me=i
	clear_panel()
	mode="play"
	frame=0
	won_time=0
	# 开场阶段：暗场淡入 + 暮潮港 + 3/2/1，零秒才开打；已开局后才加入的玩家 (warm=false) 直接进入实战，不重播开场。
	warm_e=0.0 if warm else -1.0
	warm_beat=-1
	warm_send=0.0
	board=false
	for k in 6: inputs[k]=[Vector2.ZERO,Vector2.ZERO,0]
	exit_button=button("退出",1154,22,102,48,INK,leave)

@rpc("any_peer","call_remote","unreliable_ordered")
func submit(move:Vector2,aim:Vector2,mask:int):
	var id=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not slots.has(id) or mode!="play": return
	# 开场阶段房主不接受任何操作，提前按下的键不会在开战时结算。
	if warming(): return
	if not move.is_finite() or not aim.is_finite() or move.length()>1.01 or aim.length()>1.01: return
	var i=slots[id]
	inputs[i]=[move,aim,(mask&7)|inputs[i][2]]
	stale[i]=0.0

@rpc("authority","call_remote","unreliable_ordered")
func receive(n:int,packet:PackedByteArray):
	if n<=last_frame or mode!="play": return
	var data=bytes_to_var(packet.decompress_dynamic(131072,FileAccess.COMPRESSION_DEFLATE))
	last_frame=n
	game.left=data[0]
	for p in data[1].size():
		var a={}
		for j in NET_FIELDS.size():
			if data[1][p][j]!=null: a[NET_FIELDS[j]]=data[1][p][j]
		data[1][p]=a
	game.players=data[1]
	game.shots=unpack_shots(data[2])
	game.effects=data[3]
	game.objects=[]
	for o in data[4]:
		game.objects.append({"id":o[0],"type":o[1],"p":o[2],"r":o[3],"stage":o[4],"life":o[5],"fraction":o[6],"dir":o[7]})
	play_events()
	if "--smoke" in args and n%60==0: print("sync ",n," ",me," ",game.players[me].p," ",game.players[me].cd)
	if game.left<=0: finish()

@rpc("authority","call_remote","reliable")
func result(n:int,data:PackedByteArray):
	receive(n,data)

func finish():
	close_board()
	mode="end"
	warm_e=-1
	sound.music("end")
	sound.play(mvp().hero,"win")
	if multiplayer.is_server() and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.refuse_new_connections=true
	clear_panel()
	button("返回主界面",818,584,300,65,GOLD,leave)
	if "--smoke" in args:
		print("SCORES ",game.score(0)," ",game.score(1))
		print("RESULT ",game.ranking().map(func(a):return [a.id,a.k,a.d,a.damage]))
		get_tree().create_timer(1).timeout.connect(shutdown)

func _input(e):
	# PC：按住 Tab 才显示记分板，松开就关；长按重复事件忽略。
	if e is InputEventKey and e.physical_keycode==KEY_TAB and not e.echo:
		if e.pressed: open_board()
		elif board: close_board()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("back") and mode!="menu":
		if board: close_board()
		else: leave()
		return
	if mode not in ["play","training"]: return
	if e is InputEventScreenTouch:
		touch=true
		# 手机点顶部比分：复开/收起同一个记分板，面板打开时也保留这个切换入口。
		if e.pressed and mode=="play" and not warming():
			if Rect2(396,14,146,72).has_point(e.position) or Rect2(738,14,146,72).has_point(e.position):
				toggle_board()
				return
	# 记分板显示期间只拦截自己的战斗输入，对局与其他人继续。
	if board: return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x<600 and joystick<0:
				joystick=e.index
				origin=e.position
			else:
				for i in 3:
					if e.position.distance_to(PADS[i])<65:
						fingers[e.index]=i
						pending|=1<<i
		else:
			fingers.erase(e.index)
			if joystick==e.index:
				joystick=-1
				stick=Vector2.ZERO
	if e is InputEventScreenDrag and e.index==joystick:
		stick=((e.position-origin)/75).limit_length()
	# 训练场与实战共用真实键盘/鼠标/触控输入；只有实战开场倒计时期间不接受任何动作。
	if warming(): return
	if not touch and e.is_action_pressed("attack") and not over_button(): pending|=1
	if e.is_action_pressed("burst"): pending|=2
	if e.is_action_pressed("nova"): pending|=4

var previous_kills=0
var previous_energy=0
var seen_hp=[]

func hero_label(h):
	if h==10: return "壮壮妈"
	if h==19 or h==21: return R.full_name(h)
	return R.DATA[h][0]

# 命中/击败反馈统一在这里判定：扣血比对既能覆盖护盾吸收，也能在联机时用快照差值还原。
func play_events():
	if seen_hp.size()<game.players.size():
		seen_hp.clear()
		for b in game.players: seen_hp.append([b.hp,b.shield])
	var a=game.players[me]
	var victims=[]
	var me_died=false
	var self_loss=0
	for b in game.players:
		var prev=heard[b.id]
		var last=seen_hp[b.id]
		var loss=(last[0]+last[1])-(b.hp+b.shield)
		last[0]=b.hp
		last[1]=b.shield
		if prev[2]!=b.d:
			if b.id==me:
				sound.say(b.hero,"death")
				me_died=true
			sound.play(b.hero,"death")
			prev[2]=b.d
			victims.append(b)
		if b.dead!=0: continue
		var pan=(b.p.x-a.p.x)/590.0
		if prev[0]!=b.seq and b.action>=2 and b.time<0.15:
			if b.id==me: sound.say(b.hero,["a","e","q"][b.action-2])
			sound.play(b.hero,["a","e","q"][b.action-2],pan)
		if loss>0:
			# 按伤害量切换到重击音，比只看 hitseq 更能体现「这一下很疼」。
			sound.play(b.hero,"heavy" if loss>=120 else "hit",pan)
			if b.id==me:
				self_loss=maxi(self_loss,roundi(loss))
				if loss>=40 and mode!="training": add_float(b.p,loss,true)
			elif mode!="training" and game.visible(a,b):
				add_float(b.p,loss,false)
				if loss>=90: shake=maxf(shake,clampf(loss/26.0,2.0,9.0))
		prev[0]=b.seq
		prev[1]=b.hitseq
	if self_loss>=100:
		sound.play(a.hero,"hurt")
		hurt=maxf(hurt,clampf(self_loss/260.0,.3,.95))
		shake=maxf(shake,clampf(self_loss/18.0,3.0,12.0))
	if a.k>previous_kills:
		sound.say(a.hero,"kill")
		sound.play(a.hero,"kill")
		if mode!="training":
			streak+=1
			var tag="击杀" if streak<2 else ("双杀" if streak==2 else ("三杀" if streak==3 else "横扫 ×%d"%streak))
			pop_banner(tag,hero_label(victims[0].hero) if not victims.is_empty() else "",GOLD,1.8)
			flash=maxf(flash,.6)
			shake=maxf(shake,10.)
	if me_died and mode!="training":
		streak=0
		# 复活倒计时面板本身已经报秒数，这里只留一个够狠的「阵亡」，不重复信息。
		pop_banner("阵亡","",Color("ff5a63"),1.6)
		flash=maxf(flash,.7)
		hurt=1.0
		shake=maxf(shake,16.)
	if a.energy>=100 and previous_energy<100: sound.say(a.hero,"ready")
	previous_energy=a.energy
	previous_kills=a.k
	if a.dead>0: step_time=-1
	elif step_time<0:
		sound.play(a.hero,"spawn")
		step_time=clock
	elif a.moving and step_time<=clock:
		sound.play(a.hero,"step")
		step_time=clock+0.245

func _physics_process(dt):
	if join_timeout>0:
		join_timeout-=dt
		if join_timeout<=0: leave("连接超时，请检查房主 IP")
	if mode=="lobby":
		count=slots.size()
		if "--smoke" in args and count==6: start()
	if mode=="training":
		train_step(dt)
		return
	if mode!="play": return
	# 开场阶段：冻结移动、技能、机器人与对局时钟，只推进倒计时。
	if warm_e>=0:
		warm_tick(dt)
		if warm_e>=0 and warm_e<WARM_FIGHT: return
	frame+=1
	var move=Vector2.ZERO
	var aim=Vector2.ZERO
	if board:
		# 记分板打开：只清零自己的本地移动、攻击与触控拖动；房主模拟、对局计时和其他玩家照常继续。
		stick=Vector2.ZERO
		pending=0
		joystick=-1
		fingers.clear()
	else:
		move=Input.get_vector("left","right","up","down")+stick
		if not touch:
			aim=(get_global_mouse_position()-screen(game.players[me].p))/SCALE_MAP
			aim=(aim/495.0).limit_length() if game.players[me].hero==18 else aim.normalized()
			if Input.is_action_pressed("attack") and not over_button(): pending|=1
		if 0 in fingers.values(): pending|=1
		if "--smoke" in args:
			move=game.players[me].p.direction_to(Battle.SIZE/2)
			aim=move
			pending=7
	if not multiplayer.is_server():
		if pending&6:
			ability.rpc_id(1,move.limit_length(),aim,pending)
		else:
			submit.rpc_id(1,move.limit_length(),aim,pending)
		pending=0
		return
	inputs[0]=[move.limit_length(),aim,pending]
	pending=0
	for i in range(1,6):
		stale[i]+=dt
		if stale[i]>0.25: inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]
	game.tick(dt,inputs)
	play_events()
	for i in range(1,6): inputs[i][2]=0
	if frame%2==0 or game.left<=0:
		for id in slots:
			if id==1: continue
			var i=slots[id]
			if "--smoke" in args and frame%60==0: print("sync ",frame," ",i," ",game.players[i].p," ",game.players[i].cd)
			if game.left<=0: result.rpc_id(id,frame,packet_for(i))
			else: receive.rpc_id(id,frame,packet_for(i))
	if game.left<=0: finish()

# 训练场的单帧推进：只驱动本机玩家，靶子保持不动也不主动出招。
func train_step(dt):
	frame+=1
	var a=game.players[me]
	var move=Vector2.ZERO
	var aim=Vector2.ZERO
	if board:
		# 记分板打开：本地移动、攻击与触控拖动每帧清零，靶子与冷却照常推进。
		stick=Vector2.ZERO
		pending=0
		joystick=-1
		fingers.clear()
	else:
		move=Input.get_vector("left","right","up","down")+stick
		if not touch:
			aim=(get_global_mouse_position()-screen(a.p))/SCALE_MAP
			aim=(aim/495.0).limit_length() if a.hero==18 else aim.normalized()
			if Input.is_action_pressed("attack") and not over_button(): pending|=1
		if 0 in fingers.values(): pending|=1
	inputs[0]=[move.limit_length(),aim,pending]
	pending=0
	for i in [1,3,5]: inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]
	game.tick(dt,inputs)
	play_events()



func host_left():
	if mode!="end":
		leave("房主已离开")



@rpc("any_peer","call_remote","reliable")
func ability(move:Vector2,aim:Vector2,mask:int):
	submit(move,aim,mask)

# Eight bytes per visible shot: position, direction, owner/class, drawing kind and height.
# Only the host simulates collision, hit and lifetime; clients only restore display shape.
const SHOT_KINDS=["a","missile","bean","code","basketball","raid_rocket","flame","yarn","chicken","ice","lantern","pancake"]
func packet_for(i):
	var data=game.snapshot(i)
	# Compact visible combatants into a fixed field order.
	for p in data[1].size():
		var a=data[1][p]
		data[1][p]=NET_FIELDS.map(func(key):return a.get(key))
	var buf=PackedByteArray()
	buf.resize(data[2].size()*8)
	var offset=0
	for s in data[2]:
		buf.encode_u16(offset,roundi(s[0].x))
		buf.encode_u16(offset+2,roundi(s[0].y))
		buf[offset+4]=roundi((s[1].angle()+PI)*255/TAU)
		buf[offset+5]=s[2]*4+s[3]
		var kind_id=SHOT_KINDS.find(str(s[6])) if s.size()>6 else 0
		buf[offset+6]=kind_id if kind_id>=0 else 0
		buf[offset+7]=clampi(roundi(float(s[8].get("alt",0.0))) if s.size()>8 and s[8] is Dictionary else 0,0,255)
		offset+=8
	data[2]=buf
	return var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE)

func unpack_shots(buf:PackedByteArray):
	var shots=[]
	for i in range(0,buf.size(),8):
		var p=Vector2(buf.decode_u16(i),buf.decode_u16(i+2))
		var dir=Vector2.RIGHT.rotated(buf[i+4]*TAU/255-PI)
		var kind_id=buf[i+6]
		var kind=SHOT_KINDS[kind_id] if kind_id<SHOT_KINDS.size() else "a"
		var alt=float(buf[i+7])
		shots.append([p,dir,buf[i+5]>>2,buf[i+5]&3,0.0,0,kind,0,{"alt":alt}])
	return shots


const NET_FIELDS=Battle.PUBLIC+Battle.FULL+["cd","energy","charges","info","blind","mist","bug","lag","slow","weaken","ball_n","puppet","puppet_by","flat"]
