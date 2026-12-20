extends SceneTree
# v0.1.9 21 号「黑心腐竹脏小豆」逻辑回归：选人全名/简称、画饼、15 秒傀儡鞭与 10 秒自动控制、大运击飞/压扁、快照绘制字段。
const Battle=preload("res://battle.gd")
const R=preload("res://roster.gd")
var checks=0
var fails=0

func ok(c,m):
	checks+=1
	if c: print("PASS ",m)
	else:
		fails+=1
		print("FAIL ",m)

func make(heroes=[21,3,3,3,3,3]):
	var g=Battle.new(heroes)
	for p in g.players:
		p.bot=false
		p.safe=0.0
		p.reveal=2.0
		p.cd=[0.0,0.0,0.0]
		p.energy=100.0
	return g

func step(g,n,inputs=null):
	var cmd=inputs
	if cmd==null:
		cmd=[]
		for i in 6: cmd.append([Vector2.ZERO,Vector2.ZERO,0])
	for j in n: g.tick(1.0/60.0,cmd)

func place(a,b,gap=200.0):
	a.p=Vector2(760,820)
	a.aim=Vector2.RIGHT
	b.p=a.p+Vector2.RIGHT*gap
	b.aim=Vector2.LEFT

func _initialize():
	# 名称与数据表
	ok(R.DATA.size()==22 and R.HP.size()==22 and R.SPEED.size()==22 and R.TINT.size()==22 and R.DESIGNERS.size()==22,"roster 已扩展到 22 人且各表等长")
	ok(R.full_name(21)=="黑心腐竹脏小豆" and R.DATA[21][0]=="脏小豆","选人全名为黑心腐竹脏小豆，局内/简称为脏小豆")
	ok(R.DESIGNERS[21]=="zxdnb" and R.DESIGNERS[16]=="阿唐awa","21 号脏小豆设计者为 zxdnb，16 号仍为阿唐awa")
	ok(R.DATA[21][2]=="画饼" and R.DATA[21][4]=="傀儡鞭" and R.DATA[21][6]=="大运冲撞","三个技能名与设定一致")

	# 平 A 画饼：沿瞄准方向扔出 pancake 投射物并造成伤害
	var g=make()
	var a=g.players[0]; var b=g.players[1]
	place(a,b,240.0)
	var hp0=b.hp
	ok(g.cast(a,0),"画饼可释放")
	ok(g.shots.size()==1 and g.shots[0][6]=="pancake" and g.shots[0][1].normalized().dot(a.aim)>.99,"画饼生成 pancake 子弹并沿瞄准方向飞行")
	ok(absf(float(g.shots[0][7])-62.0)<0.01,"画饼投射物半径扩大为原来的两倍 (r=%.0f)"%float(g.shots[0][7]))
	var saw_hit_fx=false
	for j in 30:
		g.tick(1.0/60.0,[[Vector2.ZERO,Vector2.ZERO,0],[Vector2.ZERO,Vector2.ZERO,0],[Vector2.ZERO,Vector2.ZERO,0],[Vector2.ZERO,Vector2.ZERO,0],[Vector2.ZERO,Vector2.ZERO,0],[Vector2.ZERO,Vector2.ZERO,0]])
		if g.effects.any(func(f):return f.size()>3 and f[3]==21 and f[2]==60): saw_hit_fx=true
	ok(b.hp<hp0,"画饼命中目标造成伤害 hp=%d→%d"%[hp0,b.hp])
	ok(saw_hit_fx,"画饼命中产生 21 号命中特效")

	# E 傀儡鞭：15 秒冷却；命中扣血并成为 10 秒自动傀儡，到时恢复控制
	g=make(); a=g.players[0]; b=g.players[1]
	place(a,b,190.0)
	var mate=g.players[2]; mate.p=a.p+Vector2(-120,20)
	var other=g.players[3]; other.p=b.p+Vector2(300,0)
	other.bot=false; other.safe=0.0
	hp0=b.hp
	ok(g.cast(a,1),"傀儡鞭可释放")
	ok(absf(a.cd[1]-15.0)<.001,"傀儡鞭冷却为 15 秒 (%.2f)"%a.cd[1])
	ok(b.hp<hp0,"傀儡鞭命中扣血 hp=%d→%d"%[hp0,b.hp])
	ok(b.puppet_by==0 and b.puppet>9.5,"命中目标成为施法者 0 的傀儡 (puppet=%.2f by=%d)"%[b.puppet,b.puppet_by])
	ok(mate.puppet<=0.0 and other.puppet<=0.0,"只把鞭击命中的目标变为傀儡")
	var snap=g.snapshot(0)
	var row=snap[1][1]
	ok(row.has("puppet") and row.has("puppet_by") and row.has("flat") and row["puppet"]>9.5 and row["puppet_by"]==0,"玩家快照携带傀儡与压扁绘制字段")
	# 给被控玩家输入向左，验证被覆盖为自动控制并攻击其他玩家
	var cmd=[]
	for i in 6: cmd.append([Vector2.ZERO,Vector2.ZERO,0])
	cmd[1]=[Vector2.LEFT,Vector2.LEFT,0]
	var bstart=b.p
	var other_hp=other.hp
	for j in 150: g.tick(1.0/60.0,cmd)
	ok(b.p.x>bstart.x+20.0,"傀儡忽略原玩家输入并自动靠近其他玩家 (%.1f→%.1f)"%[bstart.x,b.p.x])
	ok(other.hp<other_hp,"傀儡由游戏自动控制并攻击场上其他玩家")
	ok(b.puppet>0.0 and b.puppet_by==0,"傀儡状态持续期间仍归属施法者")
	# 跳过剩余傀儡时间，确认 10 秒到期恢复
	step(g,480)
	ok(b.puppet<=0.0 and b.puppet_by==-1,"约 10 秒后傀儡状态解除并恢复正常控制")
	var restore_p=b.p
	for j in 18: g.tick(1.0/60.0,cmd)
	ok(b.p.x<restore_p.x-12.0,"傀儡到期后重新听从玩家原始输入")
	step(g,270)
	ok(a.cd[1]<=0.0,"15 秒后傀儡鞭冷却结束 (cd=%.2f)"%a.cd[1])

	# E 空挥与友方不进入傀儡
	g=make(); a=g.players[0]; b=g.players[1]
	a.p=Vector2(760,820); b.p=a.p+Vector2.RIGHT*190.; a.aim=Vector2.LEFT; b.safe=0.
	g.cast(a,1)
	ok(b.puppet<=0.0 and b.puppet_by==-1 and absf(a.cd[1]-15.0)<.001,"傀儡鞭挥空不命中但进入 15 秒冷却")
	ok(b.hp==b.maxhp,"挥空不造成伤害")

	# Q 大运：冲撞造成伤害、击飞或压扁概率分支，结束后车辆收回
	var saw_launch=false
	var saw_flat=false
	var saw_alt=false
	var saw_fly_eff=false
	var saw_flat_eff=false
	for seed_i in range(1,25):
		g=make()
		a=g.players[0]; b=g.players[1]
		a.p=Vector2(650,820); a.aim=Vector2.RIGHT
		b.p=Vector2(980,820); b.aim=Vector2.LEFT
		b.safe=0.; b.hp=b.maxhp
		for i in [2,3,4,5]: g.players[i].p=Vector2(1300,1100+i*20); g.players[i].dead=99.
		g.rng.seed=seed_i
		var ok_cast=g.cast(a,2)
		if seed_i==1:
			ok(ok_cast and a.ult>0.0 and absf(a.cd[2]-24.0)<.001,"大运可释放并进入冷却")
			ok(g.objects.any(func(o):return o.type=="truck" and o.id==0),"大运释放生成 truck 车辆对象")
		var bhp0=b.hp
		var launched=false
		var flattened=false
		var moved=false
		var bp0=b.p
		var max_alt=0.0
		var truck_seen=false
		var saw_any_eff=false
		var eff_fly=false
		var eff_flat=false
		var qcmd=[]
		for qi in 6: qcmd.append([Vector2.ZERO,Vector2.ZERO,0])
		for j in 180:
			g.tick(1.0/60.0,qcmd)
			if g.objects.any(func(o):return o.type=="truck" and o.id==0): truck_seen=true
			if b.hp<bhp0 and not launched and not flattened:
				if b.extra.has("_fly"): launched=true
				if b.extra.has("_flat"): flattened=true
			max_alt=maxf(max_alt,b.alt)
			if b.flat>0.0: flattened=true
			if b.p.distance_to(bp0)>4.0: moved=true
			if g.effects.any(func(f):return f.size()>5 and f[5] in ["launch","flatten"]): saw_any_eff=true
			if g.effects.any(func(f):return f.size()>5 and f[5]=="launch"): eff_fly=true
			if g.effects.any(func(f):return f.size()>5 and f[5]=="flatten"): eff_flat=true
			if a.ult<=0.0 and not truck_seen: break
		if seed_i==1:
			ok(b.hp<bhp0,"大运冲撞命中并造成伤害 hp=%d→%d"%[bhp0,b.hp])
			ok(a.p.distance_to(Vector2(650,820))>120.0,"大运沿瞄准方向实际乘车位移 %.1f"%a.p.distance_to(Vector2(650,820)))
			ok(launched or flattened,"大运命中触发击飞或压扁分支")
			ok(saw_any_eff,"大运产生可辨认的 launch/flatten 效果")
			step(g,80)
			ok(a.ult<=0.0 and g.objects.all(func(o):return o.type!="truck"),"大运结束后车辆对象收回")
		if launched:
			saw_launch=true
			if max_alt>44.0: saw_alt=true
			if moved: pass
			if eff_fly: saw_fly_eff=true
		if flattened:
			saw_flat=true
			if eff_flat: saw_flat_eff=true
		if saw_launch and saw_flat: break
	ok(saw_launch and saw_flat,"多组随机种子覆盖大运的击飞与压扁两种结果")
	ok(saw_alt,"击飞分支产生明显离地高度 alt>44")
	ok(saw_fly_eff and saw_flat_eff,"击飞与压扁效果均写入 effects 供画面绘制")

	# Q 大运跟随移动输入转向：先向下、再向左，车头与位移方向同步改变。
	g=make(); a=g.players[0]; b=g.players[1]
	for p in g.players: p.p=Vector2(1400,1400)
	a.p=Vector2(800,760); a.aim=Vector2.RIGHT
	ok(g.cast(a,2),"大运转向用例可释放")
	var steer_cmd=[]
	for i in 6: steer_cmd.append([Vector2.ZERO,Vector2.ZERO,0])
	steer_cmd[0]=[Vector2.DOWN,Vector2.DOWN,0]
	for j in 24: g.tick(1.0/60.0,steer_cmd)
	var truck_dir=Vector2.ZERO
	for o in g.objects:
		if o.type=="truck" and o.id==0: truck_dir=o.get("dir",Vector2.ZERO)
	ok(a.extra.get("_truck_dir",Vector2.ZERO).dot(Vector2.DOWN)>.99 and truck_dir.dot(Vector2.DOWN)>.99 and a.p.y>900.0,"大运跟随向下移动输入转向 (dir=%s)"%str(a.extra.get("_truck_dir")))
	steer_cmd[0]=[Vector2.LEFT,Vector2.LEFT,0]
	var steer_x0=a.p.x
	for j in 18: g.tick(1.0/60.0,steer_cmd)
	truck_dir=Vector2.ZERO
	for o in g.objects:
		if o.type=="truck" and o.id==0: truck_dir=o.get("dir",Vector2.ZERO)
	ok(a.extra.get("_truck_dir",Vector2.ZERO).dot(Vector2.LEFT)>.99 and truck_dir.dot(Vector2.LEFT)>.99 and a.p.x<steer_x0-80.0,"大运跟随向左移动输入继续转向 (x %.0f→%.0f)"%[steer_x0,a.p.x])

	# 联机绘制字段：主脚本子弹种类表包含 pancake
	var main_script=load("res://main.gd")
	ok(main_script.SHOT_KINDS.has("pancake"),"SHOT_KINDS 包含 pancake 用于客户端还原")
	ok("puppet" in main_script.NET_FIELDS and "puppet_by" in main_script.NET_FIELDS and "flat" in main_script.NET_FIELDS,"NET_FIELDS 同步 puppet/puppet_by/flat")

	print("v019 CHECKS ",checks," FAILS ",fails)
	quit(1 if fails>0 else 0)

func Vectors():
	return Vector2.ZERO