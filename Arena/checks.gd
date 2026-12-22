extends SceneTree
const Battle=preload("res://battle.gd")
var regressions=0
var failures=0
func _initialize():
	for h in Battle.R.DATA.size():
		for i in 3:
			var battle=Battle.new([h,3,3,3])
			var actor=battle.players[0]
			actor.energy=100
			# 12 号（亚）的大招按设计文档只能在小技能（青龙魔王护）开启期间释放，先开小技能再检查大招。
			if h==12 and i==2: battle.cast(actor,1)
			if h==15:
				actor.charges=1
				if i==1:
					actor.safe=0
					battle.damage(battle.players[1],actor,2000)
					assert(actor.ghost>0)
					continue
			if h==20 and i==2: actor.extra.charges=30
			assert(battle.cast(actor,i),str([h,i]))
			for j in 40: battle.tick(1.0/60,[])
	print(Battle.R.DATA.size()*3," ability checks passed")
	var g=Battle.new()
	assert(g.players.size()==6)
	var a=g.players[0]
	var mate=g.players[2]
	mate.safe=0
	mate.p=Vector2(400,320)
	assert(g.visible(a,mate) and g.hidden(mate))
	assert(g.damage(a,mate,999)==0)
	assert(not g.near(mate.p,200,a).has(mate))
	assert(g.snapshot(0)[1][2].has("p"))
	for p in g.players: assert((p.p.y>800)==(p.id%2==0) or p==mate)
	var b=g.players[1]
	a.p=Vector2(400,160)
	b.p=Vector2(400,320)
	b.reveal=1
	assert(g.visible(a,b))
	assert(g.snapshot(0)[1][1].p==b.p)
	assert(not g.clear_line(a.p,b.p))
	assert(g.target(a)!=b)
	b.reveal=0
	assert(not g.visible(a,b))
	assert(not g.snapshot(0)[1][1].has("p"))
	g.move_player(a,Vector2(0,30))
	assert(a.p.y==160)
	a.p=Vector2(400,480)
	b.reveal=0
	assert(not g.visible(a,b))
	a.p=Vector2(400,410)
	assert(g.visible(a,b))
	g.cast(b,0)
	assert(not g.hidden(b))
	a.safe=0
	g.damage(b,a,2000)
	assert(a.dead==3 and b.k==1 and g.score(1)==1 and g.score(0)==0)
	for i in 181: g.tick(1.0/60,[])
	assert(a.p.y>1300 and a.dead==0 and a.hp==a.maxhp and a.safe>0)
	for i in 10800: g.tick(1.0/60,[])
	assert(g.left==0)
	combat_checks()
	print("COMBAT ",regressions," checks, ",failures," failures")
	if failures==0: print("PASS ",g.ranking().map(func(p): return [p.id,p.k,p.d,p.damage]))
	quit(int(failures>0))

func expect(ok,label):
	regressions+=1
	if not ok:
		failures+=1
		push_error(label)

func scenario(hero):
	var g=Battle.new([hero,3,3,3,3,3])
	for b in g.players:
		b.bot=false
		b.safe=0.
		if b.id>=2: b.dead=95.
	g.players[0].p=Vector2(800,800)
	g.players[0].aim=Vector2.RIGHT
	g.players[0].energy=100.
	g.players[1].p=Vector2(1000,800)
	g.players[1].hp=3000
	g.players[1].maxhp=3000
	return g

func step(g,seconds,mask=0):
	var inputs=[]
	for i in 6: inputs.append([Vector2.ZERO,Vector2.ZERO,0])
	inputs[0]=[Vector2.ZERO,g.players[0].aim,mask]
	for i in ceili(seconds*60.): g.tick(1./60.,inputs)

func combat_checks():
	var g=scenario(0)
	var a=g.players[0]
	for n in [2,3]:
		while g._owned(a,"egg").size()<n: g.cast(a,1)
		step(g,.12)
		var eggs=g._owned(a,"egg")
		var chord=eggs[0].p.distance_to(eggs[1].p)
		if n==2: expect(is_equal_approx(chord,124.),"Egg pair stays opposite")
		else: expect(is_equal_approx(chord,eggs[1].p.distance_to(eggs[2].p)),"Three eggs form an equilateral triangle")

	g=scenario(1)
	a=g.players[0]
	var b=g.players[1]
	step(g,.16,1)
	expect(g.shots.size()==1 and g.shots[0][6]=="basketball","Kochman throws a basketball at range")
	g.shots.clear()
	a.cd[0]=0.
	b.p=a.p+Vector2.RIGHT*76.
	step(g,.04,1)
	expect(b.hp==3000 and g.shots.is_empty(),"Close elbow waits for contact")
	step(g,.12)
	expect(b.hp<3000 and g.shots.is_empty(),"Close elbow deals melee damage")
	b.hp=3000
	b.p=a.p+Vector2.RIGHT*280.
	expect(g.cast(a,1),"Rocket raid casts")
	a.aim=Vector2.UP
	step(g,1.3)
	expect(b.hp<2850 and g.effects.any(func(f): return f.size()>5 and f[5]=="smoke"),"Raid fixed to cast direction, damages and smokes")
	g.shots.clear()
	g.cast(a,2)
	step(g,.04)
	expect(g.shots.any(func(s): return s[6]=="missile" and s[8].guide==b.id),"Aircraft automatically locks a ground target")
	var hp=b.hp
	b.p+=Vector2(24,95)
	step(g,.68)
	expect(b.hp<hp,"Moving lock target gets hit")
	step(g,.08)
	expect(g.shots.any(func(s): return s[6]=="missile"),"Aircraft launches again in 0.72 seconds")

	g=scenario(2)
	a=g.players[0]
	b=g.players[1]
	g.cast(a,2)
	step(g,4.1)
	expect(a.maxhp==1100 and b.hp<2500,"Zero Frame has higher health and ultimate damage")

	g=scenario(5)
	a=g.players[0]
	b=g.players[1]
	g.cast(a,1)
	var cube=g._owned(a,"cube").front()
	b.p=cube.p
	step(g,.7)
	expect(b.hp==3000,"White cube remains on the ground during fuse")
	step(g,.6)
	expect(b.hp<3000 and g._owned(a,"cube").is_empty(),"White cube detonates after 1.25 seconds")

	g=scenario(6)
	a=g.players[0]
	step(g,.03,2)
	a.aim=Vector2.DOWN
	step(g,.7)
	step(g,.03,2)
	expect(g._owned(a,"cat").size()==2,"Stored casts allow two live cats")
	g.cast(a,2)
	var cats=g._owned(a,"tiger")
	step(g,1.)
	expect(cats.size()==2 and cats[0].uid!=cats[1].uid and cats[0].p.distance_to(cats[1].p)>25.,"Recall keeps two independent companions")
	step(g,3.3)
	expect(a.charges==2,"Cat charges are restored every five seconds")

	g=scenario(7)
	a=g.players[0]
	var start=a.p
	g.cast(a,1)
	expect(a.p==start and a.roll>0.,"Roll begins without teleport")
	step(g,.2)
	expect(a.p.distance_to(start)>45. and a.roll>0.,"Roll advances over time")
	step(g,.25)
	expect(a.roll==0. and absf(a.p.distance_to(start)-116.)<.05,"Roll finishes at intended distance")
	a.aim=Vector2.RIGHT
	g.cast(a,2)
	step(g,.5)
	expect(g._owned(a,"ring").size()==1 and g._owned(a,"ring").front().p.distance_to(a.p)>100.,"Thrown collar persists on the ground")

	g=scenario(8)
	a=g.players[0]
	b=g.players[1]
	expect(g.cast(a,1) and a.extra.power==3,"Overload starts with three powered shots")
	for n in [2,1,0]:
		var hp_before=b.hp
		expect(g.cast(a,0) and is_equal_approx(a.charge,.23),"Powered beam charges faster")
		step(g,.25)
		expect(a.extra.power==n and b.hp<hp_before,"Beam expends a charge on each shot")
	expect(g.cast(a,0) and is_equal_approx(a.charge,.45),"Fourth shot uses normal charge duration")
	step(g,.5)
	g.cast(a,2)
	var box=g._owned(a,"ice_box").front()
	b.p=box.p
	g.move_player(b,Vector2(300,0))
	expect(b.p==box.p,"Box prevents enemy exit")
	b.p=box.p+Vector2(188,0)
	var outside=b.p
	g.move_player(b,Vector2(-300,0))
	expect(b.p==outside,"Box prevents enemy entry")
	b.p=box.p
	a.aim=Vector2.UP
	var before=b.hp
	g.cast(a,0)
	step(g,.5)
	expect(b.hp<before,"Beam locks inside the box without aiming at target")

	g=scenario(10)
	a=g.players[0]
	b=g.players[1]
	g.cast(a,2)
	expect(a.stealth and not g.visible(b,a),"Ambush hides the caster")
	g.cast(a,0)
	expect(not a.stealth and b.hp<2500,"Ambush breaks stealth and damages the target")
	b.hp=3000
	b.p=a.p+Vector2.RIGHT*265.
	g.cast(a,1)
	step(g,.2)
	expect(b.hp==3000 and g.shots[0][6]=="chicken","Chicken shows during flight")
	step(g,.25)
	expect(b.hp<3000 and g.effects.any(func(f): return f.size()>5 and f[5]=="smoke"),"Chicken bursts on landing")

	g=scenario(11)
	a=g.players[0]
	b=g.players[1]
	g.cast(a,2)
	var field=g._owned(a,"rain").front()
	expect(field.p==b.p and is_equal_approx(b.bug,2.4),"Java addresses the target's ground position")
	step(g,.4)
	expect(b.hp<3000,"Java's field damages an enemy within the walls")

	g=scenario(12)
	a=g.players[0]
	a.energy=15.
	# 设计文档：大招只有在小技能（青龙魔王护）期间才能释放，没开小技能时必须被拒绝。
	expect(not g.cast(a,2),"Dual dragons are locked before the E stance")
	a.energy=15.
	g.cast(a,1)
	a.energy=maxf(a.energy,15.)
	expect(g.cast(a,2) and a.ult>0. and a.buff>0.,"Dual dragons open while the E stance is active")

	g=scenario(14)
	a=g.players[0]
	b=g.players[1]
	a.p=Vector2(266,600)
	a.move_dir=Vector2.RIGHT
	b.p=Vector2(540,600)
	g.cast(a,1)
	expect(a.p.x>390. and g.shots[0][6]=="ice","Moving E passes a wall and shoots an ice crystal")
	g.shots.clear()
	g.cast(a,2)
	step(g,.22)
	expect(b.freeze>.9 and b.stun>.9 and b.hp<2700,"Lantern impact holds enemy inside ice")
