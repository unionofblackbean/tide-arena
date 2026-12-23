extends SceneTree
# 界面相关的回归用例：快速试玩沿用所选角色、首启只要求 ID+头像、自定义头像圆形化、Esc 暂停面板。
const Profile=preload("res://profile.gd")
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

	# 首启档案：只有 ID 与头像，没有联机服务器输入框
	scene.setup(true)
	await wait(0.1)
	check(scene.server_field==null,"首启档案不出现联机服务器输入框")
	check(scene.setup_first,"首启标记传给绘制层")
	scene.setup(false)
	await wait(0.1)
	check(scene.server_field!=null,"再次打开档案时才出现联机服务器")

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

	DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.AVATAR_PATH))
	print("UI CHECKS FAILS ",fails)
	await wait(0.1)
	quit()
