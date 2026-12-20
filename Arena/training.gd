extends "res://battle.gd"
# 独立训练场：单人本地、无对局计时与结算，木桩不主动攻击。
# 沿用真实普攻/E/Q、伤害、充能与召唤物链路，靶子席位取奇数以复用既有敌我判定。

const HOME=Vector2(820,1470)
const POST_AT=Vector2(700,1370)
const MOVERS=[Vector2(1040,1440),Vector2(560,1470)]
const POST_HP=2400
const REGEN_DELAY=0.9
const REGEN_RATE=1500.0

var floats=[]
var total=0
var hits=0
var broken=0
var moving=true
var hero_id=0
var clock_t=0.0

func setup(h):
	hero_id=h
	players.clear()
	objects.clear()
	shots.clear()
	effects.clear()
	floats.clear()
	contrib=[{},{},{},{},{},{}]
	ghost_contrib.clear()
	left=9999.0
	elapsed=0.0
	total=0
	hits=0
	broken=0
	moving=true
	clock_t=0.0
	for i in 6:
		var a=dict_player(i,8)
		a.bot=false
		a.safe=0.0
		a.distance=-1.0
		init_hero(a)
		players.append(a)
	# 玩家席位 0，木桩与移动靶占用 1/3/5，与 allied() 的奇偶分队一致。
	var me=players[0]
	me.hero=h
	me.maxhp=R.HP[h]
	me.hp=R.HP[h]
	me.speed=R.SPEED[h]
	me.p=HOME
	me.aim=Vector2.UP
	init_hero(me)
	_plank(players[1],POST_AT,1)
	_plank(players[3],MOVERS[0],2)
	_plank(players[5],MOVERS[1],2)
	# 2/4 席保留但停用，避免空座位显示成真实玩家或干扰判定。
	for i in [2,4]:
		var spare=players[i]
		spare.parked=true
		spare.dead=9999.0
		spare.hp=0
	for i in 3: me.cd[i]=0.0

func _plank(a,pos,kind):
	a.hero=8
	a.dummy=true
	a.kind=kind
	a.anchor=pos
	a.p=pos
	a.aim=Vector2.DOWN
	a.maxhp=POST_HP
	a.hp=POST_HP
	a.shield=0.0
	a.bot=false
	a.safe=0.0
	a.regen=0.0
	a.taken=0.0
	a.dead=0.0

func visible(a,b):
	if b.get("dummy",false): return b.dead==0
	return super.visible(a,b)

func hidden(p):
	if p.get("dummy",false): return false
	return super.hidden(p)

func damage(a,b,n,kind="a"):
	var dealt=super.damage(a,b,n,kind)
	if dealt>0 and b.get("dummy",false):
		total+=dealt
		hits+=1
		b.regen=0.0
		b.taken+=dealt
		floats.append([b.p+Vector2(randf_range(-20,20),-190),dealt,0.0,kind])
	return dealt

func eliminate(a,b):
	if not b.get("dummy",false): return super.eliminate(a,b)
	# 木桩被打空只记录一次破防并立即恢复，不计入真实击杀数据。
	b.hp=b.maxhp
	b.dead=0.0
	b.shield=0.0
	broken+=1
	floats.append([b.p+Vector2(0,-240),0,0.0,"break"])
	fx(b.p,70,b.hero,0.35)

func tick(dt,inputs):
	left=9999.0
	clock_t+=dt
	for b in players:
		if not b.get("dummy",false): continue
		if b.kind==2 and moving:
			var turn=clock_t*1.15+b.id
			var next=(b.anchor+Vector2(cos(turn)*86,sin(turn*0.8)*44)).clamp(Vector2.ONE*24,SIZE-Vector2.ONE*24)
			if b.stun<=0. and not barrier_blocks(b,b.p,next): b.p=next
		if b.hp<b.maxhp:
			b.regen+=dt
			if b.regen>=REGEN_DELAY: b.hp=mini(b.maxhp,b.hp+roundi(REGEN_RATE*dt))
	super.tick(dt,inputs)
	left=9999.0
	for j in range(floats.size()-1,-1,-1):
		floats[j][2]+=dt
		if floats[j][2]>1.1: floats.remove_at(j)

func ready_skills():
	var a=players[0]
	a.cd=[0.0,0.0,0.0]
	a.energy=100.0
	a.charges=maxi(a.charges,[0,3,3,0,0,0,3,0,3,0,0,0,0,20,0,3,0,3,3,0,0][a.hero])
	a.ult=0.0
	a.stealth=false
	a.charge=0.0
	a.windup=0.0
	a.roll=0.0
	a.freeze=0.0
	if a.hero==8: a.extra.power=0
	for o in objects:
		if o.id==a.id and o.type in ["ice_box","rain"]: o.ttl=0.
	a.weaken=0.0
	a.slow=0.0
	a.stun=0.0
	a.blind=0.0
	a.mist=0.0
	a.bug=0.0
	a.lag=0.0
	a.rooted=0.0
	a.drag=0.0
	a.info=""
	if a.hero==12: a.energy=25.0

func reset():
	objects.clear()
	shots.clear()
	effects.clear()
	floats.clear()
	contrib=[{},{},{},{},{},{}]
	ghost_contrib.clear()
	total=0
	hits=0
	broken=0
	for b in players:
		if b.get("parked",false): continue
		b.hit=0.0
		b.safe=0.0
		b.shield=0.0
		b.aim=Vector2.DOWN
		b.puppet=0.0
		b.puppet_by=-1
		b.flat=0.0
		for key in ["_puppet","_puppet_by","_flat","_fly","_fly_t0","_fly_h"]: b.extra.erase(key)
		if b.get("dummy",false):
			b.hp=b.maxhp
			b.dead=0.0
			b.p=b.anchor
			b.regen=0.0
			b.taken=0.0
		else:
			init_hero(b)
			b.charge=0.0
			b.windup=0.0
			b.roll=0.0
			b.ult=0.0
			b.stealth=false
			b.hp=b.maxhp
			b.dead=0.0
			b.p=HOME
			b.aim=Vector2.UP
			for i in 3: b.cd[i]=0.0

func swap(h):
	setup(h)

func toggle_movers():
	moving=not moving
	for b in players:
		if b.get("dummy",false) and b.kind==2:
			if not moving: b.p=b.anchor
