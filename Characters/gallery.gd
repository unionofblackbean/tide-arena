extends SceneTree
func _initialize(): check.call_deferred()
func check():
	var room=SubViewport.new()
	room.own_world_3d=true
	room.transparent_bg=true
	room.msaa_3d=Viewport.MSAA_4X
	room.size=Vector2i(480,330)
	room.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(room)
	var world=load("res://field.gd").new()
	world.preview_only=true
	room.add_child(world)
	var output=ProjectSettings.globalize_path("res://../Characters/review/")
	var roster=Image.create(6*220,3*196,false,Image.FORMAT_RGBA8)
	roster.fill(Color("32496d"))
	for i in range(17):
		var sheet=Image.create(6*400,330,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("354e73"))
		var ref=Image.load_from_file(ProjectSettings.globalize_path("res://../Characters/ref/%02d.png"%i))
		sheet.blend_rect(ref,Rect2i(40,0,400,330),Vector2i.ZERO)
		for j in range(6):
			var game=j==4
			world.cam.size=160.
			world.cam.rotation.x=-asin(.9/1.12) if game else 0.
			world.cam.position=Vector3(0,42 if game else 45,0)+world.cam.basis.z*400
			world.preview_only=not game
			world.puppets.inspect_pose=j<4
			var angle=[0,PI*.25,PI*.5,PI,0,-.5][j]
			world.hero(i,Vector2.ZERO,Vector2(sin(angle),cos(angle)),j==5,0.,2 if j==5 else 0,.53 if j==5 else 1.,false,false,0)
			world.flush()
			await RenderingServer.frame_post_draw
			var img=room.get_texture().get_image()
			var tag=["front","45","side","back","game","attack"][j]
			img.save_png(output+"%02d_"%i+tag+".png")
			if j==5:continue
			sheet.blend_rect(img,Rect2i(40,0,400,330),Vector2i((j+1)*400,0))
			if j==1:
				img.resize(282,194,Image.INTERPOLATE_LANCZOS)
				roster.blend_rect(img,Rect2i(31,0,220,194),Vector2i((i%6)*220,(i/6)*196))
		sheet.save_png(output+"%02d_sheet.png"%i)
	roster.save_png(output+"roster.png")
	quit()
