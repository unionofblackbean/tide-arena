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

# ── 命中与击败表现：battle 侧只记录坐标/伤害，这里把打击感画出来 ──
# 比例校准：对局视角下 1 世界单位 ≈ 0.87 像素、角色高约 50，特效半径要 100+ 才压得住场面。
func impact(p,size,progress,t,col,amount,heavy):
	var k=1.-progress
	var kk=k*k
	var u=size*2.6
	var r=u*(.5+.7*progress)
	# 地面冲击：深色坑 + 橙色主环 + 内圈白环
	disk(p,r*1.1,"1a1020",2.8,.9*kk)
	ring(p,r*1.3,"ff8a3c",13.,1.0*kk)
	ring(p,r*.92,"fff6d0",6.,1.0*kk)
	# 命中核心：暖白闪光，只在最初半程存在
	if progress<.5:
		var f=1.-progress/.5
		push("s",at(p,40.),Vector3.ONE*(u*.42*(.6+.4*f)),"fff0b8",Vector3.ZERO,1.0*f)
		push("s",at(p,20.),Vector3.ONE*(u*.7*f),"ffb14a",Vector3.ZERO,.5*f)
	# 放射碎片：八根金色棱柱向外抛
	for i in 8:
		var ang=i*TAU/8.+.31*p.x+progress*.22
		var q=p+Vector2.RIGHT.rotated(ang)*(u*(.55+progress*1.25))
		push("i",at(q,20.+progress*52.),Vector3(u*.15,u*(.55+.6*kk),u*.15),"ffd76a" if i%2 else "fff8dd",Vector3(.22,ang,0),.98*kk)
	if heavy:
		ring(p,r*1.8,col,14.,1.0*kk)
		ring(p,r*2.2,"fff3c0",6.,.85*kk)
		# 重击再叠一层放射速度线，让画面有「被撞开」的方向感。
		for i in 8:
			var sa=i*TAU/8.+.27
			var inner=p+Vector2.RIGHT.rotated(sa)*(r*.7)
			var outer=p+Vector2.RIGHT.rotated(sa)*(r*(1.6+1.2*progress))
			stroke3(at(inner,3.),at(outer,3.),7.5-3.0*progress,"fff0c4",.7*kk)

# ── 通用技能脉冲：从地面上炸开的能量环，所有 fx() 都走这里 ──
func pulse_fx(p,r,progress,t,c):
	var k=1.-progress
	var rr=maxf(5.,r*progress)
	# 地面：暗色压痕 + 双环，环由细变粗再散开。
	disk(p,rr*1.1,"120c1a",2.4,.62*k)
	disk(p,rr*.78,"2b1832",2.0,.4*k)
	ring(p,rr,c,11.,clampf(.98*k,.1,1.0))
	ring(p,rr*.62,"fff6dc",5.,.92*k)
	ring(p,rr*1.5,c,5.,.55*k)
	# 竖向：一根随脉冲散去的光柱，白芯保证在嘈杂地面上也能看见。
	var h=(18.+r*.8)*(1.-progress)
	if h>3.0:
		push("d",at(p,h*.5),Vector3(maxf(9.,r*.3),h,maxf(9.,r*.3)),c,Vector3.ZERO,.52*k)
		push("d",at(p,h*.5),Vector3(maxf(4.,r*.12),h,maxf(4.,r*.12)),"fffdf6",Vector3.ZERO,.8*k)
	# 碎片：一圈棱柱向外抛并上浮。
	for j in 12:
		var a=j*TAU/12.+t*.6
		var q=p+Vector2.RIGHT.rotated(a)*(rr*(.55+.8*progress))
		push("i",at(q,10.+30.*sin(PI*progress)*(1.+j%3*.4)),Vector3(9,26,9),c if j%2 else "fff6de",Vector3(.34,a,0),.95*k)
	# 地面裂纹：沿六个方向拉出的细线，落地感更重。
	for j in 6:
		var a=j*TAU/6.+.22
		stroke3(at(p+Vector2.RIGHT.rotated(a)*rr*.4,1.6),at(p+Vector2.RIGHT.rotated(a)*(rr*1.8),1.6),3.4,c,.45*k)

# ── 技能起手：旋转符文环 + 上升光柱 + 碎光上浮 ──
func cast_flare(p,r,progress,t,col,tier):
	var k=1.-progress
	var burst=sin(PI*minf(1.0,progress*1.25))
	# 起手瞬间的一记白色冲击环，先把注意力抓过来。
	if progress<.34:
		var f=1.-progress/.34
		ring(p,r*(.35+progress*1.5),"fffdf2",9.,.9*f)
	# 地面符文环：两圈反向旋转的刻线，随技能档位变大。
	ring(p,r*(.55+.55*progress),col,10.,.95*k)
	ring(p,r*(.34+.95*progress),"fff6de",5.,.9*k)
	disk(p,r*.42,"150d1c",2.0,.5*k)
	for i in 14:
		var a=i*TAU/14.+t*(2.2 if tier<2 else 3.4)
		var q=p+Vector2.RIGHT.rotated(a)*(r*(.5+.4*progress))
		var out=p+Vector2.RIGHT.rotated(a)*(r*(.78+.5*progress))
		stroke3(at(q,2.5),at(out,2.5),5.0,col,.8*k)
	# 上升光柱：越靠近起手瞬间越亮越高。
	var h=(52.+r*1.15)*burst
	if h>2.0:
		push("d",at(p,h*.5),Vector3(r*.46,h,r*.46),col,Vector3.ZERO,.5*burst)
		push("d",at(p,h*.5),Vector3(r*.2,h,r*.2),"fffdf4",Vector3.ZERO,.85*burst)
	# 碎光上浮：每一片都是角色主色的棱柱，读作「能量正在聚集」。
	for i in 12:
		var sa=i*TAU/12.+progress*2.6
		var sq=p+Vector2.RIGHT.rotated(sa)*(r*(.32+.28*progress))
		push("i",at(sq,8.+progress*(64.+i%3*20.)),Vector3(9,32,9),col if i%2 else "fff4d8",Vector3(progress*3.,sa,0),.95*k)

# ── 血包/护甲拾取：绿色治疗绽放 / 蓝色护盾合拢 ──
func pickup_fx(p,progress,t,heal):
	var k=1.-progress
	var main="5ef2a0" if heal else "6fc4ff"
	var pale="d4ffe9" if heal else "d8f1ff"
	ring(p,34.+progress*46.,main,6.,.9*k)
	ring(p,20.+progress*30.,pale,3.,.8*k)
	var h=(96. if heal else 74.)*sin(PI*minf(1.,progress*1.15))
	if h>2.0:
		push("d",at(p,h*.5),Vector3(26,h,26),main,Vector3.ZERO,.34*(1.-progress*.5))
		push("d",at(p,h*.5),Vector3(11,h,11),pale,Vector3.ZERO,.6*(1.-progress*.5))
	for i in 6:
		var a=i*TAU/6.+t*3.
		var q=p+Vector2.RIGHT.rotated(a)*(24.+progress*30.)
		push("i",at(q,14.+progress*34.),Vector3(7,22,7),"fffdf0" if i%2 else main,Vector3(0,a,0),.92*k)
	# 护甲额外一圈合拢的六边形甲片，表达「加了一层壳」。
	if not heal:
		for i in 6:
			var a=i*TAU/6.
			var q=p+Vector2.RIGHT.rotated(a)*(60.-28.*progress)
			push("x",at(q,26.),Vector3(15,3,22),pale,Vector3(0,-a,0),.75*k)

# ── 跳板弹射 / 落地 / 泥沼 ──
func pad_burst(p,progress,t):
	var k=1.-progress
	var gold="ffd35e"
	ring(p,42.+progress*58.,gold,7.,.92*k)
	ring(p,26.+progress*34.,"fff6cf",3.,.8*k)
	for i in 5:
		var a=i*TAU/5.+t*1.6
		var q=p+Vector2.RIGHT.rotated(a)*(38.+progress*20.)
		push("i",at(q,16.+progress*64.),Vector3(9,26,9),gold,Vector3(0,a,0),.9*k)
	# 向上的三支箭头，明确「往上弹」。
	for i in 3:
		var q=p+Vector2(0,-18.-i*26.-progress*30.)
		push("x",at(q,0),Vector3(30.-i*6.,3.,10.),"ffee9a",Vector3(0,0,0),.85*k)

func land_puff(p,progress,t):
	var k=1.-progress
	disk(p,26.+progress*40.,"3a2f34",2.2,.5*k)
	ring(p,30.+progress*66.,"e6d5c0",5.,.7*k)
	for i in 8:
		var a=i*TAU/8.+t
		var q=p+Vector2.RIGHT.rotated(a)*(22.+progress*54.)
		push("c",at(q,9.+progress*14.),Vector3(12,9,12),"cbb9a6",Vector3(0,a,0),.55*k)

func mud_splash(p,r,progress,t):
	var k=1.-progress
	disk(p,r*(.5+.5*progress),"3f3230",1.8,.36*k)
	ring(p,r*(.55+.6*progress),"8f7a55",5.,.5*k)
	for i in 7:
		var a=i*TAU/7.+t*1.1
		var q=p+Vector2.RIGHT.rotated(a)*r*(.3+.5*progress)
		push("s",at(q,12.+progress*30.),Vector3(13,11,13),"6b5847",Vector3(0,a,0),.6*k)

# ── 场地机关地面层：减速泥沼与跳板，画在角色下面 ──
func mud_field(p,r,t):
	# 紫黑幽泥：深色底 + 亮紫边 + 旋转的内圈，一眼能认出是危险区域。
	disk(p,r,"0b0710",1.8,.46)
	disk(p,r*.9,"1d1226",1.7,.44)
	disk(p,r*.62,"2c1a38",1.6,.42)
	ring(p,r,"a35dff",7.,.62+.16*sin(t*2.4))
	ring(p,r*.9,"e9c6ff",2.6,.4+.1*sin(t*3.1))
	for i in 3:
		ring(p,r*(.34+i*.22),"8b5cf6",3.4,.3+.12*sin(t*2.8+i))
	for i in 12:
		var a=i*TAU/12.+sin(t*.7+i)*.35
		var q=p+Vector2.RIGHT.rotated(a)*r*sqrt(float(i)/12.)*.9
		var bub=.5+.5*sin(t*2.6+i*1.7)
		push("s",at(q,7.+bub*12.),Vector3(15.+bub*9.,10.+bub*14.,15.+bub*9.),"241430",Vector3(0,a,0),.6)
		push("c",at(q,8.+bub*13.),Vector3(7,6,7),"c9a2ff",Vector3(0,0,0),.68)
	# 内圈六个向内收的短刻线，暗示「进来就慢」，不做成表盘。
	for i in 6:
		var a=i*TAU/6.-t*.5
		var q0=p+Vector2.RIGHT.rotated(a)*(r*.46)
		var q1=p+Vector2.RIGHT.rotated(a)*(r*.3)
		stroke3(at(q0,3.),at(q1,3.),3.0,"d8b4ff",.32)

func jump_field(p,aim,t,hot):
	# 金色弹射台：亮底 + 双环 + 旋转箭头 + 起跳柱，靠近时整体提亮。
	var gold="ffd35e" if hot else "f0b83c"
	var pale="fff6cf"
	disk(p,54,"221a08",2.2,.6)
	disk(p,46,"3a2a0a",1.8,.55)
	ring(p,54.,gold,7.,.7+.2*sin(t*4.))
	ring(p,42.,pale,3.,.5)
	ring(p,30.,gold,3.,.4+.2*sin(t*5.+1.))
	for i in 4:
		var a=t*1.6+i*TAU/4.
		var q=p+Vector2.RIGHT.rotated(a)*47.
		push("x",at(q,6.),Vector3(15,3,7),pale,Vector3(0,-a,0),.8)
	for i in 3:
		var q=p-aim*(16.-i*14.)
		var up=8.+fposmod(t*54.+i*19.,44.)
		push("x",at(q,up),Vector3(34.-i*7.,4.,12.),pale,Vector3(0,atan2(aim.x,aim.y),0),.92)
	for i in 2:
		var side=aim.orthogonal()*(32.+i*16.)
		stroke3(at(p+side*.6,4.),at(p+side+aim*12.,4.),4.,gold,.5)
	if hot>0.0:
		push("d",at(p,60.),Vector3(26,120,26),gold,Vector3.ZERO,.22+ .1*sin(t*8.))
		ring(p,60.+4.*sin(t*6.),pale,3.,.5)

func kill_burst(p,r,progress,t,col,killer):
	var k=1.-progress
	var flare=sin(PI*minf(1.,progress*1.45))
	# 地面：焦痕 + 暖白环 + 角色色环，三层叠出「这里死了一个人」。
	disk(p,r*(.24+progress*.9),"2a1830",3.2,.85*k)
	ring(p,r*(.55+progress*.95),"fff3c8",12.,k)
	ring(p,r*(.34+progress*1.45),col,9.,.95*k)
	# 光柱：上细下粗的锥体 + 亮芯，读作「灵魂被抽走」而不是一根白棍。
	var h=40.+progress*320.
	push("d",at(p,h*.5),Vector3(46.+16.*k,h,46.+16.*k),"3a2740",Vector3.ZERO,.55*k)
	push("d",at(p,h*.5),Vector3(26.+12.*k,h,26.+12.*k),"fffbe8",Vector3.ZERO,.95*k)
	# 碎片：粗棱柱向上飞散，比碎屑更容易看见。
	for i in 10:
		var ang=i*TAU/10.+t*.55
		var q=p+Vector2.RIGHT.rotated(ang)*(28.+progress*r*1.1)
		push("i",at(q,9.+progress*(80.+i*6.)),Vector3(18,50,18),"fffdf3" if i%2 else col,Vector3(progress*4.5,ang,0),k)
	push("s",at(p,44.),Vector3.ONE*(34.*flare),"fff6cf",Vector3.ZERO,.5*flare)