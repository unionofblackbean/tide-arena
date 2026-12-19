extends SceneTree
const Battle=preload("res://battle.gd")
var g
var a
var b
var cmd=[]
func reset():
	g=Battle.new([17,18,1,2,5,8])
	cmd=[]
	for p in g.players:
		p.bot=false
		p.safe=0
		cmd.append([Vector2.ZERO,Vector2.ZERO,0])
	a=g.players[0]
	b=g.players[1]
	a.p=Vector2(800,700)
	b.p=Vector2(800,895)
	a.aim=Vector2.DOWN
	b.aim=Vector2.UP
	b.distance=195

func run(n):
	for i in n: g.tick(1./60.,cmd)
func _initialize():
	reset()
	g.cast(a,1)
	g.cast(b,0)
	run(25)
	assert(a.hp==a.maxhp and b.hp==b.maxhp-roundi(84*float(Battle.R.POWER[17]))*3)
	var s=g.shoot(b,Vector2.DOWN,500,50,300,"a",29,a.p-Vector2(0,50))
	run(5)
	assert(a.hp==a.maxhp-roundi(50*float(Battle.R.POWER[18])))
	print("PASS frontal reflection, rear vulnerability")
	reset()
	g.cast(a,2)
	g.damage(b,a,100)
	assert(a.hp==a.maxhp-roundi(100*float(Battle.R.POWER[18])*.74))
	b.p=a.p+Vector2(0,106)
	var pk=float(Battle.R.POWER[17])
	for j in 3:
		assert(g.cast(a,0) and a.form==j)
		run(23)
	assert(b.hp==b.maxhp-roundi(84*1.3*pk)-roundi(97*1.3*pk)-roundi(162*1.3*pk) and a.mult>1.2)
	reset()
	g.cast(b,1)
	run(23)
	var pk18=float(Battle.R.POWER[18])
	assert(a.rooted>0 and a.locked>0 and a.hp==a.maxhp-roundi(255*pk18))
	g.cast(b,0)
	run(13)
	assert(g._owned(b,"pillar").size()==1 and a.hp==a.maxhp-roundi(255*pk18)-roundi(84*1.15*pk18)*3-roundi(68*1.15*pk18))
	assert(b.charges==2 and b.energy>20)
	print("PASS combo, buff, blueprint, triple impact and pillar")
	reset()
	var o=g.build(b,"scrap",a.p+Vector2(0,90))
	g.dash(a,Vector2(0,100))
	assert(a.p.y<750)
	g.dash(b,Vector2(0,-150))
	assert(is_equal_approx(b.p.y,745))
	b.p.y=895
	g.shoot(a,Vector2.DOWN,740,220,400)
	run(3)
	assert(o.ttl==0 and b.energy==4)
	reset()
	b.aim=Vector2.RIGHT
	for j in 3:
		g.cast(b,0)
		run(30)
	assert(g._owned(b,"scrap").size()==6)
	print("PASS cover, demolition charge, scrap limit")
	reset()
	b.energy=100
	b.charges=0
	g.cast(b,2)
	assert(b.charges==3 and b.energy==0)
	var waves=0
	for i in 358:
		run(1)
		var site=g._owned(b,"site")
		if site.size(): waves=site[0].wave
	assert(waves==12 and g._owned(b,"giant").size()==1)
	assert(g._owned(b,"brick").is_empty() and b.energy==0)
	run(745)
	assert(g._owned(b,"giant").is_empty() and b.energy==0)
	print("PASS 12 waves, assembly, timeout, no self recharge")
	quit()
