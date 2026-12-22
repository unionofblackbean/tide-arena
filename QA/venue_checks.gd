extends SceneTree
# 场地机关与道具的回归用例：跳板抛射、泥沼减速、血包回血、护甲加盾、道具超时消失。
const Battle=preload("res://battle.gd")
var g
var cmd=[]
var fails=0

func check(ok,label):
	if not ok:
		fails+=1
		print("FAIL ",label)
	else:
		print("ok   ",label)

func reset():
	g=Battle.new([0,3,4,5,6,7])
	cmd=[]
	for p in g.players:
		p.bot=false
		p.safe=0
		p.p=Vector2(800,1200)
		cmd.append([Vector2.ZERO,Vector2.ZERO,0])

func run(n):
	for i in n: g.tick(1./60.,cmd)

func _initialize():
	# ── 跳板：踩上去被抛到落点，途中离地，落地后高度归零 ──
	reset()
	var a=g.players[0]
	var pad=Battle.JUMPS[0]
	a.p=pad.p
	g.tick(1./60.,cmd)
	check(a.extra.has("_jump"),"踩跳板进入弹射状态")
	var peak=0.0
	for i in 90:
		g.tick(1./60.,cmd)
		peak=maxf(peak,a.alt)
		if not a.extra.has("_jump"): break
	check(peak>60.0,"弹射途中离地（峰值 %.1f）"%peak)
	check(a.p.distance_to(pad.to)<16.0,"落在跳板指定落点（当前 %s）"%a.p)
	check(a.alt<1.0,"落地后高度归零")

	# ── 泥沼：中路移速打折，只影响位移不改角色数值 ──
	reset()
	a=g.players[0]
	a.p=Battle.SLOW_ZONES[0].p
	var walk=[Vector2.RIGHT,Vector2.RIGHT,0]
	cmd[0]=walk
	g.tick(1./60.,cmd)
	var muddy=a.mud
	a.p=Vector2(200,200)
	cmd[0]=walk
	g.tick(1./60.,cmd)
	var clear=a.mud
	check(muddy<clear-0.3,"泥沼移速低于空地（%.2f vs %.2f）"%[muddy,clear])
	check(is_equal_approx(clear,1.0),"空地移速不受影响")
	check(a.speed==Battle.R.SPEED[0],"角色基础速度未被任何机关改写")

	# ── 血包：回血并进入 inventory 存档（items 清空） ──
	reset()
	a=g.players[0]
	var before=a.maxhp-400
	a.hp=before
	g.items.clear()
	g.items.append({"kind":"hp","p":a.p,"ttl":20.0,"age":0.0})
	g.tick(1./60.,cmd)
	var expect=mini(a.maxhp,before+roundi(a.maxhp*Battle.ITEM_HEAL))
	check(a.hp==expect,"血包按比例回血（hp %d → %d，期望 %d）"%[before,a.hp,expect])
	check(g.items.is_empty(),"拾取后血包从场地移除")

	# ── 护甲：加护盾，且有上限 ──
	reset()
	a=g.players[0]
	a.shield=0
	for i in 4:
		g.items.clear()
		g.items.append({"kind":"armor","p":a.p,"ttl":20.0,"age":0.0})
		g.tick(1./60.,cmd)
	check(a.shield==roundi(a.maxhp*Battle.ITEM_ARMOR_CAP),"护甲叠加到上限后不再增加（%d）"%a.shield)

	# ── 血满时不浪费血包 ──
	reset()
	a=g.players[0]
	a.hp=a.maxhp
	g.items.clear()
	g.items.append({"kind":"hp","p":a.p,"ttl":20.0,"age":0.0})
	g.tick(1./60.,cmd)
	check(g.items.size()==1,"满血时血包留在原地")

	# ── 超时消失 ──
	g.items[0].ttl=0.01
	g.tick(1./60.,cmd)
	check(g.items.is_empty(),"道具超时后消失")

	# ── 定时刷新：到点自动补一对血包/护甲，且不与已存在的重叠 ──
	reset()
	g.items.clear()
	g.item_clock=0.02
	g.tick(1./60.,cmd)
	g.tick(1./60.,cmd)
	check(g.items.size()==2,"到点刷新出一对道具")
	var kinds=[]
	for it in g.items: kinds.append(it.kind)
	kinds.sort()
	check(kinds==["armor","hp"],"刷新的是一份血包 + 一份护甲")
	check(g.items[0].p.distance_to(g.items[1].p)>Battle.ITEM_R*1.5,"两个道具不在同一处")

	# ── 道具随快照下发，客户端按 id<0 识别 ──
	reset()
	g.items.clear()
	g.items.append({"kind":"hp","p":Vector2(600,600),"ttl":12.0,"age":0.0})
	var scenery=g.snapshot(0)[4]
	var found=false
	for s in scenery:
		if s[1]=="hp" and s[0]==-1: found=true
	check(found,"血包进快照且用 id -1 标记")

	print("venue CHECKS %d FAILS %d"%[10,fails])
	quit(1 if fails>0 else 0)
