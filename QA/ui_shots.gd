extends SceneTree
# 界面截图：主菜单（无横条/标题不被遮挡）、首启档案、完整档案、暂停面板、自定义头像徽章。
const OUT="res://../Build/ui_shots/"
const Profile=preload("res://profile.gd")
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

func make_fake_avatar():
	var img=Image.create(320,240,false,Image.FORMAT_RGBA8)
	img.fill(Color("2b4f8f"))
	for y in 240:
		for x in 320:
			var d=Vector2(x-160,y-130).length()
			if d<86: img.set_pixel(x,y,Color("ffcf45"))
			elif d<104: img.set_pixel(x,y,Color("102143"))
			elif absf(y-70)<26 and absf(x-160)<78: img.set_pixel(x,y,Color("52edcd"))
	var path=ProjectSettings.globalize_path("user://avatar_shot_src.png")
	img.save_png(path)
	return path

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await wait(0.4)
	scene.profile.id="A tang awa"
	scene.profile.avatar=3
	scene.chosen=3
	scene.menu()
	await wait(0.7)
	await snap("menu")
	scene.setup(true)
	await wait(0.5)
	await snap("setup_first")
	scene.setup(false)
	await wait(0.4)
	await snap("setup_full")
	# 自定义头像：写一张测试图，先在档案界面看 58px 预览，再切到菜单看徽章
	var src=make_fake_avatar()
	scene.profile.set_avatar_from(src)
	scene.forget_custom()
	scene.setup(false)
	await wait(0.5)
	await snap("setup_custom")
	scene.menu()
	await wait(0.7)
	await snap("menu_custom_avatar")
	# 暂停面板：直接开局再按 Esc
	scene.chosen=3
	scene.start()
	var guard=0
	while scene.mode!="play" and guard<200:
		await wait(0.05); guard+=1
	await wait(0.6)
	scene.toggle_pause()
	await wait(0.5)
	await snap("pause")
	scene.close_pause()
	await wait(0.3)
	await snap("pause_closed")
	# 清理测试头像
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.AVATAR_PATH))
	DirAccess.remove_absolute(src)
	scene.profile.custom=false
	print("DONE")
	quit()
