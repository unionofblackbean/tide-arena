extends "res://volume.gd"

func stroke3(a,b,width,color,alpha=1.):
	var d=b-a
	if d.length_squared()<.01: return
	var pivot_before=local_frame
	var transform=Transform3D(Basis.looking_at(-d.normalized(),Vector3.RIGHT if absf(d.normalized().y)>.95 else Vector3.UP),(a+b)*.5)
	local_frame=local_frame*transform
	push("x",Vector3.ZERO,Vector3(width,width,d.length()),color,Vector3.ZERO,alpha)
	local_frame=pivot_before

func flames(p,y,size,t):
	for i in 5:
		var flick=.75+.24*sin(t*17.+i*2.4)
		var q=p+Vector2.RIGHT.rotated(i*TAU/5.+t*.55)*size*.28
		var h=size*flick
		push("c",at(q,y+h*.31),Vector3(h*.65,h,h*.61),"f95033",Vector3(.24*sin(i),i,.22*cos(i)),.81)
		push("c",at(q,y+h*.17),Vector3(h*.38,h*.69,h*.36),"ffbd4a",Vector3(.2*sin(i),i,.18*cos(i)),.94)
		push("s",at(q,y+h*.58+fmod(t*24.+i*9.,size)),Vector3.ONE*maxf(2.,size*.11),"ffe29c",Vector3.ZERO,.66)

func fire_field(p,r,t):
	disk(p,r,"f87730",3,.18)
	for i in 13:
		var angle=i*2.399963
		var q=p+Vector2.RIGHT.rotated(angle)*r*sqrt(float(i)/13.)
		flames(q,3.,32.+12.*sin(i*1.9+t*2.1),t+i*.29)

func hexagram(p,r,t):
	disk(p,r,"bd173e",3,.20)
	ring(p,r,"ff597d",4,.8)
	ring(p,r*.92,"fa254f",4,.55)
	for tri in 2:
		for i in 3:
			var a=p+Vector2.UP.rotated(i*TAU/3.+tri*PI)*r*.9
			var b=p+Vector2.UP.rotated((i+1)*TAU/3.+tri*PI)*r*.9
			stroke3(at(a,5),at(b,5),3.6,"ffa2aa",.9)
	for i in 6:
		var q=p+Vector2.UP.rotated(i*TAU/6.)*r*.8
		push("i",at(q,9.+6.*sin(t*4.+i)),Vector3(7,17,7),"ff5678",Vector3(0,t,0),.78)

func rocket(p,dir,height,t):
	disk(p,12,"090513",2.,.35)
	local_frame=pivot(at(p,height),Vector3(.34,atan2(dir.x,dir.y),0))
	push("d",Vector3.ZERO,Vector3(13,13,37),"efe7d5",Vector3(PI/2,0,0))
	push("c",Vector3(0,0,24),Vector3(13,20,13),"ff8b40",Vector3(PI/2,0,0))
	push("d",Vector3(0,0,6),Vector3(13.5,13.5,5),"ffb55b",Vector3(PI/2,0,0))
	push("s",Vector3(0,7.,-1),Vector3(5,2,7),"be3f36")
	for i in 4:
		var a=i*PI/2
		push("x",Vector3(8*cos(a),8*sin(a),-13),Vector3(12,2,9),"a24140",Vector3(0,0,a))
	var tail=18.+6.*sin(t*48.)
	push("c",Vector3(0,0,-20-tail*.43),Vector3(12,tail,12),"f56c38",Vector3(-PI/2,0,0),.86)
	push("c",Vector3(0,0,-20-tail*.30),Vector3(6,tail*.8,6),"fff5b0",Vector3(-PI/2,0,0),.91)
	local_frame=Transform3D.IDENTITY
	for i in 3:
		var pos=p-dir*(36.+i*15.)
		push("s",at(pos,height+4.+i*4.),Vector3.ONE*(10.+i*5.),"c9b5b5",Vector3.ZERO,.38-i*.09)

func ball_model(t,basket):
	var spin=Vector3(t*12.,.3,t*6.)
	push("s",Vector3.ZERO,Vector3.ONE*(27. if basket else 24.),"e78437" if basket else "ce5478")
	var seam="472638" if basket else "ffb1b6"
	for i in (3 if basket else 6):
		var tilt=spin+Vector3(i*.55,i*.79,i*.43)
		push("r",Vector3.ZERO,Vector3(27.6,8.5,27.6) if basket else Vector3(24.6,7.,22.8),seam,tilt)
	if not basket:
		for i in 3:
			push("s",Vector3(0,sin(t*10.+i)*3.,-13.-i*5.),Vector3(2.4,2.4,8.),"ff9caf")

func lantern_model():
	for y in [-11.,11.]:
		push("d",Vector3(0,y,0),Vector3(27,5,27),"506ab4")
	push("r",Vector3(0,18,0),Vector3(17,8,17),"aeeaff",Vector3(PI/2,0,0))
	push("i",Vector3.ZERO,Vector3(24,25,24),"9ee7ff",Vector3.ZERO,.8)
	push("s",Vector3.ZERO,Vector3.ONE*13.,"e4fdff")
	for i in 4:
		var d=Vector2.RIGHT.rotated(i*TAU/4.)*12.
		push("x",Vector3(d.x,0,d.y),Vector3(3,23,3),"5d88c5")

func chicken_model():
	push("s",Vector3.ZERO,Vector3(34,24,38),"b05331")
	push("s",Vector3(0,4,6),Vector3(31,21,25),"d67b33")
	for side in [-1,1]:
		push("s",Vector3(side*14,2,-9),Vector3(15,19,26),"a14d32",Vector3(0,side*.4,0))
		push("s",Vector3(side*13,-2,11),Vector3(18,16,24),"ef9b41",Vector3(.23,side*.45,0))
		var end=Vector3(side*22,-5,26)
		stroke3(Vector3(side*13,0,12),end,4.,"fff0cf")
		for i in [-1,1]:
			push("s",end+Vector3(i*2.4,0,1),Vector3.ONE*5.,"fff0cf")

func cat_model(p,dir,t,following):
	disk(p,23,"1b1428",2,.46)
	local_frame=pivot(at(p,1.),Vector3(0,atan2(dir.x,dir.y),0))
	var fur="d59268" if following else "edb986"
	var bob=1.5*sin(t*13.) if following else .7*sin(t*5.)
	push("s",Vector3(0,19+bob,-5),Vector3(28,25,42),fur)
	push("s",Vector3(0,17+bob,9),Vector3(20,24,24),"f9dfc6")
	push("s",Vector3(0,28+bob,18),Vector3(27,24,25),fur)
	push("s",Vector3(0,23+bob,29),Vector3(14,9,7),"f9dfc6")
	push("s",Vector3(0,25+bob,32),Vector3(4,3,3),"854456")
	for k in [-1,1]:
		push("c",Vector3(k*9,40+bob,15),Vector3(12,16,11),fur,Vector3(0,0,-k*.18))
		push("c",Vector3(k*9,40+bob,19),Vector3(6,10,5),"ef9c9f")
		push("s",Vector3(k*6,29+bob,29),Vector3(4,5,4),"354d43")
		for z in [-16.,11.]:
			var stride=sin(t*13.+k*TAU/4.+z)*4. if following else 0.
			push("s",Vector3(k*9,8,z+stride),Vector3(9,17,10),fur)
			push("s",Vector3(k*9,4,z+stride+3),Vector3(11,8,14),"f9dfc6")
	var last=Vector3(0,19,-23)
	for j in range(1,8):
		var q=Vector3(sin(t*3.+j*.42)*j*1.4,19+j*2.8,-22-j*3.)
		stroke3(last,q,5.-j*.34,fur)
		push("s",q,Vector3.ONE*(5.-j*.34),fur)
		last=q
	local_frame=Transform3D.IDENTITY

func square_frame(p,r,height,color,wall):
	for i in 4:
		var d=Vector2.RIGHT.rotated(i*PI/2.)
		var edge=p+d*r
		var side=d.orthogonal()*r
		var a=edge-side
		var b=edge+side
		stroke3(at(a,4),at(b,4),4.,color,.86)
		stroke3(at(a,height),at(b,height),2.8,color,.71)
		stroke3(at(a,4),at(a,height),3.4,color,.8)
		if wall>0.:
			push("x",at(edge,height*.5),Vector3(2*r,height,1.8),color,Vector3(0,(i+1)*PI/2.,0),wall)

func ice_prison(p,t):
	push("i",at(p,57),Vector3(73,124,73),"78d9f3",Vector3(0,.4,0),.47)
	push("i",at(p+Vector2(-26,14),22),Vector3(25,47,26),"baf8ff",Vector3(.19,1.1,-.17),.69)
	push("i",at(p+Vector2(26,10),28),Vector3(31,59,31),"9fd8ff",Vector3(-.22,.6,.19),.66)
	ring(p,43,"d5f7ff",4,.77)

func frost_charge(p,aim,progress):
	var m=p+aim*34.
	var width=lerpf(1.3,18.,progress)
	stroke3(at(m,42),at(m+aim*(130.+progress*150.),42),width,"92f0ff",.38)
	push("s",at(m,42),Vector3.ONE*(7.+progress*19.),"ccfcff",Vector3.ZERO,.86)

func sound_wall(p,r,t):
	for i in 48:
		var angle=i*TAU/48.
		var d=Vector2.RIGHT.rotated(angle)
		var pulse=.5+.5*sin(t*13.-i*.43)
		var h=30.+pulse*65.
		push("x",at(p+d*r,h*.5),Vector3(17,h,4),"ff58ba",Vector3(0,PI/2.-angle,0),.4)
		push("x",at(p+d*r,h),Vector3(17,3,4),"ffc0e7",Vector3(0,PI/2.-angle,0),.82)
	for i in 3:
		var q=fmod(t*1.7+i/3.,1.)
		ring(p,q*r,"ff9bcf",6,.55*(1.-q))

func dragon_model(p,angle,t,k):
	var color="38d992" if k==0 else "5bbbe8"
	var pale="bbffd5" if k==0 else "c3efff"
	var head=p+Vector2.RIGHT.rotated(angle)*113.
	for j in range(14,-1,-1):
		var a=angle-j*.113
		var r=113.+sin(j*.66-t*8.)*8.
		var q=p+Vector2.RIGHT.rotated(a)*r
		var w=18.-j*.93
		push("s",at(q,42.+sin(t*5.-j*.46)*11.),Vector3(w,w,w*1.75),color,Vector3(0,-a,0),.96)
		if j%2==0:
			push("c",at(q,48.+sin(t*5.-j*.46)*11.),Vector3(w*.53,w*.75,w*.68),pale,Vector3(-.42,-a,0),.9)
	var y=42.+sin(t*5.)*11.
	var dir=Vector2.RIGHT.rotated(angle+PI/2.)
	local_frame=pivot(at(head,y),Vector3(0,atan2(dir.x,dir.y),0))
	push("s",Vector3(0,1.,5.),Vector3(26,23,31),color)
	push("s",Vector3(0,-4.,20.),Vector3(20,12,21),pale)
	for side in [-1,1]:
		push("s",Vector3(side*10,4,14),Vector3(6,6,6),"fff29a")
		push("s",Vector3(side*10,4,17),Vector3(3,5,3),"203145")
		push("c",Vector3(side*10,14,-4),Vector3(7,24,7),"ffe6b0",Vector3(-.5,0,side*.35))
		stroke3(Vector3(side*8,-4,22),Vector3(side*23,-2,29),2.,pale,.8)
	local_frame=Transform3D.IDENTITY

func smoke(p,r,progress,t,color):
	var fade=1.-progress
	if progress<.4:
		ring(p,r*lerpf(.3,1.1,progress/.4),"ffc380",5,.75*(1.-progress/.4))
		push("s",at(p,16.+progress*28.),Vector3(r*.94,r*.58,r*.94),"ffad56",Vector3.ZERO,.79*(1.-progress/.4))
	for i in 8:
		var q=p+Vector2.RIGHT.rotated(i*TAU/8.+sin(p.x+p.y)*.8)*r*(.19+progress*.78)
		var y=9.+progress*(38.+(i%3)*14.)
		var w=(18.+r*.24)*(.68+progress*.88)
		var col="aa929e" if i%2 else "665767"
		push("s",at(q,y),Vector3(w*1.3,w,w*1.25),col,Vector3(t*.27,i,0),fade*.65)
		if progress<.62:
			var spark=q+(q-p)*.22
			push("c",at(spark,y*.78),Vector3(5,12,5),color,Vector3(.74,i,.2),fade*.86)
