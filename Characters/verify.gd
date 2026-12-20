extends SceneTree

var errors=0
var checks=0
var output=ProjectSettings.globalize_path("res://../Characters/review/")

func _initialize():
	run.call_deferred()

func verify(ok,detail):
	checks+=1
	if not ok:
		errors+=1
		push_error(str(detail))

func run():
	var room=SubViewport.new()
	room.own_world_3d=true
	room.transparent_bg=true
	room.msaa_3d=Viewport.MSAA_4X
	room.size=Vector2i(320,220)
	room.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(room)
	var field=load("res://field.gd").new()
	field.preview_only=true
	room.add_child(field)
	field.cam.size=214.
	field.cam.position=Vector3(0,46,0)+field.cam.basis.z*400
	var sheet=Image.create(7*200,22*138,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("354e73"))
	for i in 22:
		var normal
		var idle
		for j in 7:
			var action=[0,1,2,3,4,0,0][j]
			field.hero(i,Vector2.ZERO,Vector2.DOWN,j==1,.11,action,.5,j==4,j==5,.15 if j==6 else 0.)
			field.flush()
			var actor=field.puppets.pool[i][0]
			var parts=actor.parts
			var mode=3 if i==4 and j==4 else [0,0,0,0,0,1,2][j]
			verify(actor.root.visible and actor.mode==mode,[i,j,"mode"])
			var held=preload("res://held.gd").shown(i,action,.5)
			for group in held:
				if parts.has(group):
					verify(parts[group][0].visible==held[group],[i,j,group])
				elif i>=17 or i==0:
					verify(not held[group],[i,j,"missing",group])
			if i==19: verify(parts.BackFork[0].visible!=held.WeaponL,[i,j,"fork"])
			if i==2: verify(parts.Extra[0].visible==(j==4),[i,j,"extra arms"])
			if i==7: verify(parts.Collar[0].visible!=(j==4),[i,j,"collar"])
			if j==2 and i in [8,13]:
				var bore=parts.Weapon[0].global_basis.x.normalized()
				verify(bore.dot(Vector3.BACK)>.99,[i,"forward barrel",bore])
			if i in [0,18,20,21]:
				verify(parts.has("Face") and parts.Face[0].mesh.get_faces().size()>100,[i,"modeled face"])
			if j==0 and i in [17,19]:
				var head=parts.Head[0].mesh
				var painted=false
				for surface in head.get_surface_count():
					var material=head.surface_get_material(surface)
					if material is BaseMaterial3D and material.albedo_texture!=null:
						painted=true
				verify(painted and not parts.has("Face"),[i,"original face texture"])
			if j==0:
				print("%02d "%i,parts.keys())
				idle=parts.ArmR[0].transform
			if j in [1,2,3,4]: verify(not parts.ArmR[0].transform.is_equal_approx(idle),[i,j,"arm"])
			await RenderingServer.frame_post_draw
			var img=room.get_texture().get_image()
			var b=img.get_used_rect()
			verify(b.size.y>50 and b.position.y>0 and b.end.y<220,[i,j,"bounds",b])
			if j==0: normal=img
			if j>0: verify(normal.get_data()!=img.get_data(),[i,j,"pixels"])
			img.resize(200,138,Image.INTERPOLATE_LANCZOS)
			sheet.blend_rect(img,Rect2i(0,0,200,138),Vector2i(j*200,i*138))
		field.flush()
		verify(not field.puppets.pool[i][0].root.visible,[i,"pool"])
	# Verify the right blade grip stay attached through combo changes and stowing.
	for combo in 3:
		for phase in [.05,.35,.65,.95,1.]:
			field.hero(17,Vector2.ZERO,Vector2.DOWN,false,0.,2,phase,true,false,0.,1.,combo)
			field.flush()
			var parts=field.puppets.pool[17][0].parts
			var grip=Vector3(14,24,4)
			verify(parts.Weapon[0].visible==(phase<1.),[combo,phase,"stow"])
			verify((parts.Weapon[0].transform*grip).distance_to(parts.ArmR[0].transform*grip)<.01,[combo,phase,"grip"])
	verify(sheet.save_png(output+"states.png")==OK,"save")
	for fade in [false,true]:
		field.hero(5,Vector2.ZERO,Vector2.DOWN,false,0,0,1.,false,fade,0)
	field.flush()
	var pair=field.puppets.pool[5]
	verify(pair.size()==2 and pair[0].mode==0 and pair[1].mode==1,"independent instances")
	verify(pair[0].parts.Head[0].get_surface_override_material(0)!=pair[1].parts.Head[0].get_surface_override_material(0),"shared material state")
	room.queue_free()
	await process_frame
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.chosen=14
	scene.start()
	scene.warm_e=-1.0 # Capture the match after the entry fade.
	scene.set_physics_process(false)
	for ids in [[14,15,5,16,17,18],[0,1,2,3,4,6],[7,8,9,10,11,12],[13,13,17,18,15,14],[19,20,17,18,1,0]]:
		scene.game=scene.Battle.new(ids)
		scene.visual.clear()
		for p in scene.game.players:
			p.p=[Vector2(800,860),Vector2(800,700),Vector2(450,1010),Vector2(450,765),Vector2(1150,1010),Vector2(1150,765)][p.id]
			p.safe=0
			p.reveal=2
			p.aim=Vector2(.25,1).normalized()
		for frame in 4:
			await process_frame
			await RenderingServer.frame_post_draw
		verify(scene.world!=null and scene.mode=="play",ids)
		verify(root.get_texture().get_image().save_png(output+"battle_%02d.png"%ids[0])==OK,ids)
	print("CHECKS ",checks," FAILED ",errors)
	scene.sound.silence()
	await create_timer(.15).timeout
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
