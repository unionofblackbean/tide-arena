extends RefCounted
## 17–21 号 2D 选人卡（黑描边平涂/简笔画，与 00–16 卡片统一）；21 号保留附件简笔画的黄冠、苦脸、尖耳与线条人。
const FACES=[preload("res://art/hero17.png"),preload("res://art/hero18.png"),preload("res://art/hero19.png"),preload("res://art/hero20.png"),preload("res://art/hero21.png")]
## 00 号奶龙：与 17–21 号同画风的扁平透明立绘（空手、暖黄圆头绿眼浅肚皮），与 3D 模型的配色一致。
const NAILONG=preload("res://art/nailong.png")
const DUO=[preload("res://art/duo0.svg"),preload("res://art/duo1.svg"),preload("res://art/duo2.svg"),preload("res://art/duo3.svg"),preload("res://art/duo4.svg"),preload("res://art/duo5.svg"),preload("res://art/duo6.svg"),preload("res://art/duo7.svg"),preload("res://art/duo8.svg"),preload("res://art/duo9.svg"),preload("res://art/duo10.svg"),preload("res://art/duo11.svg"),preload("res://art/duo12.svg"),preload("res://art/duo13.svg"),preload("res://art/duo14.svg")]
## Modular art rig. Only the previous character's id, CanvasItem and transform are
## reused between parts. Source pixels and anchors live in the packed atlas index.
const MAP=preload("res://art/sheet.gd").parts
const SHEET=preload("res://art/roster.png")
const COLOR=[Color("fff267"),Color("ffb032"),Color("ee72ff"),Color("ff9e36"),
	Color("f42d5e"),Color("43f2d4"),Color("ff9342"),Color("89e3ff"),
	Color("63eeff"),Color("efff85"),Color("a7eb50"),Color("ffaf13"),
	Color("4dd9fc"),Color("ff58db"),Color("8be9ff"),Color("c8bdf9"),Color("7bf1c2")]
var _canvas:CanvasItem
var _hero:int
var _root:Vector2
var _factor:float
var _dir:float
var _roll:float

func _part(idx:int,at:Vector2,rot:float=0.0,zoom:float=1.0,color:Color=Color.WHITE):
	var r=MAP[_hero][idx]
	var flip=Vector2(_dir,1)
	_canvas.draw_set_transform(_root+at.rotated(_roll)*flip*_factor,(rot+_roll)*_dir,flip*zoom*_factor/3.0)
	_canvas.draw_texture_rect_region(SHEET,Rect2(r[4],r[5],r[2],r[3]),Rect2(r[0],r[1],r[2],r[3]),color)

var _bounds={}

# 立绘透明内容边界（0..1 归一化），用于把角色等比放进卡片图片区。
func content(id:int)->Rect2:
	if _bounds.has(id): return _bounds[id]
	var rect=Rect2(0,0,1,1)
	var tex:Texture2D=NAILONG if id==0 else (FACES[id-17] if id>=17 else null)
	if tex:
		var img=tex.get_image()
		if img and img.get_width()>0 and img.get_height()>0:
			if img.is_compressed(): img.decompress()
			var used=img.get_used_rect()
			if used.size.x>0 and used.size.y>0:
				rect=Rect2(Vector2(used.position)/Vector2(img.get_width(),img.get_height()),Vector2(used.size)/Vector2(img.get_width(),img.get_height()))
	_bounds[id]=rect
	return rect

func draw_fit(canvas:CanvasItem,tex:Texture2D,region:Rect2,area:Rect2,offset=0.0):
	var k=minf(area.size.x/region.size.x,area.size.y/region.size.y)
	var size=region.size*k
	var pos=Vector2(area.position.x+(area.size.x-size.x)*.5,area.position.y+area.size.y-size.y+offset)
	canvas.draw_texture_rect_region(tex,Rect2(pos,size),region)

# 选角卡独立图片区：按透明内容等比缩放居中，不再按固定像素高度溢出卡框。
func draw_card(canvas:CanvasItem,id:int,area:Rect2,t:float):
	var pad=3.0
	var box=Rect2(area.position+Vector2(pad,pad),area.size-Vector2(pad*2,pad*2))
	if id==0 or id>=17:
		var tex=NAILONG if id==0 else FACES[id-17]
		var u=content(id)
		var full=Vector2(tex.get_width(),tex.get_height())
		# 立绘偏高：图片区内再留一圈内边距，头尾都不贴卡片上沿或姓名条，四周完整留白。
		var inner=box.grow(-5.0)
		draw_fit(canvas,tex,Rect2(u.position*full,u.size*full),inner,sin(t*3)*1.1)
		return
	var s=minf(box.size.y/88.0,box.size.x/98.0)
	draw_hero(canvas,id,Vector2(box.position.x+box.size.x*.5,box.position.y+box.size.y-1),s,Vector2.RIGHT,0,t)

# 记分板等小圆形头像位。
func draw_avatar(canvas:CanvasItem,id:int,center:Vector2,size:float):
	if id==0 or id>=17:
		var tex=NAILONG if id==0 else FACES[id-17]
		var u=content(id)
		var full=Vector2(tex.get_width(),tex.get_height())
		draw_fit(canvas,tex,Rect2(u.position*full,u.size*full),Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size))
		return
	draw_hero(canvas,id,center+Vector2(0,size*.34),size/92.0,Vector2.RIGHT,0,0)

func draw_icon(canvas:CanvasItem,id:int,skill:int,center:Vector2,size:float):
	if id>=17:
		canvas.draw_texture_rect(DUO[(id-17)*3+skill],Rect2(center-Vector2.ONE*size/2,Vector2.ONE*size),false)
		return
	var r=MAP[clampi(id,0,16)][7+clampi(skill,0,2)]
	var scale=size/224.0
	canvas.draw_texture_rect_region(SHEET,Rect2(center+Vector2(r[4],r[5])*scale,Vector2(r[2],r[3])*scale),Rect2(r[0],r[1],r[2],r[3]))

func draw_hero(canvas:CanvasItem,id:int,pos:Vector2,scale:float,aim:Vector2,anim:int,t:float,form:int=0):
	if id==0:
		# 空手静态立绘：待机、行走与选角卡片一致，出招时道具由 3D 侧表现。
		var size=132.0*scale
		canvas.draw_texture_rect(NAILONG,Rect2(pos-Vector2(size*.5,size*.97+sin(t*3)*1.2),Vector2.ONE*size),false)
		return
	if id>=17:
		var size=116.0*scale
		canvas.draw_texture_rect(FACES[id-17],Rect2(pos-Vector2(size*.5,size*.87+sin(t*3)*1.4),Vector2.ONE*size),false)
		return
	_canvas=canvas
	_hero=clampi(id,0,16)
	_factor=scale
	_root=pos
	_dir=-1 if aim.x < -0.02 else 1
	_roll=0.0
	var glow=COLOR[_hero]
	var loop=anim<=1
	var walking=anim==1
	var progress=clampf(t/[1.0,1.0,0.32,0.52,0.75][anim],0,1)
	var wave=sin(t*3.7+id*0.37) if loop else 0.0
	var stride=sin(t*15.5) if walking else 0.0
	var heel=cos(t*15.5) if walking else 0.0
	var attack=anim==2
	var skill=anim==3
	var ult=anim==4
	# A short anticipation, accelerative forward reach and soft recovery.
	var wind=sin(PI*minf(1,progress/0.34)) if not loop else 0.0
	var push=sin(PI*clampf((progress-0.19)/0.81,0,1)) if not loop else 0.0
	var snap=pow(maxf(0,push),2.5)
	var lift=0.0
	var reach=0.0
	var pitch=0.0
	var gesture=0.0
	var thrust=0.0
	var tilt=atan2(aim.y,absf(aim.x))
	var swing=id in [4,9,12,14,16]
	var jab=id in [0,2,7]
	if id==1 and form==1:
		var hover=Vector2(0,-40+sin(t*8)*2)
		_part(6,hover,0.05+stride*.03,1.23)
		canvas.draw_set_transform(pos+hover*scale,0,Vector2.ONE*scale)
		var rotor=Vector2(42*cos(t*33),6*sin(t*33))
		var shaft=Vector2(0,-21)
		canvas.draw_line(shaft-rotor,shaft+rotor,Color("152041"),4.5,true)
		canvas.draw_arc(shaft,4,0,TAU,12,Color.ORANGE,2)
		if attack:
			canvas.draw_circle(Vector2(_dir*27,8),8*push,glow)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	if attack:
		if jab or swing:
			reach=12*push-6*wind
			pitch=.17*snap-.13*wind
			thrust=9*push
			gesture=1.85*push-1.0*wind if swing else -0.32*snap
		else:
			reach=4*wind-6*snap
			pitch=-.18*snap
			thrust=9*wind-3*snap
			gesture=-.42*snap if id not in [1,5,6] else -1.0*wind+.42*push
	elif skill:
		lift=10*push-5*wind
		gesture=-.75*wind+.6*snap
		pitch=.15*push-.13*wind
		reach=4*push
		thrust=12*push
	elif ult:
		lift=17*push-5*wind
		gesture=-.9*push
		pitch=-.1*push
		thrust=9*snap
	# Pose overrides distinguish throw, parry, plunge and dash actions.
	if attack:
		match id:
			0: thrust+=6*snap
			3,11: gesture=.22*wind-.82*push
			5: gesture=1.55*push-1.2*wind
			9: gesture=1.28*push-.87*wind
			10: reach=10*push
			12: gesture=1.2*push-.89*wind
			13: thrust=2*wind-4*push
			14: gesture=1.46*push-.84*wind
			16: gesture=-.6*push+1.36*wind
	elif skill:
		match id:
			0,3,6:
				gesture=-1.4*wind+.46*push
				lift=6*wind
				reach+=6*snap
			1: gesture=-1.4*push
			2,7,16:
				if id==7 and not form:
					_roll=TAU*smoothstep(.14,.92,progress)
					_root+=Vector2((_dir*-42)*sin(_roll),42*(cos(_roll)-1))*scale
				else:
					pitch=.38*push
					reach=12*push
					lift=5*push
			4,5:
				lift=-5*snap+4*wind
				gesture=2.35*push-.6*wind
			8,11,14:
				pitch=-.1*push
				thrust=4*snap
				gesture=-.5*push
			9,13: pitch=.4*push
			10: thrust=6*push
			12: gesture=-.3*push
			15: lift+=8*push
	elif ult:
		match id:
			0,9:
				lift=-5*push
				reach=-6*snap
				thrust=-5*push
				gesture=-.48*push
			2,4,5,11,15:
				lift+=5*push
				gesture=.42*snap
			6,7,14:
				gesture=1.55*push-.76*wind
				lift=9*push
			8,10: pitch=-.25*push
			12,16: gesture=-.32*push
			13:
				lift=8*wind-4*snap
				pitch=.34*push
	var bob=wave*1.4-absf(stride)*3-lift
	if id in [2,15]:bob+=-3+wave*2
	var chest=Vector2(reach*.6,-21+bob)
	var head=Vector2(reach+stride*.85,-49+bob+wave-absf(heel)*1.3+tilt*1.35)
	var pan=pitch+stride*.08
	var nod=pan+wave*.032+tilt*.10
	var shoulder=Vector2(18,-19+bob)+Vector2(reach,0)
	var palm=shoulder+Vector2(3+thrust,1-15*push*(1 if skill or ult else 0)+stride*3+wave)
	var backarm=chest+Vector2(-17-stride*4-thrust*.4,1+stride*2+wind*3-13*push*(1 if ult else 0))
	if not loop:
		_canvas.draw_set_transform(pos,0,Vector2.ONE*scale)
		if skill or ult:
			var alpha=Color(glow,clampf(push*.82,0,1))
			var radius=(52 if ult else 33)*progress+8
			_canvas.draw_set_transform(pos,0,Vector2(scale,scale*.47))
			for k in 4:
				var begin=progress*4+k*PI/2
				_canvas.draw_arc(Vector2.ZERO,radius,begin,begin+1.23,10,alpha,3,true)
			if ult:
				_canvas.draw_set_transform(pos,0,Vector2.ONE*scale)
				for k in 6:
					var v=Vector2.RIGHT.rotated(k*TAU/6+progress)
					var center=Vector2(0,-40)+v*(20+progress*41)
					_canvas.draw_line(center,center+v*8,alpha,3.7,true)
		elif swing or jab:
			_canvas.draw_arc(Vector2(0,-27),34+thrust,aim.angle()-1.35+progress,aim.angle()+.75+progress,18,Color(glow,push),5.5,true)
	if id==13 and ult:
		palm.y+=20*snap
	if id not in [0,15] and not (id==13 and ult and push>.18):
		_part(5,chest+Vector2(0,-4),-.09*wave-pan*.8)
	if id==2 and form:
		for s in [-1,1]:
			_part(6,chest+Vector2(s*(31+thrust),-26+s*wave*2),s*.36)
	for s in [-1,1]:
		var boot=Vector2(s*(9+stride*3.3),-7-maxf(0,heel*s)*6-lift*.77)
		_part(2,boot,stride*s*.29-s*.06+push*s*.25)
	# Link wrists to shoulders throughout the full reach of the wind-up.
	if not loop or walking:
		canvas.draw_set_transform(_root,_roll*_dir,Vector2(_dir,1)*scale)
		for wrist in [palm,backarm]:
			var shoulder_at=chest+Vector2(signf(wrist.x-chest.x)*11,0)
			if wrist.distance_squared_to(shoulder_at)>125:
				canvas.draw_line(shoulder_at,wrist,Color("131D3A"),11,true)
				canvas.draw_line(shoulder_at,wrist,glow.darkened(.35),6,true)
	_part(3,backarm,.25-stride*.45+push*.96)
	if id==5 and not loop:
		_part(6,backarm+Vector2(-5,4),-.32+gesture)
	if id==1 and _dir<0:
		_dir=1
		_part(1,Vector2(-chest.x,chest.y),-pan)
		_dir=-1
	else:
		_part(1,chest,pan)
	_part(0,head,nod)
	if id==13:
		_part(6,head+Vector2(0,-17),t*21 if form else stride*.5+wave*.24+gesture)
	if id==7 and not form:
		_part(6,chest+Vector2(0,-6),pan)
	if id==7 and form:
		_part(4,backarm+Vector2(-4,1),-.48+gesture)
	if id==13 and ult and push>.18:
		_part(5,palm+Vector2(34,-8),wind*-.4)
	_part(3,palm,-.28-stride*.38-gesture*.64)
	var weapon=palm+Vector2(5,4)
	var rot=gesture+tilt*.34+.1
	if swing:
		rot=.32+tilt*.24+gesture
	elif id in [8,13]:
		rot=tilt+gesture
		weapon+=Vector2.RIGHT.rotated(tilt)*3
	elif id==1 and (skill or ult):
		_part(6,chest+Vector2(0,-36-progress*33),-.1,0.65*push+.01,Color(1,1,1,push))
	var weight=1.0+snap*.19
	if attack and id in [1,6,15]:
		weapon+=Vector2.RIGHT.rotated(tilt)*24*push
	if id==7 and not form: weight=.78
	if skill and id in [3,6]:
		weapon+=Vector2(17*push,-9*snap)
	# 道具叠层只在出招帧出现：待机、行走与静态选角保持空手，与 3D 手持物规则一致。
	if not loop:
		if id==9 and _dir<0:
			_dir=1
			_part(4,Vector2(-weapon.x,weapon.y),-rot,weight)
			_dir=-1
		else:
			_part(4,weapon,rot,weight)
	if skill or ult:
		# Identity seal marks the cast, matching the corresponding HUD texture.
		_part(8 if skill else 9,backarm+Vector2(-15,-10-10*snap),0,.14+.17*snap,Color(1,1,1,push))
	elif attack and not swing and not jab:
		canvas.draw_set_transform(pos,0,Vector2.ONE*scale)
		var muzzle=weapon*Vector2(_dir,1)+aim*(30 if id in [8,13] else 14)
		for k in [-1,0,1]:
			var ray=aim.rotated(k*.53)
			canvas.draw_line(muzzle+ray*4,muzzle+ray*(5+10*push),Color(glow,snap),3.5,true)
	canvas.draw_set_transform(Vector2.ZERO)
