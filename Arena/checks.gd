extends SceneTree
const Battle=preload("res://battle.gd")
func _initialize():
	for h in Battle.R.DATA.size():
		for i in 3:
			var battle=Battle.new([h,3,3,3])
			var actor=battle.players[0]
			actor.energy=100
			if h==15:
				actor.charges=1
				if i==1:
					actor.safe=0
					battle.damage(battle.players[1],actor,2000)
					assert(actor.ghost>0)
					continue
			if h==12 and i==2: assert(battle.cast(actor,1))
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
	g.damage(b,a,1400)
	assert(a.dead==3 and b.k==1 and g.score(1)==1 and g.score(0)==0)
	for i in 181: g.tick(1.0/60,[])
	assert(a.p.y>1300 and a.dead==0 and a.hp==a.maxhp and a.safe>0)
	for i in 10800: g.tick(1.0/60,[])
	assert(g.left==0)
	print("PASS ",g.ranking().map(func(p): return [p.id,p.k,p.d,p.damage]))
	quit()
