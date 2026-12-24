extends "res://view.gd"

const PORT=27641
# slots: peer_id -> 房间席位（0/2/4 红队，1/3/5 蓝队）；picks: 席位 -> 英雄
var slots={1:0}
var picks={}
var pick_ready={}
var names={}
var avatars={}
var route=0
var id_field=null
var setup_notice=null
var room_notice=null
var fill_ai=true
var net_busy=false
var auto_start=6
var host_port=PORT
var host_peer_id=1
var is_room_host=false
var code_field=null
var join_notice=null
var pick_confirm_btn=null
var lobby_endpoint=""
var lobby_request=0
var round_id=0
var mouse_attack=false
var empty_time=0.0
var idle_limit=900.0
var sound=preload("res://sound.gd").new()
var audio_state=0
var heard=[]
# 场地事件（拾取/弹射/落地/踩泥）按特效序号播报，同一件事只响一次。
var seen_cues={}
var step_time=0.0
var join_timeout=0.0
var inputs=[]
var stale=[]
var frame=0
var pending=0
var fingers={}
var args=OS.get_cmdline_user_args()
var panel=Control.new()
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
	multiplayer.connection_failed.connect(func():leave("连接失败，请检查网络后重试"))
	profile.load_all()
	lobby_endpoint=profile.lobby
	audio_state=profile.audio_state
	sync_audio()
	dedicated="--dedicated" in args
	if "--port" in args and args.size()>args.find("--port")+1: host_port=int(args[args.find("--port")+1])
	if "--auto" in args and args.size()>args.find("--auto")+1: auto_start=clampi(int(args[args.find("--auto")+1]),2,6)
	if "--room-code" in args and args.size()>args.find("--room-code")+1: room_code=str(args[args.find("--room-code")+1]).strip_edges().to_upper()
	if "--lobby" in args and args.size()>args.find("--lobby")+1: lobby_endpoint=args[args.find("--lobby")+1]
	if "--idle" in args and args.size()>args.find("--idle")+1: idle_limit=maxf(1.,float(args[args.find("--idle")+1]))
	# 命令行直接开局的场景（自动测试、录像、直连）不打断，其余情况首次启动必须先设定 ID 和头像。
	var direct="--play" in args or "--train" in args or "--demo" in args or "--host" in args or "--join" in args
	menu()
	if "--room-code" in args and args.size()>args.find("--room-code")+1: room_code=str(args[args.find("--room-code")+1]).strip_edges().to_upper()
	if not profile.has_id() and not direct and not dedicated: setup(true)
	if "--pick" in args: select_screen(0)
	if "--hero" in args: select_hero(clampi(int(args[args.find("--hero")+1]),0,R.DATA.size()-1))
	if "--host" in args: host(host_port)
	if "--join" in args: join_room("",host_port)
	if "--touch" in args: touch=true
	if "--play" in args: start()
	if "--train" in args: start_training()
	if "--setup" in args: setup(true)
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
	if "--capture" in args:
		var wait=0.8
		if "--delay" in args and args.size()>args.find("--delay")+1: wait=float(args[args.find("--delay")+1])
		capture(wait)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().auto_accept_quit=false
		shutdown()
	# 窗口失焦时收起记分板，避免按住 Tab 时切窗导致面板常驻。
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if board: close_board()
		clear_combat_input()

func shutdown():
	sound.silence()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func capture(wait=0.8):
	await get_tree().create_timer(wait).timeout
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../Build/shots"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Build/shots/"+mode+".png"))
	shutdown()

func clear_panel():
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	board_button=null
	pause_nodes.clear()
	paused=false
	clear_combat_input()

func clear_combat_input():
	fingers.clear()
	stick=Vector2.ZERO
	joystick=-1
	pending=0
	mouse_attack=false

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

# 席位下方的紧凑按钮：空位是可点的「换位」，自己/已占席位用禁用态提示。
func room_button(title,rect,enabled,action,current=false,seat=-1):
	var b=Button.new()
	b.text=title
	b.position=rect.position
	b.size=rect.size
	b.focus_mode=Control.FOCUS_NONE
	b.disabled=not enabled
	b.add_theme_font_size_override("font_size",15)
	if seat>=0: b.set_meta("room_seat",seat)
	for state in ["normal","hover","pressed","disabled"]:
		var sb=StyleBoxFlat.new()
		sb.set_corner_radius_all(7)
		if state=="disabled":
			sb.bg_color=Color("102747")
			sb.border_color=Color("23406b")
		else:
			var base=Color("1a4178")
			sb.bg_color=base.lightened(0.14 if state=="hover" else (-0.08 if state=="pressed" else 0.0))
			sb.border_color=Color("4a85d0") if state=="normal" else Color("6ba7f0")
		sb.border_width_left=1
		sb.border_width_right=1
		sb.border_width_top=1
		sb.border_width_bottom=2
		b.add_theme_stylebox_override(state,sb)
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,Color("dceaff"))
	b.add_theme_color_override("font_disabled_color",Color("43bfa8") if current else Color("5d78a2"))
	if enabled:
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
	room_code=""
	sound.music("menu")
	audio_button()
	identity_badge()
	button("快速试玩   ▶",735,214,384,66,GOLD,select_screen.bind(0))
	button("训练场",735,288,384,56,MINT,select_screen.bind(3))
	button("加入房间",735,352,384,56,BLUE,join_code_screen)
	button("创建房间",735,416,384,56,BLUE,create_room_online)
	button("联机服务器",735,480,384,44,INK,server_screen)
	notice=Label.new()
	notice.position=Vector2(735,531)
	notice.size=Vector2(384,44)
	notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	notice.text=error_text
	notice.add_theme_font_size_override("font_size",18)
	notice.add_theme_color_override("font_color",Color("ffd76a"))
	panel.add_child(notice)

# 顶栏档案徽章：头像和 ID 都由 view 直接绘制（画在按钮下面），按钮只负责点开档案界面。
# 按钮底必须是透明的，否则半透明底会把下面的头像和 ID 压暗。
func identity_badge():
	var b=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.position=Vector2(196,28)
	b.size=Vector2(300,46)
	for state in ["normal","hover","pressed"]:
		var s=StyleBoxFlat.new()
		s.set_corner_radius_all(23)
		s.bg_color=Color(0,0,0,0) if state=="normal" else Color(0.10,0.21,0.42,0.20 if state=="hover" else 0.32)
		s.border_color=Color(0,0,0,0)
		b.add_theme_stylebox_override(state,s)
	b.pressed.connect(func(): sound.play(chosen,"ui"))
	b.pressed.connect(setup.bind(false))
	panel.add_child(b)

# 玩家档案用于修改 ID 与头像。
func setup(first=false):
	clear_panel()
	mode="setup"
	setup_first=first
	warm_e=-1
	board=false
	training=null
	room_code=""
	sound.music("menu")
	id_field=LineEdit.new()
	id_field.position=Vector2(400,236)
	id_field.size=Vector2(600,56)
	id_field.text=profile.id
	id_field.max_length=Profile.MAX_NAME
	id_field.placeholder_text="输入 2-12 个字"
	id_field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_DEFAULT
	id_field.add_theme_font_size_override("font_size",28)
	panel.add_child(id_field)
	for i in R.DATA.size():
		var b=Button.new()
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.position=avatar_cell(i)
		b.size=Vector2(56,56)
		b.pressed.connect(pick_avatar.bind(i))
		panel.add_child(b)
	button("上传头像",352,438,200,48,MINT,open_avatar_picker)
	setup_notice=Label.new()
	setup_notice.position=Vector2(300,556)
	setup_notice.size=Vector2(700,26)
	setup_notice.add_theme_font_size_override("font_size",19)
	setup_notice.add_theme_color_override("font_color",Color("ffd76a"))
	setup_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	setup_notice.text="ID 需要 2-12 个字" if first else ""
	panel.add_child(setup_notice)
	button("保存并进入",520,590,240,60,GOLD,apply_setup)
	if not first: button("返回",40,40,120,50,BLUE,menu)
	id_field.grab_focus()

func pick_avatar(i):
	profile.avatar=i
	profile.custom=false
	profile.save()
	forget_custom()
	sound.play(chosen,"ui")

# 头像选择：优先弹系统原生文件对话框（Windows 上就是资源管理器窗口），
# 平台不支持原生对话框时退回游戏内的文件浏览器。
func open_avatar_picker():
	var filters=PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; 头像图片"])
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var start=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if start.is_empty() or not DirAccess.dir_exists_absolute(start):
			start=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		DisplayServer.file_dialog_show("选择头像图片",start,"",false,DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,filters,avatar_picked)
		return
	var d=FileDialog.new()
	d.title="选择头像图片"
	d.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	d.access=FileDialog.ACCESS_FILESYSTEM
	d.filters=filters
	d.size=Vector2i(880,560)
	d.file_selected.connect(use_avatar)
	d.canceled.connect(func(): d.queue_free())
	d.close_requested.connect(func(): d.queue_free())
	add_child(d)
	d.popup_centered()

# 原生对话框回调：status 为 true 时 paths[0] 就是选中的图片。
func avatar_picked(ok,paths):
	if not ok or paths.is_empty(): return
	use_avatar(paths[0])

# Windows 原生对话框返回的是反斜杠路径，统一成正斜杠再交给 Image 读取。
func use_avatar(path):
	var file=str(path).replace("\\","/")
	if profile.set_avatar_from(file):
		forget_custom()
		if setup_notice: setup_notice.text="头像已更新，保存后其他人也能看到你的 ID"
		sound.play(chosen,"ui")
	elif setup_notice: setup_notice.text="这张图片读不出来，换一张 PNG / JPG 试试"

func apply_setup():
	var id=Profile.clean(id_field.text)
	if not Profile.valid(id):
		setup_notice.text="ID 需要 2-12 个字，且不能包含换行等控制字符"
		id_field.grab_focus()
		return
	profile.id=id
	profile.save()
	menu()

func identity_text():
	return profile.id if profile.id!="" else "未设置"

# 联机用的名字：档案没设好时用临时昵称，避免进不了房（界面首次启动仍会强制要求设定）。
func net_id():
	if profile.has_id(): return profile.id
	return "玩家%d"%((multiplayer.get_unique_id()%900)+100)

func audio_button():
	var b=button("",32,28,150,46,INK,func():pass)
	b.text=["声音  开","仅音效","静音"][audio_state]
	b.pressed.connect(func():
		cycle_audio()
		b.text=["声音  开","仅音效","静音"][audio_state])

func audio_text():
	return ["声音  开","仅音效","静音"][audio_state]

# 三态音频（开 / 仅音效 / 静音）叠加两路音量，全部存进本机档案。
func sync_audio():
	sound.set_levels(0.0 if audio_state>=1 else profile.music_vol, 0.0 if audio_state==2 else profile.sfx_vol)

func cycle_audio():
	audio_state=(audio_state+1)%3
	profile.audio_state=audio_state
	profile.save()
	sync_audio()

func build_pick_screen(label,action):
	clear_panel()
	mode="pick"
	button("返回",42,28,115,52,INK,leave)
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
	pick_confirm_btn=button(label,861,613,348,69,GOLD,confirm_pick)

func select_screen(path):
	route=path
	online_pick=false
	pick_locked=false
	pick_confirm_btn=null
	build_pick_screen(["开始试玩","创建房间","加入房间","进入训练场"][route],confirm_pick)
	select_hero(chosen)

# 房主开启对战后，房间里的所有玩家一起进入选角界面；顶部保留房间状态，底栏实时显示队友选择。
func open_online_pick():
	online_pick=true
	pick_locked=false
	route=4
	pick_confirm_btn=null
	build_pick_screen("确定选择",confirm_pick)
	select_hero(chosen)

func select_hero(id):
	chosen=id
	preview_at=-10
	sound.play(id,"ui")
	sound.speech.stop()
	sound.say(id,"pick")
	if online_pick and not pick_locked:
		if me>=0 and me<online_picks.size(): online_picks[me]=id
		if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
			pick_update_rpc.rpc_id(1,id)
		queue_redraw()

func preview(i):
	sound.say(chosen,["a","e","q"][i])
	preview_at=clock
	preview_kind=i+2
	sound.play(chosen,["a","e","q"][i])

func confirm_pick():
	if online_pick:
		if pick_locked: return
		pick_locked=true
		if pick_confirm_btn and is_instance_valid(pick_confirm_btn):
			pick_confirm_btn.text="已锁定"
			pick_confirm_btn.disabled=true
		if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
			pick_ready_rpc.rpc_id(1,chosen)
		return
	if route==0: start()
	elif route==1: create_room_online()
	elif route==2: join_code_screen()
	elif route==3: start_training()

func leave(reason=""):
	lobby_request+=1
	net_busy=false
	picks.clear()
	pick_ready.clear()
	names.clear()
	avatars.clear()
	room.clear()
	room_code=""
	fill_ai=true
	join_timeout=0
	online_pick=false
	pick_locked=false
	online_picks.clear()
	online_locked.clear()
	is_room_host=false
	host_peer_id=1
	code_field=null
	join_notice=null
	pick_confirm_btn=null

	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	slots={1:0}
	picks.clear()
	pick_ready.clear()
	me=0
	last_frame=-1
	error_text=reason
	warm_e=-1
	training=null
	menu()

# 建服：默认本机做房主；--dedicated（小区服/独立服）时不占席位，六个位置全部对外开放。
func host(port=PORT):
	var peer=ENetMultiplayerPeer.new()
	if peer.create_server(port,7)!=OK:
		leave("开房失败，端口可能已被占用")
		return
	multiplayer.multiplayer_peer=peer
	if dedicated: print("TAL_READY ",room_code)
	clear_panel()
	mode="lobby"
	fill_ai=true
	picks.clear()
	pick_ready.clear()
	names.clear()
	avatars.clear()
	if dedicated:
		slots={}
		me=0
		host_peer_id=0
		is_room_host=false
	else:
		slots={1:0}
		host_peer_id=1
		is_room_host=true
		picks[0]=chosen
		names[1]=net_id()
		avatars[1]=profile.avatar
	online_pick=false
	pick_locked=false
	publish_room()

# 组队房间：返回、每个席位下方的换位按钮、房主可切换的 AI 补位与开始按钮。
# 参考大厅卡片式布局，不显示房主 IP，也不做右侧好友邀请列表。
func lobby_buttons(startable):
	clear_panel()
	button("返回",102,64,94,44,BLUE,leave)
	var uid=multiplayer.get_unique_id()
	var seated=false
	for e in room:
		if int(e[4])==uid: seated=true
	for team in 2:
		var seats=[0,2,4] if team==0 else [1,3,5]
		for k in 3:
			var seat=seats[k]
			var e=_room_entry(seat)
			var mine=e!=null and int(e[4])==uid
			var rect=room_slot_button(team,k)
			if e==null:
				room_button("换位",rect,seated,sit_seat.bind(seat),false,seat)
			elif mine:
				room_button("当前",rect,false,func():pass,true,seat)
			else:
				room_button("已入座",rect,false,func():pass,false,seat)
	if startable:
		button("AI补位  " + ("开启" if fill_ai else "关闭"),126,562,206,46,MINT if fill_ai else Color("3b5580"),toggle_fill_ai)
		button("开始对战",940,558,208,54,GOLD,lobby_start)
		room_notice=Label.new()
		room_notice.position=Vector2(346,566)
		room_notice.size=Vector2(570,38)
		room_notice.add_theme_font_size_override("font_size",17)
		room_notice.add_theme_color_override("font_color",Color("a8c3ee"))
		room_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		room_notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		room_notice.text=room_hint()
		panel.add_child(room_notice)
	else:
		room_notice=Label.new()
		room_notice.position=Vector2(230,552)
		room_notice.size=Vector2(820,54)
		room_notice.add_theme_font_size_override("font_size",19)
		room_notice.add_theme_color_override("font_color",Color("a8c3ee"))
		room_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		room_notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		room_notice.text=room_hint()
		panel.add_child(room_notice)

func can_host_room():
	return is_room_host and mode in ["lobby","waiting"]

func room_player_count():
	if multiplayer.is_server(): return slots.size()
	return room.size()

func room_hint():
	if dedicated and not is_room_host: return "房间已开启 · 等待房主开始"
	if mode=="waiting" and room.is_empty(): return "正在连接房间…"
	if not is_room_host:
		if mode=="waiting": return "等待房主开始 · AI 补位" + ("开启" if fill_ai else "关闭")
		return "等待房主开始 · AI 补位" + ("开启" if fill_ai else "关闭")
	var n=room_player_count()
	if n>=6: return "已满员，可以开始对战"
	if fill_ai: return "空位将由 AI 补齐 · 可直接开始"
	return "AI 补位已关闭 · 还需 %d 名玩家"%(6-n)

# 房主决定是否让 AI 在开局时补齐空位；开关随房间名单同步给所有客户端。
func toggle_fill_ai():
	if not can_host_room(): return
	if multiplayer.is_server():
		if dedicated: return
		fill_ai=not fill_ai
		publish_room()
	elif multiplayer.has_multiplayer_peer():
		toggle_fill_ai_rpc.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func toggle_fill_ai_rpc():
	if not multiplayer.is_server() or not dedicated or mode!="lobby": return
	if multiplayer.get_remote_sender_id()!=host_peer_id: return
	fill_ai=not fill_ai
	publish_room()

# 房主点击「开始对战」：本地直连房主直接开打；线上房间通知独立服进入选角阶段。
func lobby_start():
	if not can_host_room(): return
	var n=room_player_count()
	if not fill_ai and n<6:
		if room_notice:
			room_notice.text="AI 补位已关闭：还需等待 %d 名玩家"%(6-n)
			room_notice.add_theme_color_override("font_color",Color("ffd76a"))
		return
	if multiplayer.is_server():
		if dedicated: return
		start()
	elif multiplayer.has_multiplayer_peer():
		if room_notice: room_notice.text="正在进入角色选择…"
		start_pick_rpc.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func start_pick_rpc():
	if not multiplayer.is_server() or not dedicated or mode!="lobby": return
	if multiplayer.get_remote_sender_id()!=host_peer_id: return
	if not fill_ai and slots.size()<6: return
	begin_online_pick()

# 独立服切到选角阶段：所有真人客户端同时进入选角，清空正式选择，等待每个人锁定。
func begin_online_pick():
	if mode!="lobby" or not dedicated: return
	mode="select"
	picks.clear()
	pick_ready={}
	for i in 6: pick_ready[i]=false
	for id in slots: pick_ready[int(slots[id])]=false
	pick_begin.rpc()
	broadcast_pick_state()
	print("dedicated pick phase ",room_code)

@rpc("authority","call_remote","reliable")
func pick_begin():
	if multiplayer.is_server(): return
	if mode in ["lobby","waiting","pick","end"]:
		open_online_pick()

func broadcast_pick_state():
	if not multiplayer.is_server(): return
	var heroes=[]
	var ready=[]
	for i in 6:
		heroes.append(int(picks.get(i,-1)))
		ready.append(bool(pick_ready.get(i,false)))
	pick_sync.rpc(heroes,ready)

@rpc("authority","call_remote","reliable")
func pick_sync(heroes:Array,ready:Array):
	online_picks=heroes
	online_locked=ready
	var seat=me
	var uid=multiplayer.get_unique_id()
	for e in room:
		if int(e[4])==uid: seat=int(e[0])
	if seat>=0 and seat<ready.size() and bool(ready[seat]):
		pick_locked=true
		if pick_confirm_btn and is_instance_valid(pick_confirm_btn):
			pick_confirm_btn.text="已锁定"
			pick_confirm_btn.disabled=true
	queue_redraw()

@rpc("any_peer","call_remote","reliable")
func pick_update_rpc(hero:int):
	if not multiplayer.is_server() or mode!="select": return
	var id=multiplayer.get_remote_sender_id()
	if not slots.has(id) or hero<0 or hero>=R.DATA.size(): return
	var seat=int(slots[id])
	if bool(pick_ready.get(seat,false)): return
	picks[seat]=hero
	broadcast_pick_state()

@rpc("any_peer","call_remote","reliable")
func pick_ready_rpc(hero:int):
	if not multiplayer.is_server() or mode!="select": return
	var id=multiplayer.get_remote_sender_id()
	if not slots.has(id) or hero<0 or hero>=R.DATA.size(): return
	var seat=int(slots[id])
	picks[seat]=hero
	pick_ready[seat]=true
	broadcast_pick_state()
	if all_humans_ready(): start_from_pick()

func all_humans_ready():
	if slots.is_empty(): return false
	for id in slots:
		if not bool(pick_ready.get(int(slots[id]),false)): return false
	return true

# 所有真人锁定后，独立服按选角结果补足 AI 并真正开局。
func start_from_pick():
	if not dedicated or mode!="select": return
	var used=[]
	for s in 6:
		if picks.has(s) and int(picks[s])>=0: used.append(int(picks[s]))
	var pool=range(R.DATA.size())
	for h in used: pool.erase(h)
	pool.shuffle()
	var ids=[]
	for i in 6:
		if picks.has(i) and int(picks[i])>=0: ids.append(int(picks[i]))
		else: ids.append(int(pool.pop_back()))
	game=Battle.new(ids)
	if "--smoke" in args: game.left=8
	round_id+=1
	for id in slots:
		game.players[int(slots[id])].bot=false
		if id!=1: begin.rpc_id(id,int(slots[id]),ids,true,round_id)
	print("dedicated match start ",room_code," ",ids)
	begin(0,ids,true,round_id)

func sit_seat(seat):
	if mode not in ["lobby","waiting"]: return
	if multiplayer.is_server(): move_peer_to(1,seat)
	elif multiplayer.has_multiplayer_peer(): sit_rpc.rpc_id(1,seat)

@rpc("any_peer","call_remote","reliable")
func sit_rpc(seat:int):
	if multiplayer.is_server(): move_peer_to(multiplayer.get_remote_sender_id(),seat)

# 指定席位的入座/换位：只能去空席位，原来已选的英雄跟随玩家一起迁移。
func move_peer_to(peer,seat:int):
	if not slots.has(peer): return
	if mode!="lobby": return
	if seat<0 or seat>=6: return
	if slots.values().has(seat): return
	var cur=int(slots[peer])
	if cur==seat: return
	slots[peer]=seat
	if picks.has(cur):
		picks[seat]=picks[cur]
		picks.erase(cur)
	if pick_ready.has(cur):
		pick_ready[seat]=pick_ready[cur]
		pick_ready.erase(cur)
	if peer==1: me=seat
	else: registered.rpc_id(peer,seat)
	publish_room()

# 兼容旧命令行/本地测试：仍支持 --join 直连指定 IP；正常联机界面不再暴露手动 IP。
func join_room(host="",port=0):
	var ip=host
	if "--join" in args:
		ip=args[args.find("--join")+1] if args.size()>args.find("--join")+1 else "127.0.0.1"
	if ip.is_empty():
		if notice: notice.text="缺少房间服务器地址"
		return
	room_code=""
	join_room_server(ip,port if port>0 else PORT)

func join_room_server(address,port):
	var host_ip=resolve_host(address)
	if host_ip.is_empty():
		leave("无法解析房间服务器地址")
		return
	var peer=ENetMultiplayerPeer.new()
	if peer.create_client(host_ip,port)!=OK:
		leave("无法创建连接")
		return
	multiplayer.multiplayer_peer=peer
	is_room_host=false
	clear_panel()
	mode="waiting"
	join_timeout=12
	room.clear()
	fill_ai=true
	lobby_buttons(false)
	if room_notice: room_notice.text="正在连接房间…"

func server_screen(next:Callable=Callable()):
	clear_panel()
	mode="server"
	button("返回",40,40,120,48,BLUE,menu)
	var field=LineEdit.new()
	field.position=Vector2(382,299)
	field.size=Vector2(516,62)
	field.placeholder_text="例如 example.com:8080"
	field.text=lobby_endpoint
	field.max_length=256
	field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_URL
	field.add_theme_font_size_override("font_size",24)
	panel.add_child(field)
	var hint=Label.new()
	hint.position=Vector2(382,381)
	hint.size=Vector2(516,42)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color",Color("ffd76a"))
	panel.add_child(hint)
	var save_address=func():
		var endpoint=field.text.strip_edges()
		if endpoint.is_empty() and next.is_valid():
			hint.text="请填写联机服务器地址"
			field.grab_focus()
			return
		if not endpoint.is_empty() and Net.address(endpoint).is_empty():
			hint.text="请输入主机地址或 主机:端口"
			field.grab_focus()
			return
		profile.lobby=endpoint
		profile.save()
		lobby_endpoint=endpoint
		error_text=""
		menu()
		if next.is_valid(): next.call()
	button("保存",382,436,516,58,GOLD,save_address)
	field.text_submitted.connect(func(_text): save_address.call())
	field.grab_focus()

# 已填写服务器地址后，加入房间只需输入 6 位房间码。
func join_code_screen():
	if Net.address(lobby_endpoint).is_empty():
		server_screen(join_code_screen)
		return
	clear_panel()
	mode="join_code"
	warm_e=-1
	board=false
	training=null
	sound.music("menu")
	button("返回",40,40,120,48,BLUE,menu)
	code_field=LineEdit.new()
	code_field.position=Vector2(382,330)
	code_field.size=Vector2(516,70)
	code_field.max_length=6
	code_field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	code_field.placeholder_text="例如 A1B2C3"
	code_field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_DEFAULT
	code_field.add_theme_font_size_override("font_size",36)
	code_field.add_theme_color_override("font_color",Color.WHITE)
	code_field.add_theme_color_override("font_placeholder_color",Color("5d7fae"))
	code_field.add_theme_color_override("caret_color",MINT)
	for state in ["normal","focus"]:
		var sb=StyleBoxFlat.new()
		sb.bg_color=Color("0f2b56")
		sb.set_corner_radius_all(16)
		sb.border_color=Color("3b75c4") if state=="normal" else MINT
		sb.set_border_width_all(2 if state=="normal" else 3)
		code_field.add_theme_stylebox_override(state,sb)
	code_field.text_changed.connect(func(t):
		var up=t.to_upper()
		var clean=""
		for k in up.length():
			var c=up.unicode_at(k)
			if (c>=48 and c<=57) or (c>=65 and c<=90): clean+=String.chr(c)
		if clean!=t:
			code_field.text=clean
			code_field.caret_column=clean.length()
		if join_notice: join_notice.text="")
	code_field.text_submitted.connect(func(_t): request_join_room(code_field.text))
	panel.add_child(code_field)
	join_notice=Label.new()
	join_notice.position=Vector2(350,516)
	join_notice.size=Vector2(580,28)
	join_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	join_notice.add_theme_font_size_override("font_size",17)
	join_notice.add_theme_color_override("font_color",Color("ffd76a"))
	join_notice.text=""
	panel.add_child(join_notice)
	button("加入房间",382,452,516,58,GOLD,func(): request_join_room(code_field.text))
	code_field.focus_entered.connect(func():
		if join_notice: join_notice.text="")
	code_field.grab_focus()

func valid_room_code(code):
	if code.length()!=6: return false
	for k in code.length():
		var c=code.unicode_at(k)
		if not ((c>=48 and c<=57) or (c>=65 and c<=70)): return false
	return true

func request_join_room(raw):
	var code=str(raw).strip_edges().to_upper()
	if not valid_room_code(code):
		join_notice.text="请输入 6 位房间码（0–9、A–F）"
		return
	online_room_request(Net.JOIN,code)

func create_room_online():
	if net_busy: return
	if not profile.has_id():
		setup(true)
		return
	if Net.address(lobby_endpoint).is_empty():
		server_screen(create_room_online)
		return
	online_room_request(Net.CREATE,"")

func online_room_request(operation,code):
	if net_busy: return
	var label=notice if operation==Net.CREATE else join_notice
	if not is_instance_valid(label): return
	net_busy=true
	lobby_request+=1
	var request_id=lobby_request
	var screen_mode=mode
	label.text="正在创建房间…" if operation==Net.CREATE else "正在查找房间 %s…"%code
	var reply=await Net.request(get_tree(),lobby_endpoint,operation,code)
	if request_id!=lobby_request: return
	net_busy=false
	if mode!=screen_mode or not is_instance_valid(label): return
	match reply.status:
		Net.OK_ROOM:
			room_code=reply.code
			join_room_server(reply.host,reply.port)
		Net.NOT_FOUND: label.text="房间码 %s 不存在或房间已过期"%code
		Net.BUSY: label.text="服务器暂时无法分配房间，请稍后再试"
		_: label.text="联机服务器连接失败，请检查网络或确认游戏与服务器版本一致"

# 允许填域名：先做一次 DNS 解析，再交给 ENet 直连。
func plausible_host(h):
	if h.is_valid_ip_address(): return true
	if h.is_empty() or h.contains(" ") or h.length()>60: return false
	return h.contains(".") or h=="localhost"

func resolve_host(host):
	if host.is_valid_ip_address(): return host
	var out=IP.resolve_hostname(host,IP.TYPE_ANY)
	for a in out:
		if str(a).is_valid_ip_address() and not str(a).contains(":"): return str(a)
	for a in out:
		if str(a).is_valid_ip_address(): return str(a)
	return ""

func connected(id):
	print("peer_connected ",id)
	if not multiplayer.is_server():
		if id==1: register.rpc_id(1,chosen,net_id(),profile.avatar)
		return

@rpc("any_peer","call_remote","reliable")
func register(hero:int,pid:String="",pavatar:int=0):
	var id=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or slots.has(id) or hero<0 or hero>=R.DATA.size(): return
	if not Profile.valid(pid): return
	for i in (range(0,6) if dedicated else range(1,6)):
		if i not in slots.values():
			slots[id]=i
			names[id]=Profile.clean(pid)
			avatars[id]=clampi(pavatar,0,R.DATA.size()-1)
			if dedicated:
				# 独立服：房主是第一个进房间的真人；进房阶段不提交英雄，等房主开始后再统一选角。
				if host_peer_id==0: host_peer_id=id
				if mode=="play": picks[i]=hero
				elif mode=="select": pick_ready[i]=false
			else:
				picks[i]=hero
			registered.rpc_id(id,i)
			if mode=="play":
				if not picks.has(i): picks[i]=hero
				var old=game.players[i]
				var fresh=game.dict_player(i,hero)
				for k in ["k","d","a","damage","p"]: fresh[k]=old[k]
				game.players[i]=fresh
				game.init_hero(fresh)
				game.objects=game.objects.filter(func(o):return o.id!=i)
				game.shots=game.shots.filter(func(s):return s[2]!=i)
				game.players[i].bot=false
				# 迟到玩家：房主还在开场则按剩余进度对齐倒计时；已开打则不重播开场，直接进入实战。
				begin.rpc_id(id,i,game.players.map(func(p):return p.hero),warming(),round_id)
			publish_room()
			if dedicated and mode=="select":
				pick_begin.rpc_id(id)
				broadcast_pick_state()
			return

@rpc("authority","call_remote","reliable")
func registered(seat:int):
	me=seat
	join_timeout=0
	if room_notice: room_notice.text=room_hint()

# 房间名单：席位 0/2/4 是红队，1/3/5 是蓝队；进房时尚未选角则英雄字段为 -1，显示「待选角色」。
func publish_room():
	if not multiplayer.is_server(): return
	var list=[]
	for id in slots:
		var seat=int(slots[id])
		list.append([seat,str(names.get(id,"")),int(avatars.get(id,0)),int(picks.get(seat,-1)),int(id)])
	list.sort_custom(func(a,b):return a[0]<b[0])
	room=list
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		room_sync.rpc(list,fill_ai,room_code,host_peer_id)
	room_sync(list,fill_ai,room_code,host_peer_id)

@rpc("authority","call_remote","reliable")
func room_sync(list:Array,fill_ai_state:bool,code:String="",host_peer:int=1):
	room=list
	fill_ai=fill_ai_state
	room_code=code
	host_peer_id=host_peer
	var uid=multiplayer.get_unique_id()
	for e in list:
		if int(e[4])==uid: me=int(e[0])
	is_room_host=(uid==host_peer_id)
	if mode=="lobby" or mode=="waiting":
		lobby_buttons(can_host_room())

# 保留原有「换队伍」接口：真正落座走统一的 move_peer_to。
func switch_team():
	if mode not in ["lobby","waiting"]: return
	if multiplayer.is_server(): move_peer(1)
	elif multiplayer.has_multiplayer_peer(): switch_team_rpc.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func switch_team_rpc():
	if multiplayer.is_server(): move_peer(multiplayer.get_remote_sender_id())

func move_peer(peer):
	if not slots.has(peer): return
	var cur=int(slots[peer])
	var want=1-cur%2
	var open=[]
	for s in ([0,2,4] if want==0 else [1,3,5]):
		if not slots.values().has(s): open.append(s)
	if open.is_empty(): return
	move_peer_to(peer,open[0])

func disconnected(id):
	print("peer_disconnected ",id)
	if slots.has(id):
		var i=int(slots[id])
		slots.erase(id)
		names.erase(id)
		avatars.erase(id)
		picks.erase(i)
		pick_ready.erase(i)
		if game.players.size()>i: game.players[i].bot=true
		inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]
		# 独立服房主离场时把房主权限顺延给仍在房间里的下一位玩家。
		if dedicated and id==host_peer_id:
			host_peer_id=0
			for p in slots:
				if int(p)>1:
					host_peer_id=int(p)
					break
		if dedicated and mode=="select":
			if slots.is_empty():
				mode="lobby"
				picks.clear()
				pick_ready.clear()
				online_pick=false
				publish_room()
				return
			publish_room()
			broadcast_pick_state()
			if all_humans_ready(): start_from_pick()
			return
		publish_room()

func start():
	# 房主关闭 AI 补位后，必须等六个席位都由真人坐满才允许开始。
	if mode=="lobby" and not dedicated and not fill_ai and slots.size()<6:
		if room_notice:
			room_notice.text="AI 补位已关闭：还需等待 %d 名玩家"%(6-slots.size())
			room_notice.add_theme_color_override("font_color",Color("ffd76a"))
		return
	var pool=range(R.DATA.size())
	for h in picks.values(): pool.erase(h)
	pool.erase(chosen)
	pool.shuffle()
	var ids=[]
	# 自己的席位必须是选中的角色；此前这里统一从随机池里取，导致快速试玩进场景变成随机角色。
	for i in 6:
		if picks.has(i): ids.append(int(picks[i]))
		elif i==0 or i==me: ids.append(chosen)
		else: ids.append(int(pool.pop_back()))
	if "--demo" in args: ids=[13,6,4,1,0,8]
	game=Battle.new(ids)
	if "--smoke" in args: game.left=8
	round_id+=1
	for id in slots:
		game.players[slots[id]].bot=false
		if id!=1: begin.rpc_id(id,slots[id],ids,true,round_id)
	begin(int(slots.get(1,0)),ids,true,round_id)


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
	if board or paused or mode not in ["play","training"]: return
	board=true
	stick=Vector2.ZERO
	pending=0
	mouse_attack=false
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
	mouse_attack=false
	joystick=-1
	fingers.clear()

func toggle_board():
	if board: close_board()
	else: open_board()

# ── Esc 暂停面板 ─────────────────────────────────────────
# 对局与训练场按 Esc 只弹面板，不再直接退回主界面；面板里能给声音、回主界面或退出程序。
var pause_nodes=[]

func toggle_pause():
	if paused: close_pause()
	else: open_pause()

func open_pause():
	if paused or mode not in ["play","training"]: return
	if board: close_board()
	paused=true
	stick=Vector2.ZERO
	pending=0
	mouse_attack=false
	joystick=-1
	fingers.clear()
	for c in panel.get_children():
		if c is BaseButton:
			c.set_meta("pause_hidden",c.visible)
			c.visible=false
			c.disabled=true
	pause_menu()
	sound.play(chosen,"ui")

func close_pause():
	if not paused: return
	paused=false
	for n in pause_nodes:
		if is_instance_valid(n):
			panel.remove_child(n)
			n.queue_free()
	pause_nodes.clear()
	for c in panel.get_children():
		if c.has_meta("pause_hidden"):
			c.visible=c.get_meta("pause_hidden")
			c.disabled=false
			c.remove_meta("pause_hidden")
	stick=Vector2.ZERO
	pending=0
	sound.play(chosen,"ui")

func pause_menu():
	var back=button("回 到 游 戏",470,228,340,58,GOLD,close_pause)
	pause_nodes.append(back)
	var muted=button("声音："+["开","仅音效","静音"][audio_state],470,298,340,50,MINT,func():pass)
	muted.pressed.connect(func():
		cycle_audio()
		muted.text="声音："+["开","仅音效","静音"][audio_state])
	pause_nodes.append(muted)
	var music=HSlider.new()
	music.position=Vector2(472,392)
	music.size=Vector2(336,26)
	music.min_value=0.0
	music.max_value=1.0
	music.step=0.05
	music.value=profile.music_vol
	music.value_changed.connect(func(v):
		profile.music_vol=v
		sync_audio()
		profile.save())
	panel.add_child(music)
	pause_nodes.append(music)
	var sfx=HSlider.new()
	sfx.position=Vector2(472,452)
	sfx.size=Vector2(336,26)
	sfx.min_value=0.0
	sfx.max_value=1.0
	sfx.step=0.05
	sfx.value=profile.sfx_vol
	sfx.value_changed.connect(func(v):
		profile.sfx_vol=v
		sync_audio()
		profile.save())
	panel.add_child(sfx)
	pause_nodes.append(sfx)
	var quit_match=button("退出对局（回主界面）",470,490,340,50,BLUE,func():
		close_pause()
		leave())
	pause_nodes.append(quit_match)
	var quit_game=button("退出游戏",470,548,340,50,INK,func(): shutdown())
	pause_nodes.append(quit_game)

func warm_tick(dt):
	var was=warm_e
	# 房主按自己的时钟推进开场；客户端 3/2/1 按本地时钟播放，但停在开战线前等房主的可靠开战信号 go()。
	if multiplayer.is_server() or warm_e<WARM_FIGHT-0.12 or warm_e>=WARM_FIGHT:
		warm_e+=dt
	if was<WARM_FIGHT and warm_e>=WARM_FIGHT and multiplayer.is_server():
		go.rpc(round_id)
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
			stage.rpc(roundi(warm_e*100),round_id)
	if warm_e>=WARM_TOTAL: warm_e=-1.0

# 房主下发开场阶段，客户端据此对齐同一个倒计时进度（不越过开战线）。
@rpc("authority","call_remote","unreliable_ordered")
func stage(centi:int,match_id:int):
	if mode!="play" or match_id!=round_id or warm_e<0 or warm_e>=WARM_FIGHT: return
	warm_e=maxf(warm_e,minf(centi*0.01,WARM_FIGHT-0.12))

# 房主真正解除开场（可以出招）那一刻下发的可靠开战信号，客户端据此对齐到同一开战时刻。
@rpc("authority","call_remote","reliable")
func go(match_id:int):
	if mode!="play" or match_id!=round_id or warm_e<0 or warm_e>=WARM_FIGHT: return
	warm_e=WARM_FIGHT

@rpc("authority","call_remote","reliable")
func begin(i:int,ids:Array,warm:bool,match_id:int):
	round_id=match_id
	last_frame=-1
	# 独立服房主也可能坐在 0 号位：客户端无论席位都必须用开局名单重建 Battle。
	if not multiplayer.is_server(): game=Battle.new(ids)
	sound.music("play")
	sound.play(ids[i],"spawn")
	heard=[]
	previous_kills=0
	previous_energy=0
	for seat in 6: heard.append([0,0,0])
	seen_hp=[]
	for seat in 6: seen_hp.append([0,0])
	seen_cues.clear()
	streak=0
	visual.clear()
	join_timeout=0
	me=i
	# 客户端的 Battle 新建后默认全是机器人；按房间名单把真人席位恢复为可操控状态。
	# 服务端房主/独立服已按真实席位设置过 bot，不能再按本机 begin 的 0 号参数覆盖。
	if not multiplayer.is_server():
		for e in room:
			var seat=int(e[0])
			if seat>=0 and seat<game.players.size(): game.players[seat].bot=false
		if i>=0 and i<game.players.size(): game.players[i].bot=false
	clear_panel()
	mode="play"
	frame=0
	won_time=0
	# 开场阶段：暗场淡入 + 暮潮港 + 3/2/1，零秒才开打；已开局后才加入的玩家 (warm=false) 直接进入实战，不重播开场。
	warm_e=0.0 if warm else -1.0
	warm_beat=-1
	warm_send=0.0
	board=false
	reset_round_inputs()
	exit_button=button("退出",1154,22,102,48,INK,leave)

@rpc("any_peer","call_remote","unreliable_ordered")
func submit(move:Vector2,aim:Vector2,mask:int,match_id:int):
	var id=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not slots.has(id) or mode!="play" or match_id!=round_id: return
	# 开场阶段房主不接受任何操作，提前按下的键不会在开战时结算。
	if warming(): return
	if not move.is_finite() or not aim.is_finite() or move.length()>1.01 or aim.length()>1.01: return
	var i=slots[id]
	inputs[i]=[move,aim,(mask&7)|inputs[i][2]]
	stale[i]=0.0

@rpc("authority","call_remote","unreliable_ordered")
func receive(n:int,packet:PackedByteArray,match_id:int):
	if n<=last_frame or mode!="play" or match_id!=round_id: return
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
func result(n:int,data:PackedByteArray,match_id:int):
	receive(n,data,match_id)

func finish():
	close_board()
	mode="end"
	warm_e=-1
	reset_round_inputs()
	sound.music("end")
	sound.play(mvp().hero,"win")
	clear_panel()
	var in_room=multiplayer.multiplayer_peer is ENetMultiplayerPeer
	if in_room and multiplayer.is_server():
		multiplayer.multiplayer_peer.refuse_new_connections=true
	if not dedicated:
		button("返回房间" if in_room else "返回主界面",818,584,300,65,GOLD,return_after_match)
	if "--smoke" in args:
		print("SCORES ",game.score(0)," ",game.score(1))
		print("RESULT ",game.ranking().map(func(a):return [a.id,a.k,a.d,a.damage]))
		if not dedicated: get_tree().create_timer(1).timeout.connect(shutdown)
	if dedicated: return_after_match()

func reset_round_inputs():
	clear_combat_input()
	for i in inputs.size():
		inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]
		stale[i]=0.0

func return_after_match():
	if mode!="end": return
	if not (multiplayer.multiplayer_peer is ENetMultiplayerPeer):
		leave()
		return
	if multiplayer.multiplayer_peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		leave("房间连接已断开")
		return
	mode="lobby" if multiplayer.is_server() else "waiting"
	online_pick=false
	pick_locked=false
	online_picks.clear()
	online_locked.clear()
	pick_confirm_btn=null
	pick_ready.clear()
	clear_panel()
	sound.music("menu")
	if multiplayer.is_server():
		multiplayer.multiplayer_peer.refuse_new_connections=false
		if dedicated: picks.clear()
		publish_room()
	else:
		lobby_buttons(can_host_room())

func _input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
		mouse_attack=false
	# PC：按住 Tab 才显示记分板，松开就关；长按重复事件忽略。
	if e is InputEventKey and e.physical_keycode==KEY_TAB and not e.echo:
		if e.pressed: open_board()
		elif board: close_board()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("back") and mode!="menu":
		if board: close_board()
		elif mode in ["play","training"]: toggle_pause()
		elif mode=="end": return_after_match()
		else: leave()
		return
	if paused: return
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
	if not touch and e.is_action_pressed("attack") and not over_button():
		mouse_attack=true
		pending|=1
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
	venue_cues()
	var a=game.players[me]
	var victims=[]
	var me_died=false
	var self_loss=0
	for b in game.players:
		var prev=heard[b.id]
		var last=seen_hp[b.id]
		# 视野外的敌人只发公开字段、没有生命值：本次跳过比对，等它重新出现时只校准不补算伤害。
		if not b.has("hp") or not b.has("shield"):
			last[0]=-1
			last[1]=0
			continue
		if last[0]<0:
			last[0]=b.hp
			last[1]=b.shield
			continue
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
				# 重击补一层极短的整屏闪白，和震屏同拍，但不糊住画面。
				if loss>=140: flash=maxf(flash,.22)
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

# 场地事件播报：拾取血包/护甲、踩跳板、落地、陷入泥沼，每种都有独立短音。
# 服务端给每条事件一个递增序号，这里按序号去重，保证一次事件只响一次。
func venue_cues():
	var a=game.players[me]
	for f in game.effects:
		if f.size()<7 or not (f[5] is String): continue
		var kind=f[5]
		if not kind in ["heal","armor","pad","land","mud"]: continue
		var serial=int(f[6])
		if seen_cues.has(serial): continue
		seen_cues[serial]=true
		if seen_cues.size()>128: seen_cues.clear()
		var pos=f[0]
		if pos.distance_to(a.p)>900.0: continue
		var pan=clampf((pos.x-a.p.x)/590.0,-1.0,1.0)
		match kind:
			"heal","armor":
				sound.play(0,"item",pan)
				if int(f[3])==me and mode!="training" and float(f[7])>0.0:
					add_float(pos,float(f[7]),true)
			"pad":
				sound.play(0,"pad",pan)
			"land":
				sound.play(0,"pad",pan)
				if pos.distance_to(a.p)<260.0: shake=maxf(shake,4.0)
			"mud":
				sound.play(0,"mud",pan)

func _physics_process(dt):
	if dedicated:
		empty_time=empty_time+dt if slots.is_empty() else 0.
		if empty_time>=idle_limit:
			get_tree().quit()
			return
	if paused: return
	if join_timeout>0:
		join_timeout-=dt
		if join_timeout<=0: leave("连接超时，请检查网络后重试")
	if mode=="lobby":
		count=slots.size()
		if not dedicated and "--smoke" in args and count==6: start()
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
			if mouse_attack and Input.is_action_pressed("attack") and not over_button(): pending|=1
		if 0 in fingers.values(): pending|=1
		if "--smoke" in args:
			move=game.players[me].p.direction_to(Battle.SIZE/2)
			aim=move
			pending=7
	if not multiplayer.is_server():
		if pending&6:
			ability.rpc_id(1,move.limit_length(),aim,pending,round_id)
		else:
			submit.rpc_id(1,move.limit_length(),aim,pending,round_id)
		pending=0
		return
	step_match_inputs(dt,[move.limit_length(),aim,pending])
	pending=0
	play_events()
	if frame%2==0 or game.left<=0:
		for id in slots:
			if id==1: continue
			var i=slots[id]
			if "--smoke" in args and frame%60==0: print("sync ",frame," ",i," ",game.players[i].p," ",game.players[i].cd)
			if game.left<=0: result.rpc_id(id,frame,packet_for(i),round_id)
			else: receive.rpc_id(id,frame,packet_for(i),round_id)
	if game.left<=0: finish()

func step_match_inputs(dt,local_input):
	var local_seat=int(slots.get(1,-1))
	if local_seat>=0: inputs[local_seat]=local_input
	for i in inputs.size():
		if i==local_seat: continue
		stale[i]+=dt
		if stale[i]>0.25: inputs[i]=[Vector2.ZERO,Vector2.ZERO,0]
	game.tick(dt,inputs)
	for command in inputs: command[2]=0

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
			if mouse_attack and Input.is_action_pressed("attack") and not over_button(): pending|=1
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
func ability(move:Vector2,aim:Vector2,mask:int,match_id:int):
	submit(move,aim,mask,match_id)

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
