extends RefCounted

const LENGTH = 180.0
const SIZE=Vector2(1600,1600)
const SPAWN=[Vector2(800,1460),Vector2(800,140),Vector2(535,1460),Vector2(1065,140),Vector2(1065,1460),Vector2(535,140)]
const WALLS=[
	Rect2(320,205,240,72),Rect2(1040,205,240,72),
	Rect2(320,1323,240,72),Rect2(1040,1323,240,72),
	Rect2(650,356,300,76),Rect2(650,1168,300,76),
	Rect2(290,545,76,220),Rect2(1234,545,76,220),
	Rect2(290,835,76,220),Rect2(1234,835,76,220),
	Rect2(504,627,164,74),Rect2(932,627,164,74),
	Rect2(504,899,164,74),Rect2(932,899,164,74),
	Rect2(124,765,166,70),Rect2(1310,765,166,70)]
const GRASS=[
	Rect2(345,288,200,108),Rect2(1055,288,200,108),
	Rect2(345,1204,200,108),Rect2(1055,1204,200,108),
	Rect2(670,450,260,100),Rect2(670,1050,260,100),
	Rect2(110,485,166,260),Rect2(1324,485,166,260),
	Rect2(110,855,166,260),Rect2(1324,855,166,260),
	Rect2(386,715,234,170),Rect2(980,715,234,170)]
# ── 场地机关：减速泥沼与弹射跳板 ──
# 位置写死成常量，房主模拟与客户端渲染读同一份数据，联机时不需要同步。
# 泥沼横在中路，谁想直接穿中路就得付出移速；跳板把踩上去的人抛到对面，可以越墙。
const SLOW_ZONES=[
	{"p":Vector2(800,800),"r":118.0},
	{"p":Vector2(586,800),"r":64.0},
	{"p":Vector2(1014,800),"r":64.0}]
const MUD_MULT=0.62
const JUMPS=[
	{"p":Vector2(800,330),"to":Vector2(800,1080)},
	{"p":Vector2(800,1300),"to":Vector2(800,500)},
	{"p":Vector2(400,700),"to":Vector2(1200,700)},
	{"p":Vector2(1200,900),"to":Vector2(400,900)}]
const JUMP_R=54.0
const JUMP_COOL=1.6
# 血包/护甲的刷新点：四个角 + 上下中路，避开墙体和机关。
const ITEM_SPOTS=[Vector2(400,400),Vector2(1200,400),Vector2(400,1200),Vector2(1200,1200),Vector2(800,470),Vector2(800,1130)]
const ITEM_R=32.0
const ITEM_LIFE=26.0
const ITEM_HEAL=0.3
const ITEM_ARMOR=0.22
const ITEM_ARMOR_CAP=0.45
# Alternating slots put the first two connected humans on opposing sides.
static func allied(i,j):
	return (i&1)==(j&1)

# 21 号傀儡会攻击施法者以外的场上其他玩家；普通单位仍按奇偶分队判断敌我。
func hostile(a,b):
	if a.id==b.id: return false
	if float(a.get("puppet",0.0))>0.0:
		return b.id!=int(a.get("puppet_by",-1))
	return not allied(a.id,b.id)

func score(id):
	var total=0
	for a in players:
		if allied(id,a.id): total+=a.k
	return total

func in_grass(pos):
	for g in GRASS:
		if g.has_point(pos): return true
	return false

# 落在泥沼里返回泥沼中心，否则返回 null，用来画脚下的泥浆。
func mud_at(pos):
	for z in SLOW_ZONES:
		if pos.distance_squared_to(z.p)<=z.r*z.r: return z.p
	return null

# 踩中的跳板索引，没踩到返回 -1。
func pad_at(pos):
	for i in JUMPS.size():
		if pos.distance_squared_to(JUMPS[i].p)<=JUMP_R*JUMP_R: return i
	return -1

var left := LENGTH
var players = []
var shots = []
var effects = []
var elapsed := 0.0

const R=preload("res://roster.gd")
var objects=[]
var serial=0
func dict_player(i,h=0):
	return {"id":i,"hero":h,"p":SPAWN[i],"aim":(SIZE/2-SPAWN[i]).normalized(),"hp":R.HP[h],"maxhp":R.HP[h],
		"cd":[0.0,0.0,0.0],"dead":0.0,"safe":1.5,"reveal":0.0,"hit":0.0,"energy":0.0,"mult":1.0,"speed":R.SPEED[h],
		"pose":0,"windup":0.0,"cast_aim":Vector2.DOWN,"roll":0.0,"freeze":0.0,"charge":0.0,"charge_len":0.0,"stealth":false,
		"shield":0.0,"slow":0.0,"dodge":0.0,"stun":0.0,"blind":0.0,"ult":0.0,"weaken":0.0,"hold":false,
		"moving":false,"move_dir":Vector2.ZERO,"charges":0,"extra":{},"info":"","action":0,"time":1.0,"seq":0,"hitseq":0,"ghost":0.0,
		"k":0,"d":0,"a":0,"damage":0,"bot":true,"walk":0.0,"mist":0.0,"bug":0.0,"lag":0.0,"buff":0.0,"form":0,"distance":-1.0,"paving":0.0,"drag":0.0,"locked":0.0,"lock_id":-1,"rooted":0.0,"alt":0.0,"puppet":0.0,"puppet_by":-1,"flat":0.0,"mud":1.0}

func clear_line(a,b):
	for w in WALLS:
		if blocked(w,a,b):
			return false
	return true

func hidden(p):
	for g in GRASS:
		if g.has_point(p.p) and p.reveal<=0:
			return true
	return false


func visible(a,b):
	if b.dead!=0: return false
	if b.get("stealth",false) and not allied(a.id,b.id): return false
	if b.locked>0 and a.id==b.lock_id: return true
	if allied(a.id,b.id) or (a.hero==5 and a.ult>0): return true
	var d=a.p.distance_to(b.p)
	return d<(165 if a.blind>0 or a.mist>0 else 600) and (d<96 or not hidden(b))

func target(a):
	var best=null
	for b in players:
		if hostile(a,b) and visible(a,b) and ((a.hero==5 and a.ult>0) or clear_line(a.p,b.p)) and (best==null or a.p.distance_to(b.p)<a.p.distance_to(best.p)):
			best=b
	return best

var nav=AStarGrid2D.new()
func route(a):
	if nav.is_dirty() or nav.region.size==Vector2i.ZERO:
		nav.region=Rect2i(0,0,51,51)
		nav.cell_size=Vector2(32,32)
		nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		nav.update()
		for x in 51:
			for y in 51:
				var pos=Vector2(x,y)*32
				for w in WALLS:
					if w.grow(24).has_point(pos):
						nav.set_point_solid(Vector2i(x,y))
						break
	if a.get("path_at",0.0)<=elapsed:
		var goal=Vector2(800,800)+Vector2(94,210)*Vector2.RIGHT.rotated(elapsed*0.51+a.id)
		var start=Vector2i((a.p/32).round())
		a.path=nav.get_point_path(start,Vector2i((goal/32).round()),true)
		a.path_at=elapsed+0.36
		a.cursor=0
	while a.cursor<a.path.size() and a.p.distance_to(a.path[a.cursor])<14: a.cursor+=1
	var point=a.path[a.cursor] if a.cursor<a.path.size() else SIZE/2
	return a.p.direction_to(point)

func bot_input(a):
	var b=target(a)
	if b==null:
		var move=route(a)
		return [move,move,0]
	var dist=a.p.distance_to(b.p)
	var dir=a.p.direction_to(b.p)
	var melee=a.hero in [0,4,7,9,10,12,14,16,17,19]
	var step=dir*clampf((dist-(56 if melee else 215))/65,-1,1)+dir.orthogonal()*sin(elapsed*2+a.id)*0.55
	var mask=7
	if a.hero==12 and a.energy<10 and a.buff<=0: mask=1
	if a.hero==9 and dist<125: mask=5
	if a.hero==10: mask=1 if a.stealth else (7 if dist<360 else 1)
	if a.hero==14 and dist>125: mask=6|1
	return [step,dir.rotated(sin(elapsed*4+a.id)*0.15),mask if dist<385 or not melee else 0]

func move_player(a,v):
	for offset in [Vector2(v.x,0),Vector2(0,v.y)]:
		var next=(a.p+offset).clamp(Vector2.ONE*22,SIZE-Vector2.ONE*22)
		var valid=true
		for w in WALLS:
			if w.grow(20).has_point(next):
				valid=false
		if valid:
			for o in objects:
				if o.type not in ["pillar","scrap","brick"] or o.ttl<=0 or allied(o.id,a.id): continue
				var w=Rect2(o.p-Vector2.ONE*43,Vector2.ONE*86)
				if w.has_point(next) and not w.has_point(a.p):
					valid=false
					break
		if valid and not barrier_blocks(a,a.p,next): a.p=next

func barrier_blocks(a,from,to):
	for o in objects:
		if o.type!="ice_box" or o.ttl<=0 or allied(a.id,o.id): continue
		var bounds=Rect2(o.p-Vector2.ONE*o.r,Vector2.ONE*o.r*2)
		if bounds.has_point(from):
			if not bounds.has_point(to): return true
		elif blocked(bounds,from,to): return true
	return false

func ranking():
	var order=players.duplicate()
	order.sort_custom(func(a,b):
		if a.k!=b.k: return a.k>b.k
		if a.d!=b.d: return a.d<b.d
		if a.damage!=b.damage: return a.damage>b.damage
		return a.id<b.id)
	return order

func blocked(w:Rect2,a:Vector2,b:Vector2):
	var d=b-a
	var low=0.0
	var high=1.0
	for axis in 2:
		if absf(d[axis])<0.00001:
			if a[axis]<w.position[axis] or a[axis]>w.end[axis]: return false
		else:
			var u=(w.position[axis]-a[axis])/d[axis]
			var v=(w.end[axis]-a[axis])/d[axis]
			low=maxf(low,minf(u,v))
			high=minf(high,maxf(u,v))
			if low>high: return false
	return true

func dash(a,v):
	var steps=maxi(1,ceili(v.length()/12))
	for i in steps: move_player(a,v/steps)

# 真正的击退：产生了实际位移后，才会打断已打满两段的 19 号三叉戟连锤。基类提供空实现，由 battle.gd 覆写。
func _tri_interrupt(_b):
	pass

func knock(b,v):
	var from=b.p
	dash(b,v)
	if b.hero==19 and b.ult>0 and int(b.extra.get("combo",0))>=2 and b.p.distance_to(from)>4.0:
		_tri_interrupt(b)

func near(pos,radius,a):
	var out=[]
	for b in players:
		if hostile(a,b) and b.dead<=0 and pos.distance_squared_to(b.p)<=radius*radius: out.append(b)
	return out

func heal(a,n):
	if a.dead<=0 and not a.ghost: a.hp=mini(a.maxhp,a.hp+roundi(n))

func fx(pos,radius,hero_id,time=0.3):
	if effects.size()<28: effects.append([pos,time,radius,hero_id,time])

func blast(pos,radius,hero_id):
	if effects.size()<48: effects.append([pos,.65,radius,hero_id,.65,"smoke"])

func shoot(a,dir,speed,dmg,range_px,kind="a",radius=28,pos=null):
	var s=[a.p if pos==null else pos,dir.normalized()*speed,a.id,1 if kind in ["e","ice","chicken","raid_rocket"] else (2 if kind in ["q","lantern","missile"] else 0),range_px/float(speed),dmg,kind,radius,{}]
	shots.append(s)
	return s

func obj(a,type,pos,ttl,radius):
	serial+=1
	var o={"id":a.id,"type":type,"p":pos,"ttl":ttl,"r":radius,"age":0.0,"uid":serial}
	objects.append(o)
	return o

func damage(a,b,n,kind="a"):
	return 0
