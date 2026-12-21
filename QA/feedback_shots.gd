extends SceneTree
# v0.1.16 战斗反馈截图：技能命中打击特效 / 击败横幅 / 阵亡表现。
const OUT="res://../Build/feedback_shots/"
const R=preload("res://roster.gd")
var scene
func _initialize(): run.call_deferred()
func wait(t): await create_timer(t).timeout
func snap(name):
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT+name+".png"))
	print("SHOT ",name," ",img.get_size())
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await wait(0.35)
	scene.chosen=14
	scene.start()
	var guard=0
	while scene.mode!="play" and guard<240:
		await wait(0.05); guard+=1
	while not scene.live() and guard<620:
		await wait(0.05); guard+=1
	while scene.warm_e>=0 and guard<900:
		await wait(0.05); guard+=1
	var g=scene.game
	var offs=[Vector2(-70,-10),Vector2(80,-6),Vector2(-150,110),Vector2(10,112),Vector2(160,112),Vector2(300,205)]
	for i in 6:
		var b=g.players[i]
		b.dead=0.0; b.safe=0.0; b.bot=false
		b.shield=0.0; b.action=0; b.time=0.0; b.moving=0.0; b.hit=0.0; b.stun=0.0; b.ult=0.0
		b.p=Vector2(800,700)+offs[i]; b.aim=Vector2(0,-0.9).normalized()
	var a=g.players[0]
	g.shots=[]; g.effects=[]; g.objects=[]
	await wait(0.2)
	# 1) 技能命中：260 点重击，看打击特效 + 伤害数字 + 震屏。
	var b=g.players[1]
	b.maxhp=4000
	b.hp=4000
	# 让 seen_hp 先把基线更新到 4000，再真正掉血，否则第一帧 loss 为负、数字不出现。
	await wait(0.12)
	scene.floats.clear()
	g.damage(a,b,260.0,"hit")
	await wait(0.06)
	await snap("feedback_hit_impact")
	await wait(0.16)
	await snap("feedback_hit_number")
	# 2) 击败：低血量补刀，看击杀横幅 + 光柱爆发。
	b.hp=10
	g.damage(a,b,300.0,"hit")
	await wait(0.12)
	await snap("feedback_kill_burst")
	await wait(0.3)
	await snap("feedback_kill_banner")
	# 3) 阵亡：让 17 号把主角打死，看阵亡横幅 + 红色暗角 + 镜头拉远。
	await wait(1.4)
	a.hp=120
	g.damage(g.players[3],a,900.0,"hit")
	await wait(0.14)
	await snap("feedback_death")
	await wait(0.6)
	await snap("feedback_death_late")
	print("DONE dead=",a.dead," kills=",a.k," deaths=",a.d)
	quit()
