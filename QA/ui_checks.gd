extends SceneTree
# 界面相关的回归用例：快速试玩沿用所选角色、首启只要求 ID+头像、自定义头像圆形化、Esc 暂停面板。
const Profile=preload("res://profile.gd")
const Battle=preload("res://battle.gd")
var scene
var fails=0
func check(ok,label):
	if not ok:
		fails+=1
		print("FAIL ",label)
	else:
		print("ok   ",label)
func wait(t): await create_timer(t).timeout

func _initialize(): run.call_deferred()

func make_image(path,fill):
	var img=Image.create(300,180,false,Image.FORMAT_RGBA8)
	img.fill(fill)
	return img.save_png(path)==OK

func run():
	# ── 头像处理：任意图片裁方 + 圆形遮罩，存成 256×256 ──
	var src=ProjectSettings.globalize_path("user://avatar_test_src.png")
	check(make_image(src,Color(0.9,0.4,0.2)),"生成测试图片")
	var pf=Profile.new()
	check(pf.set_avatar_from(src),"自定义头像写入成功")
	var made=Image.new()
	check(made.load(Profile.AVATAR_PATH)==OK,"自定义头像文件可读")
	check(made.get_width()==256 and made.get_height()==256,"自定义头像缩放到 256×256")
	check(made.get_pixel(2,2).a<0.2,"四角透明（圆形遮罩生效）")
	check(made.get_pixel(128,128).a>0.9,"中心不透明")
	check(pf.has_custom(),"档案标记为自定义头像")

	# ── 界面主体 ──
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await wait(0.25)
	# 绘制层要能直接读到这张自定义头像
	scene.profile.custom=true
	scene.forget_custom()
	check(scene.custom_texture()!=null,"徽章能读到自定义头像纹理")
	check(scene.custom_texture().get_width()==256,"徽章纹理宽度 256")
	scene.profile.custom=false
	scene.forget_custom()

	# 档案界面：只有 ID 与头像，不再出现联机服务器/房主 IP 输入框
	scene.setup(true)
	await wait(0.1)
	check(scene.get("server_field")==null,"首启档案不出现联机服务器输入框")
	check(scene.setup_first,"首启标记传给绘制层")
	scene.setup(false)
	await wait(0.1)
	check(scene.get("server_field")==null,"再次打开档案也没有联机服务器输入框")
	check(Profile.new().lobby.is_empty() and scene.lobby_endpoint==scene.profile.lobby,"公开客户端默认没有服务器地址")
	var previous_lobby=scene.profile.lobby
	scene.lobby_endpoint=""
	var net=load("res://net.gd")
	check(net.address("").is_empty(),"空服务器地址不会发起连接")
	check(net.address("127.0.0.1:8090")==["127.0.0.1",8090],"命令行可以覆盖 TAL 大厅端口")
	check(net.address("http://127.0.0.1:8080").is_empty(),"大厅地址拒绝 HTTP URL")

	# 主菜单：删掉在线房间、房主 IP 输入框和旧加入按钮，换成房间码加入
	scene.menu()
	await wait(0.1)
	var menu_texts=[]
	for c in scene.panel.get_children():
		if c is Button: menu_texts.append(str(c.text))
	check(menu_texts.has("创建房间") and menu_texts.has("加入房间"),"主菜单有创建房间与加入房间")
	check(menu_texts.has("联机服务器"),"主菜单可修改联机服务器地址")
	check(not menu_texts.has("在线房间") and not menu_texts.has("加入"),"主菜单已移除在线房间和旧加入按钮")
	check(scene.get("address")==null,"主菜单不再有房主 IP 输入框")
	scene.join_code_screen()
	check(scene.mode=="server","未配置地址时，加入房间先打开服务器设置")
	var endpoint_field=scene.panel.get_children().filter(func(c):return c is LineEdit)[0]
	endpoint_field.text="http://example.com"
	endpoint_field.text_submitted.emit(endpoint_field.text)
	check(scene.mode=="server" and scene.lobby_endpoint.is_empty(),"无效的服务器地址不能保存或连接")
	endpoint_field.text="  localhost:8090  "
	endpoint_field.text_submitted.emit(endpoint_field.text)
	var saved_profile=Profile.new()
	saved_profile.load_all()
	check(scene.lobby_endpoint=="localhost:8090" and saved_profile.lobby==scene.lobby_endpoint,"服务器地址保存到本机并可重新读取")
	await wait(0.08)
	check(scene.mode=="join_code" and scene.code_field!=null,"加入房间进入 6 位房间码输入界面")
	check(scene.code_field.max_length==6 and not scene.code_field.placeholder_text.contains("IP"),"加入界面只要求房间码")
	var join_texts=[]
	for c in scene.panel.get_children():
		if c is Button: join_texts.append(str(c.text))
	check(join_texts.has("加入房间") and join_texts.has("返回"),"房间码界面有加入房间和返回")
	scene.profile.lobby=previous_lobby
	scene.profile.save()
	scene.lobby_endpoint=previous_lobby
	scene.menu()
	await wait(0.08)

	# 原生文件对话框的回调路径：Windows 给的是反斜杠路径，喂进来也要能裁剪成头像
	check(make_image(src,Color(0.2,0.6,0.9)),"重新生成测试图片")
	var win_path=src.replace("/","\\")
	check(win_path.contains("\\"),"测试用反斜杠路径")
	scene.avatar_picked(true,PackedStringArray([win_path]))
	scene.forget_custom()
	await wait(0.05)
	check(scene.profile.has_custom(),"对话框回调写入自定义头像")
	check(scene.custom_texture()!=null,"回调后徽章读到头像纹理")
	scene.profile.custom=false
	scene.forget_custom()

	# 快速试玩：进入场景的角色必须是玩家选的那个
	scene.chosen=7
	scene.picks.clear()
	scene.menu()
	await wait(0.05)
	scene.start()
	await wait(0.2)
	check(scene.mode=="play","快速试玩进入对局")
	check(scene.game.players[0].hero==7,"我控制的角色等于选中角色（%d）"%scene.game.players[0].hero)
	var others=[]
	for i in range(1,6): others.append(scene.game.players[i].hero)
	check(not others.has(7),"其他席位不会重复同一个角色")

	# 另一名角色再验证一次，防止只是恰好抽中
	scene.leave()
	await wait(0.05)
	scene.chosen=13
	scene.start()
	await wait(0.2)
	check(scene.game.players[0].hero==13,"换角色后仍然是我选的角色（%d）"%scene.game.players[0].hero)

	# Esc：弹出暂停面板而不是退回主界面
	var ev=InputEventKey.new()
	ev.physical_keycode=KEY_ESCAPE
	ev.pressed=true
	scene._input(ev)
	await wait(0.1)
	check(scene.mode=="play","Esc 不再直接退回主界面")
	check(scene.paused,"Esc 打开暂停面板")
	check(scene.pause_nodes.size()>=6,"暂停面板含回到游戏/声音/两条音量/退出对局/退出游戏")
	var left_before=scene.game.left
	await wait(0.35)
	check(absf(scene.game.left-left_before)<0.001,"暂停期间对局时钟冻结")
	scene._input(ev)
	await wait(0.1)
	check(not scene.paused,"再按 Esc 继续对局")
	# 开场阶段对局时钟还没开始走，用开场倒计时判断是否恢复推进。
	var warm_now=scene.warm_e
	await wait(0.3)
	check(scene.warm_e>warm_now,"继续后开场倒计时恢复推进")
	var guard=0
	while not scene.live() and guard<200:
		await wait(0.05); guard+=1
	var left_now=scene.game.left
	await wait(0.4)
	check(scene.game.left<left_now,"开战后对局时钟正常倒计时")
	check(scene.pause_nodes.is_empty(),"暂停面板节点已清理")

	# 暂停面板的退出对局：回到主菜单且不再处于暂停
	scene.toggle_pause()
	await wait(0.1)
	scene.close_pause()
	scene.leave()
	await wait(0.1)
	check(scene.mode=="menu" and not scene.paused,"退出对局回到主界面")

	# 组队房间：去掉房主 IP / 好友侧栏，空位下方是换位按钮；房主可切换 AI 补位。
	scene.chosen=3
	scene.profile.id="测试房主"
	scene.profile.avatar=3
	scene.picks.clear()
	scene.host(27973)
	await wait(0.15)
	check(scene.mode=="lobby","房主进入组队房间")
	check(scene.get("local_ip")==null,"房间绘制不再保存/显示房主 IP")
	var room_buttons=[]
	var texts=[]
	for c in scene.panel.get_children():
		if c is Button:
			texts.append(c.text)
			if c.has_meta("room_seat"): room_buttons.append(c)
	check("换队伍" not in texts,"底部不再有独立「换队伍」按钮")
	check(not texts.any(func(t):return str(t).contains("邀请")),"没有右侧好友邀请控件")
	check(room_buttons.size()==6,"六个席位下方都有对应按钮")
	var slot_text={}
	for b in room_buttons: slot_text[int(b.get_meta("room_seat"))]=b.text
	check(slot_text.get(0)=="当前","自己的席位显示当前")
	check(slot_text.get(1)=="换位" and slot_text.get(2)=="换位" and slot_text.get(5)=="换位","空席位是「换位」按钮")
	check(texts.has("AI补位  开启"),"房主底栏有 AI 补位开关（默认开启）")
	check(texts.has("开始对战"),"房主底栏有开始对战按钮")
	# 关闭 AI 补位后，人数不足时不能开局，并给出明确提示
	var toggle_btn=null
	for c in scene.panel.get_children():
		if c is Button and str(c.text).begins_with("AI补位"): toggle_btn=c
	toggle_btn.emit_signal("pressed")
	await wait(0.1)
	check(not scene.fill_ai,"点击开关后 AI 补位关闭")
	check(scene.room_notice.text.contains("关闭") and scene.room_notice.text.contains("5"),"关闭后提示还需等待 5 名玩家")
	var start_btn=null
	var slot1_btn=null
	for c in scene.panel.get_children():
		if c is Button and c.text=="开始对战": start_btn=c
		if c is Button and c.has_meta("room_seat") and int(c.get_meta("room_seat"))==1: slot1_btn=c
	start_btn.emit_signal("pressed")
	await wait(0.1)
	check(scene.mode=="lobby","关闭 AI 补位且未满员时拒绝开始")
	check(scene.room_notice.text.contains("还需等待 5"),"拒绝开始时显示缺员提示")
	# 点击蓝队空位下方按钮，房主换到 1 号位，英雄选择保持不变
	slot1_btn.emit_signal("pressed")
	await wait(0.1)
	check(scene.slots.get(1)==1 and scene.me==1,"点击空位按钮后换到蓝队 1 号位")
	check(scene.picks.get(1)==3,"换位后保留原本选择的英雄")
	check(scene._room_entry(1)!=null and scene._room_entry(0)==null,"房间名单同步到新席位")
	var after_text={}
	for c in scene.panel.get_children():
		if c is Button and c.has_meta("room_seat"): after_text[int(c.get_meta("room_seat"))]=c.text
	check(after_text.get(1)=="当前" and after_text.get(0)=="换位","换位后按钮状态刷新")
	# 重新打开 AI 补位即可按原流程补齐机器人开局
	for c in scene.panel.get_children():
		if c is Button and str(c.text).begins_with("AI补位"): toggle_btn=c
	toggle_btn.emit_signal("pressed")
	await wait(0.1)
	check(scene.fill_ai and scene.room_notice.text.contains("可直接开始"),"重新开启后可直接开始")
	for c in scene.panel.get_children():
		if c is Button and c.text=="开始对战": start_btn=c
	start_btn.emit_signal("pressed")
	await wait(0.2)
	check(scene.mode=="play" and scene.game.players.size()==6,"AI 补位开启后正常开局补满六席")
	check(not scene.game.players[1].bot and scene.game.players[1].hero==3,"房主仍坐 1 号位并使用所选英雄")
	check(scene.game.players[0].bot and scene.game.players[2].bot,"其余空位由机器人补齐")
	scene.finish()
	check(scene.panel.get_children().any(func(c):return c is Button and c.text=="返回房间"),"联机结算提供返回房间按钮")
	scene.return_after_match()
	check(scene.mode=="lobby" and scene.slots.get(1)==1 and scene.fill_ai,"结算后保留同一房间、席位和 AI 设置")
	scene.leave()
	await wait(0.1)

	# 独立服没有本机席位，0 号位的真人输入仍应在当帧消费，不能在冷却结束后重放。
	scene.slots={2:0}
	scene.game=Battle.new([9,9,9,9,9,9])
	var player=scene.game.players[0]
	player.bot=false
	var idle=[Vector2.ZERO,Vector2.ZERO,0]
	for skill in [0,1,2]:
		scene.inputs[0]=[Vector2.ZERO,Vector2.RIGHT,1<<skill]
		scene.stale[0]=0.0
		scene.step_match_inputs(1.0/60.0,idle)
		check(scene.inputs[0][2]==0,"0 号位的 %d 号攻击输入当帧消费"%skill)
		player.windup=0.0
		player.cd[skill]=0.01
		scene.step_match_inputs(1.0/60.0,idle)
		check(player.cd[skill]==0.0 and player.windup<=0.0,"0 号位的 %d 号攻击冷却后保持就绪"%skill)
	scene.inputs[0]=[Vector2.RIGHT,Vector2.RIGHT,0]
	scene.stale[0]=0.0
	scene.step_match_inputs(0.3,idle)
	check(scene.inputs[0]==idle,"断开输入后 0 号位停止移动")

	DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.AVATAR_PATH))
	print("UI CHECKS FAILS ",fails)
	await wait(0.1)
	quit(1 if fails else 0)
