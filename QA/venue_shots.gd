extends SceneTree
# 场地机关与技能特效截图：泥沼/跳板/血包/护甲/起手光柱/重击。
const OUT="res://../Build/venue_shots/"
const B=preload("res://battle.gd")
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
func settle(g,at=Vector2(800,800)):
	var offs=[Vector2(-70,60),Vector2(80,76),Vector2(-150,180),Vector2(10,182),Vector2(160,182),Vector2(300,255)]
	for i in 6:
		var b=g.players[i]
		b.dead=0.0; b.safe=0.0; b.bot=false
		b.shield=0.0; b.action=0; b.time=0.0; b.moving=false; b.hit=0.0; b.stun=0.0; b.ult=0.0
		b.p=at+offs[i]; b.aim=Vector2(0,-0.9).normalized()
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await wait(0.35)
	scene.chosen=3
	scene.start()
	var guard=0
	while scene.mode!="play" and guard<240:
		await wait(0.05); guard+=1
	while not scene.live() and guard<620:
		await wait(0.05); guard+=1
	while scene.warm_e>=0 and guard<900:
		await wait(0.05); guard+=1
	var g=scene.game
	# 1) 场地全貌：中路泥沼 + 四个跳板 + 一对刷新的道具。
	g.shots=[]; g.effects=[]; g.objects=[]; g.items=[]
	settle(g)
	g.players[0].p=Vector2(800,860)
	g.items.append({"kind":"hp","p":Vector2(700,760),"ttl":18.0,"age":2.0})
	g.items.append({"kind":"armor","p":Vector2(900,760),"ttl":18.0,"age":2.0})
	scene.zoom=1.0
	await wait(0.35)
	await snap("venue_field")
	# 2) 血包拾取：脚下放血包，看治疗绽放。
	g.items.clear()
	g.items.append({"kind":"hp","p":g.players[0].p,"ttl":18.0,"age":1.0})
	g.players[0].hp=g.players[0].maxhp-500
	await wait(0.06)
	await snap("venue_pickup_heal")
	await wait(0.10)
	await snap("venue_pickup_heal_late")
	# 3) 护甲拾取：蓝色盾牌合拢。
	g.items.clear()
	g.items.append({"kind":"armor","p":g.players[1].p,"ttl":18.0,"age":1.0})
	await wait(0.08)
	await snap("venue_pickup_armor")
	# 4) 跳板：站上去，抓飞行中的一帧。
	g.items.clear()
	g.effects=[]; g.objects=[]
	g.players[0].p=B.JUMPS[2].p
	await wait(0.28)
	await snap("venue_jump_air")
	await wait(0.9)
	await snap("venue_jump_land")
	# 5) 技能起手光柱：3 号小火芯放 E。
	settle(g)
	g.effects=[]; g.items.clear()
	g.players[0].cd=[0,0,0]
	g.cast(g.players[0],1)
	await wait(0.10)
	await snap("venue_cast_flare")
	await wait(0.14)
	await snap("venue_cast_flare_late")
	# 6) 重击命中：满屏冲击环 + 速度线。
	g.effects=[]
	var b=g.players[1]
	b.maxhp=4000; b.hp=4000; b.shield=0
	await wait(0.12)
	scene.floats.clear()
	g.damage(g.players[0],b,240.0,"hit")
	await wait(0.07)
	await snap("venue_impact")
	print("DONE items=",g.items.size()," mud=",g.players[0].mud)
	quit()
