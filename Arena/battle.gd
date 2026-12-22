extends "res://duo.gd"

const TIMERS=["safe","reveal","hit","slow","stun","blind","ult","weaken","dodge","mist","bug","lag","buff","paving","drag","locked","rooted","freeze"]
const PUBLIC=["id","hero","k","d","a","damage","bot"]
const FULL=["p","aim","hp","maxhp","dead","shield","safe","hit","reveal","ult","buff","moving","action","time","seq","hitseq","ghost","stun","form","locked","lock_id","rooted","alt","pose","roll","cast_aim","freeze","charge","charge_len","stealth"]
const TRI=19
const PIDE=20
const DIRTY=21
const DIRTY_PUPPET_TIME=10.0
const DIRTY_TRUCK_TIME=1.15
const DIRTY_PANCAKE_SCALE=2.0
const DIRTY_PANCAKE_R=31.0*DIRTY_PANCAKE_SCALE
const TRI_CORE_R=84.0
const TRI_SLAM_R=150.0
var rng=RandomNumberGenerator.new()
var history=[[],[],[],[],[],[]]
var accumulator=0.0
# 助攻：死亡前 8 秒内造成实际生命伤害的同队角色各记一次。
const ASSIST_WINDOW=8.0
var contrib=[{},{},{},{},{},{}]
# 睡大觉的幽灵在真实死亡瞬间冻结贡献记录，避免游荡期间重新计时。
var ghost_contrib={}
# ── 场地道具：定时刷新的血包与护甲 ──
# items 单独一份数组，随 snapshot 的 scenery 一起下发（id 固定 -1，客户端按类型分派绘制）。
const ITEM_FIRST=9.0
const ITEM_EVERY=11.5
var items=[]
var item_clock=ITEM_FIRST
# 特效序号：拾取/弹射/踩泥这类一次性事件靠它去重，客户端每个序号只播一次音。
var fx_serial=0

func _init(ids=[0,1,2,3,4,5]):
	for i in 6:
		var a=dict_player(i,ids[i] if i<ids.size() else i)
		players.append(a)
		init_hero(a)
	items.clear()
	item_clock=ITEM_FIRST

func init_hero(a):
	if a.hero<8:
		kit_init(a)
	else:
		a.extra={"combo":0,"last":-10.0,"tick":0.0,"power":false,"stock":0.0,"counter":0,"echo":0,"bonus":0,"marks":[0,0,0,0,0,0],"debt":[0,0,0,0,0,0],"phase":0,"until":0.0,"back":0.0,"swap":false,"guard":0.0,"protection":0.0}
		if a.hero==8: a.extra.power=0
		if a.hero in [8,REMI]: a.charges=3
		if a.hero==13: a.charges=20
		if a.hero==TRI: _tri_init(a)
		elif a.hero==PIDE: _pide_init(a)
		elif a.hero==DIRTY: _dirty_init(a)


func snapshot(i):
	var roster=[]
	for b in players:
		var d={}
		for k in PUBLIC: d[k]=b[k]
		d.dead=b.dead if b.dead>0 else -1.0
		d["puppet"]=b.get("puppet",0.0)
		d["puppet_by"]=b.get("puppet_by",-1)
		d["flat"]=b.get("flat",0.0)
		if b.id==i or left<=0 or visible(players[i],b):
			for k in FULL: d[k]=b[k]
			var bn=0
			if b.hero==PIDE:
				for e2 in b.extra.get("balls",[]):
					if float(e2)>elapsed: bn+=1
			d["ball_n"]=bn
			if b.id==i:
				for k in ["cd","energy","charges","info","blind","mist","bug","lag","slow","weaken"]: d[k]=b[k]
		roster.append(d)
	var scenery=[]
	for o in objects:
		if o.type in ["void","burn","blood"] and roster[o.id].dead<0: continue
		scenery.append([o.id,o.type,o.p,o.r,o.get("stage",1),o.get("hp",0),snappedf(o.age,.025),o.get("dir",Vector2.DOWN)])
	# 血包/护甲：id 用 -1 标记，客户端看到负数就知道不是角色物件。
	for it in items:
		scenery.append([-1,it.kind,it.p,ITEM_R,1,int(it.ttl*100),snappedf(it.age,.025),Vector2.DOWN])
	return [left,roster,shots,effects,scenery]

func damage(a,b,n,kind="a"):
	if b.dead>0 or b.ghost>0 or b.safe>0 or b.dodge>0 or n<=0: return 0
	var ally=not hostile(a,b)
	if ally:
		if not (a.hero==PIDE and kind=="allyzap"): return 0
		if b.hp<=1: return 0
		var tiny=mini(b.hp-1,1)
		b.hp-=tiny
		b.hit=0.13
		b.hitseq+=1
		if a.hero==PIDE: kit_hit(a,b,tiny,kind)
		return tiny
	if b.weaken>0: n*=1.25
	if b.hero==KANA and b.ult>0: n*=.74
	if a.hero==KANA and a.ult>0 and kind=="a": n*=1.3
	if a.hero==REMI and b.lock_id==a.id and b.locked>0 and kind in ["print","stamp"]: n*=1.15
	# 皮德斐艾尔：敌方每层导电使其受到的伤害 +14%；环绕的球状闪电每次攻击协同造成 14% 额外伤害。
	if a.hero==PIDE:
		var st=int(b.extra.get("_cond",0))
		if st>0: n*=1.+0.14*st
		var active=0
		for e in a.extra.get("balls",[]):
			if float(e)>elapsed: active+=1
		if active>0: n*=1.+0.14*active
	# 麻痹：任何敌方单位的有效攻击命中都会触发 140% 易伤并消耗掉（队友的攻击同样生效）。
	var para_hit=false
	if float(b.extra.get("_para",0.))>elapsed and int(b.extra.get("_para_n",0))>0:
		n*=1.4
		para_hit=true
	# FFA tuning after full-length bot matches.
	if kind!="reflect":
		n*=float(R.POWER[a.hero])
	var before=n
	if kind!="reflect":
		if b.hero<8: n=kit_defend(a,b,n,kind)
		elif (b.hero==9 and b.ult>0) or (b.hero==12 and b.extra.guard>elapsed):
			var val=n
			if b.hero!=12: b.ult=0
			fx(b.p,115,b.hero)
			damage(b,a,val,"reflect")
			return 0
		elif b.hero==12 and b.buff>0 and b.extra.protection<=elapsed:
			b.extra.protection=elapsed+2.0
			return 0
	# 19 号重锤 60% 穿甲：无视 60% 减伤与 60% 护盾吸收。
	var pen_part=0.0
	if kind=="pen":
		n=before-0.4*(before-n)
		pen_part=n*0.6
		n-=pen_part
	if n+pen_part<=0: return 0
	var blocked_dmg=minf(n,b.shield)
	b.shield-=blocked_dmg
	var dealt=mini(b.hp,roundi(n-blocked_dmg+pen_part))
	if para_hit:
		b.extra["_para_n"]=0
		b.extra["_para"]=0.
	b.hp-=dealt
	a.damage+=dealt
	# 只有真正扣到生命值才算进助攻贡献；护盾完全吸收时 dealt 为 0。
	if dealt>0 and a.id!=b.id:
		contrib[b.id][a.id]=elapsed
	b.hit=0.13
	b.hitseq+=1
	if dealt>0 and kind!="dot": hit_fx(a,b,dealt)
	if kind!="reflect":
		if a.hero<8: kit_hit(a,b,dealt,kind)
		elif a.hero==8 and kind=="a": a.cd[2]=maxf(0,a.cd[2]-2)
		elif a.hero==13 and kind=="a" and a.ult<=0: _gain(a,3.5)
		elif a.hero==14 and kind=="ice": _gain(a,50)
		elif a.hero==15 and kind=="a": dream_gain(a,10)
		elif a.hero==REMI and kind in ["print","stamp"]:
			_gain(a,dealt*.063)
			if b.hp<=0: _gain(a,20)
	if b.hp<=0 and b.dead<=0:
		if b.hero==15:
			ghost_contrib[b.id]={"at":elapsed,"src":contrib[b.id].duplicate()}
			contrib[b.id].clear()
			b.ghost=2.35
			b.action=3
			b.time=0
			b.seq+=1
			b.extra.killer=a.id
			b.stun=0
			b.cd[0]=0
		else: eliminate(a,b)
	return dealt

# 命中反馈：按实际扣除的生命值生成打击特效，客户端从 effects 直接读取，不新增同步字段。
# 重击（≥120）额外带一圈冲击波与地面压痕，让技能命中一眼可辨。
func hit_fx(a,b,n):
	if n<=0 or effects.size()>=40: return
	var heavy=n>=120
	var life=0.34 if heavy else 0.2
	effects.append([b.p,life,clampf(9.0+sqrt(n)*1.7,10.0,46.0),a.hero,life,"impact",roundi(n),1 if heavy else 0])

func dream_gain(a,v):
	a.energy+=v
	if a.energy>=100:
		a.energy-=100
		a.charges+=1

func eliminate(a,b):
	var record=contrib[b.id]
	var at=elapsed
	if ghost_contrib.has(b.id):
		var frozen=ghost_contrib[b.id]
		record=frozen.src
		at=frozen.at
		ghost_contrib.erase(b.id)
	# 同队、非击杀者、8 秒内贡献过实际生命伤害的其他角色各记 1 次助攻。
	for id in record:
		if id==a.id or int(id)==a.id or int(id)==b.id: continue
		if not allied(int(id),a.id) or allied(int(id),b.id): continue
		if at-float(record[id])<=ASSIST_WINDOW: players[int(id)].a+=1
	contrib[b.id].clear()
	b.dead=3.0
	b.stealth=false
	b.windup=0.
	b.charge=0.
	b.ghost=0
	b.d+=1
	b.puppet=0.0
	b.puppet_by=-1
	b.flat=0.0
	for key in ["_puppet","_puppet_by","_flat","_fly","_fly_t0","_fly_h"]: b.extra.erase(key)
	if hostile(a,b):
		a.k+=1
		if a.hero<8: kit_kill(a,b)
	fx(b.p,105,b.hero,0.5)
	# 击败反馈：在阵亡点炸开光柱与碎片，客户端据此播放大范围表现。
	if effects.size()<46: effects.append([b.p,0.95,150.0,b.hero,0.95,"kill",a.hero])
	for o in objects:
		if o.id==b.id and o.type!="burn": o.ttl=0

func revive(a,here=false):
	var pos=a.p
	var best=-1
	if not here:
		for idx in range(a.id%2,6,2):
			var spot=SPAWN[idx]
			var nearest=2000.0
			for b in players:
				if b.id!=a.id and b.dead<=0:
					var d=spot.distance_to(b.p)
					if not allied(a.id,b.id) or d<70: nearest=minf(nearest,d)
			if nearest>best:
				best=nearest
				pos=spot
	var fresh=dict_player(a.id,a.hero)
	for key in ["bot","k","d","a","damage","seq","hitseq","energy","cd"]: fresh[key]=a[key]
	if a.hero==15: fresh.charges=a.charges
	fresh.p=pos
	a.merge(fresh,true)
	init_hero(a)
	history[a.id].clear()
	contrib[a.id].clear()
	ghost_contrib.erase(a.id)
	fx(a.p,72,a.hero)

func tick(dt,inputs):
	if left<=0: return
	left=maxf(0,left-dt)
	elapsed+=dt
	accumulator+=dt
	if accumulator>=0.1:
		accumulator-=0.1
		for b in players:
			var h=history[b.id]
			h.append(b.p)
			if h.size()>21: h.pop_front()
	for j in range(effects.size()-1,-1,-1):
		effects[j][1]-=dt
		if effects[j][1]<=0: effects.remove_at(j)
	for a in players:
		var cond_rate=1.0
		if a.extra.get("_cond_ally",false): cond_rate=1.+0.14*int(a.extra.get("_cond",0))
		for i in 3: a.cd[i]=maxf(0,a.cd[i]-dt*(0.6 if a.weaken>0 and a.slow>0 else 1.0)*(cond_rate if i==0 else 1.0))
		for key in TIMERS:
			if a[key]>0: a[key]=maxf(0,a[key]-dt)
		a.time+=dt
		if a.extra.has("rollback") and a.extra.rollback<=elapsed:
			a.extra.erase("rollback")
			if a.dead<=0 and not history[a.id].is_empty():
				fx(a.p,72,11)
				a.p=history[a.id][0]
				fx(a.p,84,11)
		if a.dead>0:
			if a.hero==10: _gain(a,dt*2.0)
			a.dead=maxf(0,a.dead-dt)
			if a.dead<=0: revive(a)
			continue
		if a.ghost>0:
			a.ghost-=dt
			if a.ghost<=0:
				eliminate(players[a.extra.killer],a)
				continue
		# 21 号：傀儡与压扁状态由服务端计时，同时写入展示字段供客户端安全读取。
		if a.extra.has("_puppet"):
			if float(a.extra["_puppet"])>elapsed:
				a.puppet=maxf(0.0,float(a.extra["_puppet"])-elapsed)
				a.puppet_by=int(a.extra.get("_puppet_by",-1))
			else:
				a.puppet=0.0
				a.puppet_by=-1
				a.extra.erase("_puppet")
				a.extra.erase("_puppet_by")
		else:
			a.puppet=0.0
			a.puppet_by=-1
		if a.extra.has("_flat"):
			if float(a.extra["_flat"])>elapsed: a.flat=maxf(0.0,float(a.extra["_flat"])-elapsed)
			else:
				a.flat=0.0
				a.extra.erase("_flat")
		else:
			a.flat=0.0
		# ── 跳板：踩上去的人按抛物线飞向落点，飞行途中不吃操作，但状态机照常推进 ──
		var airborne=a.extra.has("_jump")
		if airborne:
			var j=a.extra._jump
			var u=clampf((elapsed-float(j["t0"]))/float(j["dur"]),0.0,1.0)
			a.p=j["from"].lerp(j["to"],u)
			a.alt=sin(u*PI)*float(j["h"])
			if u>=1.0:
				a.extra.erase("_jump")
				a.alt=0.0
				a.stun=maxf(a.stun,0.10)
				venue_effect(a.p,"land",a.id)
		var cmd=bot_input(a) if a.bot else inputs[a.id]
		if a.puppet>0.0: cmd=_puppet_input(a)
		if airborne: cmd=[Vector2.ZERO,a.cast_aim,0]
		a.mult=1.0
		# 皮德斐艾尔的超频与麻痹移速修正；到期自动清除。
		if int(a.extra.get("_oc",0))>0:
			if float(a.extra.get("_oc_t",0.))>elapsed: a.mult*=1.+0.14*int(a.extra._oc)
			else: a.extra["_oc"]=0
		if int(a.extra.get("_para_n",0))>0:
			if float(a.extra.get("_para",0.))>elapsed: a.mult*=maxf(0.15,1.-0.14*int(a.extra._para_n))
			else: a.extra["_para_n"]=0
		# 减速泥沼：中路踩进去移速打折，只影响位移，不改任何角色数值，也不动 mult（保留角色自身增益的含义）。
		a.mud=1.0
		if not airborne and mud_at(a.p)!=null:
			a.mud=MUD_MULT
			if float(a.extra.get("_mud_at",-9.0))<elapsed-1.5:
				a.extra["_mud_at"]=elapsed
				venue_effect(a.p,"mud",a.id)
		a.hold=bool(cmd[2]&1)
		a.moving=(cmd[0].length_squared()>0.01 or airborne) and a.stun<=0
		a.move_dir=cmd[0].normalized() if a.moving and a.rooted<=0. else Vector2.ZERO
		# 真实高度：科奇曼登机；被大运击飞的单位走抛物线，其余角色高度回到地面。
		if a.extra.has("_fly"):
			var fly_end=float(a.extra["_fly"])
			if elapsed>=fly_end:
				a.extra.erase("_fly")
				a.extra.erase("_fly_t0")
				a.extra.erase("_fly_h")
				a.alt=0.0
				a.stun=maxf(a.stun,0.22)
				fx(a.p,56,DIRTY,0.22)
			else:
				var fly_t0=float(a.extra.get("_fly_t0",fly_end-0.72))
				var fly_span=maxf(0.05,fly_end-fly_t0)
				var fly_f=clampf((elapsed-fly_t0)/fly_span,0.0,1.0)
				a.alt=sin(fly_f*PI)*float(a.extra.get("_fly_h",112.0))
		elif a.hero==1:
			var goal=130.0 if a.ult>0 else 0.0
			a.alt=move_toward(a.alt,goal,(165.0 if goal>a.alt else 250.0)*dt)
		elif a.hero!=TRI:
			a.alt=move_toward(a.alt,0.0,320.0*dt)
		if a.hero<8: kit_step(a,dt)
		elif a.hero in [KANA,REMI]: duo_step(a,dt)
		elif a.hero>=TRI: late_step(a,dt,cmd)
		else: step_special(a,dt)
		if a.hero==DIRTY and a.ult>0.0:
			a.windup=0.0
			a.charge=0.0
			continue
		if a.roll>0.:
			var speed=(236. if a.extra.get("roll_pounce",false) else 116.)/.42
			move_player(a,a.cast_aim*minf(dt,a.roll)*speed)
			a.roll=maxf(0.,a.roll-dt)
			if a.roll<=0.: _finish_roll(a)
			continue
		if a.stun>0 or a.dead>0:
			a.windup=0.
			a.charge=0.
			continue
		if a.windup>0.:
			a.windup-=dt
			if a.windup<=0.:
				a.aim=a.cast_aim
				_resolve_attack(a)
			continue
		if a.lag>0 and int(a.lag*5)%5==0: continue
		if a.rooted>0: a.moving=false
		if a.drag>0 and a.slow<=0: a.mult*=.8
		if a.moving and a.charge<=0.:
			move_player(a,cmd[0].limit_length()*a.speed*a.mult*a.mud*dt*(0.65 if a.slow>0 else 1.0))
			a.walk+=dt*16
		venue_trigger(a)
		a.distance=cmd[1].length()*495 if cmd[1]!=Vector2.ZERO and not a.bot else -1.
		if a.hero==KANA and a.buff>0: a.aim=a.extra.parry
		elif cmd[1]!=Vector2.ZERO: a.aim=cmd[1].normalized()
		elif cmd[2]:
			var nearest=target(a)
			if nearest!=null: a.aim=a.p.direction_to(nearest.p)
			elif a.moving: a.aim=cmd[0].normalized()
		for i in [2,1,0]:
			var ready_i=a.cd[i]<=0.0 or (a.hero==PIDE and i==0 and int(a.extra.get("enh",0))>0)
			if cmd[2] & (1<<i) and ready_i:
				if i==0 and _start_attack(a): break
				if cast(a,i): break
	for j in range(objects.size()-1,-1,-1):
		var o=objects[j]
		if o.ttl>0:
			o.age+=dt
			o.ttl-=dt
			if players[o.id].hero<8: kit_object(o,dt)
			elif players[o.id].hero==REMI: site_tick(o,dt)
			else: step_object(o,dt)
		if o.ttl<=0: objects.remove_at(j)
	for j in range(shots.size()-1,-1,-1):
		if advance(shots[j],dt): shots.remove_at(j)
	venue_items(dt)

# ── 场地机关与道具结算（房主权威，客户端只画） ──
# 踩到跳板：把人按抛物线抛到对面落点，可以越墙，落地有短暂僵直。
func venue_trigger(a):
	if a.dead>0 or a.ghost>0 or a.extra.has("_jump"): return
	var i=pad_at(a.p)
	if i<0: return
	if elapsed<float(a.extra.get("_pad",-9.0)): return
	var pad=JUMPS[i]
	var dist=pad.p.distance_to(pad.to)
	a.extra["_pad"]=elapsed+JUMP_COOL
	a.extra["_jump"]={"from":a.p,"to":pad.to,"t0":elapsed,"dur":clampf(.44+dist/1250.0,.5,1.08),"h":92.0+dist*.07}
	a.stun=0.0
	a.roll=0.0
	a.rooted=0.0
	venue_effect(a.p,"pad",a.id)

# 血包/护甲：到点刷新、超时消失，站上去的人自动拾取。
func venue_items(dt):
	for j in range(items.size()-1,-1,-1):
		var it=items[j]
		it.age+=dt
		it.ttl-=dt
		var taken=false
		for b in players:
			if b.dead>0 or b.ghost>0 or b.alt>70.0: continue
			if b.p.distance_squared_to(it.p)>ITEM_R*ITEM_R: continue
			if it.kind=="hp":
				if b.hp>=b.maxhp: continue
				var gain=mini(b.maxhp-b.hp,roundi(b.maxhp*ITEM_HEAL))
				b.hp+=gain
				venue_effect(it.p,"heal",b.id,gain)
			else:
				var cap=roundi(b.maxhp*ITEM_ARMOR_CAP)
				if b.shield>=cap: continue
				b.shield=mini(cap,b.shield+roundi(b.maxhp*ITEM_ARMOR))
				venue_effect(it.p,"armor",b.id)
			taken=true
			break
		if taken or it.ttl<=0: items.remove_at(j)
	item_clock-=dt
	if item_clock<=0.0:
		item_clock=ITEM_EVERY
		spawn_items()

func spawn_items():
	if ITEM_SPOTS.is_empty(): return
	var used=[]
	for k in 2:
		var pool=[]
		for i in ITEM_SPOTS.size():
			if i in used: continue
			var busy=false
			for it in items:
				if it.p.distance_to(ITEM_SPOTS[i])<ITEM_R*1.8: busy=true
			if not busy: pool.append(i)
		if pool.is_empty(): break
		var idx=pool[rng.randi_range(0,pool.size()-1)]
		used.append(idx)
		items.append({"kind":"hp" if k==0 else "armor","p":ITEM_SPOTS[idx],"ttl":ITEM_LIFE,"age":0.0})

# 一次性表现事件：带序号的 effects 条目，客户端按序号去重播报，不会每帧重放。
func venue_effect(pos,kind,id=0,amount=0):
	fx_serial+=1
	if effects.size()>=52: return
	effects.append([pos,0.62,112,id,0.62,kind,fx_serial,amount])

# Hold the facing and wind-up until the contact frame of these strikes.
func _start_attack(a):
	var time=0.
	var close=false
	match a.hero:
		0,7,17: time=.09
		1:
			if a.ult>0.: return false
			var prey=_closest(a,a.p,116.)
			if prey!=null and prey.alt<=44.:
				close=true
				if _cone(a,120.,-.25).is_empty(): a.aim=a.p.direction_to(prey.p)
			time=.10 if close else .13
		2,5:
			close=not _cone(a,166. if a.hero==2 else 140.).is_empty()
			time=.10 if close else .055
		3,6,15,18,20,21: time=.08
		4,12,14,16: time=.09
		9,10: time=.16
		11: time=.12
		19: time=.21
	if time<=0.: return false
	a.windup=time
	a.cast_aim=a.aim
	a.pose=int(close)
	a.action=2
	a.time=0.
	a.seq+=1
	return true

func _resolve_attack(a):
	if not (kit_cast(a,0) if a.hero<8 else special(a,0)): return
	_after_attack(a)
	a.cd[0]=maxf(.05,a.cd[0]-a.time)

func _after_attack(a):
	if a.hero in [0,4,7,9,12,14,16,KANA] or (a.hero in [1,2,5] and a.pose==1): blade_buildings(a)
	a.safe=0.
	a.reveal=1.1

func cast(a,i):
	if a.charge>0. and i!=2: return false
	if i==0:
		a.pose=0
		a.cast_aim=a.aim
		if a.hero in [1,2,5] and not (a.hero==1 and a.ult>0):
			var reach={1:120.,2:166.,5:140.}[a.hero]
			if not _cone(a,reach,-.15).is_empty(): a.pose=1

	var ok=kit_cast(a,i) if a.hero<8 else special(a,i)
	if not ok: return false
	if i>0 and int(a.extra.get("_oc",0))>0 and float(a.extra.get("_oc_t",0.))>elapsed:
		# 超频：每层提供一次免费释放技能机会。
		a.extra["_oc"]=int(a.extra._oc)-1
		a.cd[i]=0.0
	if i==0:
		_after_attack(a)
	else:
		a.safe=0.
		a.reveal=0. if a.stealth else 1.1
	a.action=i+2
	a.time=0
	a.seq+=1
	if i>0:
		cast_flare(a,i)
		if a.hero not in [1,3,4,8,10,11,12,14]: fx(a.p,70+i*14,a.hero)
	return true

# 技能起手表现：一圈旋转符文 + 上升光柱，客户端按技能档位放大。
func cast_flare(a,i):
	fx_serial+=1
	if effects.size()>=52: return
	effects.append([a.p,0.46,88.0+26.0*i,a.hero,0.46,"cast",i])

func advance(s,dt):
	var a=players[s[2]]
	if s[6] in ["missile","raid_rocket"]: return _rocket_step(a,s,dt)
	if s[6]=="chicken": return _chicken_step(a,s,dt)
	var aerial=bool(s[8].get("air",false))
	if a.hero<8: kit_projectile(s,dt)
	if s[6]=="print" and s[8].focus>=0:
		var b=players[s[8].focus]
		if b.dead<=0: s[1]=s[0].direction_to(b.p)*26*TILE
	var end=s[0]+s[1]*dt
	s[4]-=dt
	if s[4]<=0 or not Rect2(Vector2.ZERO,SIZE).has_point(end) or (not aerial and not s[8].get("lob",false) and not clear_line(s[0],end)):
		if s[6]=="print": build(a,"scrap",s[0])
		return true
	s[0]=end
	if not aerial and wall_shot(a,s): return true
	if not aerial and intercept(s,end): return false

	if a.hero==11 and s[6]=="bean" and s[4]<0.45:
		for k in 5: shoot(a,s[1].rotated((k-2)*0.12),770,s[5]*0.24,320,"code",25,end)
		return true
	if not aerial and kit_block(s): return true
	for b in players:
		if not hostile(a,b) or b.dead>0 or b.safe>0 or b.ghost>0 or end.distance_squared_to(b.p)>s[7]*s[7]: continue
		# 真实高度：地面弹道从空中机体下方穿过；导弹/空中攻击可命中空中单位。
		if b.get("alt",0.0)>44.0 and not aerial: continue
		if s[8].has(b.id): continue
		s[8][b.id]=true
		if a.hero==12 and s[6]=="debt":
			a.extra.debt[b.id]+=int(s[5])
			fx(b.p,52,12)
		else:
			var pool=b.hp+b.shield
			damage(a,b,b.maxhp*0.05 if a.hero==15 else s[5],"a" if a.hero==15 else s[6])
			if a.hero<8: kit_impact(a,b,s)
			elif s[6]=="lantern" and b.dead<=0 and b.hp+b.shield<pool:
				b.stun=maxf(1.25,b.stun)
				b.freeze=1.25
				fx(b.p,78,14,.27)
			elif s[6]=="print": print_hit(a,b,s)
			elif a.hero==11:
				a.extra.marks[b.id]+=1
				if a.extra.marks[b.id]>=5:
					damage(a,b,96,"compile")
					blast(b.p,95,11)
					a.extra.marks[b.id]=0
				burn(a,b,2,12)
			elif a.hero==14:
				b.slow=1.4
			elif s[6]=="pancake":
				fx(b.p,60,DIRTY,0.18)
		if not s[8].get("pierce",false): return true
	return false

func burn(a,b,t,n):
	for o in objects:
		if o.type=="burn" and o.id==a.id and o.victim==b.id:
			o.ttl=t
			return
	var dot=obj(a,"burn",b.p,t,22)
	dot.victim=b.id
	dot.n=n
	dot.next=0.5

func step_object(o,dt):
	var a=players[o.id]
	if o.type=="burn":
		var b=players[o.victim]
		if b.dead>0: o.ttl=0
		o.p=b.p
		if o.age>=o.next:
			o.next+=0.5
			damage(a,b,o.n,"dot")
	elif o.type=="shadow":
		if o.victim>=0:
			var b=players[o.victim]
			o.p=o.p.move_toward(b.p+Vector2(50,0),290*dt)
			if b.dead>0 or a.ult<=0: o.ttl=0
		if o.age>=o.next:
			o.next+=1.25
			_area(a,o.p,105,46,"clone")
	elif o.type=="rain":
		if a.ult<=0.:
			o.ttl=0.
			return
		if o.age>=o.next:
			o.next+=o.interval
			var bounds=Rect2(o.p-Vector2.ONE*o.r,Vector2.ONE*o.r*2)
			for b in near(o.p,o.r*1.42,a):
				if b.alt<=44. and bounds.has_point(b.p):
					b.lag=maxf(b.lag,.48)
					damage(a,b,70,"q")

func step_special(a,dt):
	var x=a.extra
	match a.hero:
		8:
			if a.buff>0: a.mult+=0.2
			if a.ult>0: a.mult+=0.3
			else: a.shield=0
			if a.charges<3:
				x.stock+=dt
				if x.stock>=4:
					a.charges+=1
					x.stock=0
				if a.charges==0: a.cd[1]=4-x.stock
			if a.charge>0. and a.stun<=0.:
				a.charge=maxf(0.,a.charge-dt)
				if a.charge<=0.:
					beam(a,x.power>0)
					x.power=maxi(0,x.power-1)
					a.time=.23
			a.info="强化射击 ×%d"%int(x.power) if x.power>0 else "超载储备 ×%d"%a.charges
		10:
			if a.ult<=0:
				_gain(a,dt*2.6)
				a.stealth=false
			a.info="成长 %d 阶"%int(elapsed/30)
		11:
			a.info="祖传代码 %d / 5"%x.counter
		12:
			if a.buff>0:
				a.mult=1.25
				if elapsed>=x.tick:
					x.tick=elapsed+0.8
					for b in near(a.p,150.,a):
						if b.alt<=44.: damage(a,b,56 if a.ult>0 else 32,"dragon")
			else:
				a.shield=0
				for i in 6:
					if x.debt[i]>0:
						damage(a,players[i],x.debt[i],"debt")
						x.debt[i]=0
			a.info="界气 %.1f / 25"%a.energy
		13:
			if a.buff>0: a.mult=1.4
			if elapsed-x.last>=1.6: a.charges=20
			a.info="弹匣 %d / 20"%a.charges
			if a.ult>0:
				for b in near(a.p,215,a):
					b.slow=0.16
					b.weaken=0.16
					if elapsed>=x.tick: damage(a,b,23,"pulse")
				if elapsed>=x.tick: x.tick=elapsed+1
		15: a.info="生死签 ×%d"%a.charges
		16:
			if x.has("until_q") and a.ult<=0 and not x.swap:
				a.cd[2]=maxf(a.cd[2],x.until_q-elapsed)
			if x.phase and x.until<elapsed:
				a.cd[1]=5 if x.phase==1 else 7
				x.phase=0
				for o in _owned(a,"shadow"):
					if o.victim<0: o.ttl=0
			if a.ult>0:
				a.mult=1.2
				if x.tick<=elapsed:
					x.tick=elapsed+1
					heal(a,10)
					for b in near(a.p,2200,a):
						b.mist=1.05
						b.slow=0.4
						if rng.randf()<0.1: b.stun=0.25
						damage(a,b,15,"mist")
			else: x.swap=false
			a.info="换位 %d / 2"%x.phase

func _laser(a,end,powered):
	var muzzle=a.p+a.cast_aim*34.
	effects.append([muzzle,.23,0,a.hero,.23,end,1 if powered else 0])

func beam(a,powered):
	var power=372 if powered else 265
	var dir=a.cast_aim
	var box=_owned(a,"ice_box")
	if not box.is_empty():
		var field=box.front()
		var bounds=Rect2(field.p-Vector2.ONE*field.r,Vector2.ONE*field.r*2)
		var count=0
		for b in near(field.p,field.r*1.42,a):
			if b.alt>44. or not bounds.has_point(b.p): continue
			damage(a,b,power)
			_laser(a,b.p,powered)
			count+=1
		if count==0: _laser(a,field.p,powered)
		return
	var end=a.p
	for i in 255:
		var p=end+dir*9
		if not Rect2(Vector2.ZERO,SIZE).has_point(p) or not clear_line(end,p): break
		end=p
	var nearest=null
	var distance=a.p.distance_to(end)
	for b in near(a.p,distance+25.,a):
		var delta=b.p-a.p
		var forward=delta.dot(dir)
		if b.alt<=44. and forward>=0. and forward<distance and absf(delta.cross(dir))<(54. if powered else 29.) and clear_line(a.p,b.p):
			distance=forward
			nearest=b
	if nearest!=null:
		damage(a,nearest,power)
		end=nearest.p
	_laser(a,end,powered)

func _chicken_step(a,s,dt):
	var x=s[8]
	x.age+=dt
	var progress=clampf(x.age/.42,0.,1.)
	s[0]=x.start.lerp(x.tx,progress)
	x.alt=sin(progress*PI)*95.
	if progress<1.: return false
	for b in near(s[0],235.,a):
		if b.alt<=44.: damage(a,b,s[5],"e")
	blast(s[0],235.,10)
	return true

func special(a,i):
	if a.hero==KANA: return sword(a,i)
	if a.hero==REMI: return printer(a,i)
	if a.hero==TRI: return tri_cast(a,i)
	if a.hero==PIDE: return pide_cast(a,i)
	if a.hero==DIRTY: return dirty_cast(a,i)
	var x=a.extra
	match a.hero:
		8:
			if i==0:
				a.charge_len=.23 if x.power>0 else .45
				a.charge=a.charge_len
				a.cd[0]=.83 if x.power>0 else 1.12
			elif i==1:
				if a.charges<=0 or x.power>0 or a.charge>0.: return false
				a.charges-=1
				x.power=3
				a.buff=3.5
				a.cd[1]=0.25
			else:
				a.ult=8.
				a.shield=430.
				a.cd[2]=40.
				var center=_spawn_point(a,clampf(a.distance,170.,400.) if a.distance>0. else 240.)
				var locked=_assist_target(a,a.aim,535.,.5)
				if locked!=null: center=locked.p
				for o in _owned(a,"ice_box"): o.ttl=0.
				obj(a,"ice_box",center,8.,156.)
		9:
			if i==0:
				for b in _cone(a,162,-0.05): damage(a,b,166)
				a.cd[0]=0.58
			elif i==1:
				# 东南苦行山：只朝东南方向一步跨过山门，落点留一道行脚尘光。
				var from=a.p
				dash(a,Vector2(156,156))
				fx(from+ (a.p-from)*0.5,66,9,.24)
				fx(a.p,88,9,.3)
				a.cd[1]=4
			else:
				a.ult=3
				a.cd[2]=13
		10:
			if i==0:
				# 设计文档：平A 没有任何攻击，纯粹一次瞬移；只有大招隐身贴到人身上才会暴毙。
				dash(a,a.aim*120)
				fx(a.p,58,10,.18)
				if a.stealth:
					for b in _cone(a,130.,-.15):
						damage(a,b,550.,"ambush")
						a.stealth=false
						a.ult=0.
						fx(b.p,94,10,.35)
						break
				a.cd[0]=0.82
			elif i==1:
				var start=a.p+a.aim*29.
				var p=_spawn_point(a,clampf(a.distance,110.,410.) if a.distance>0. else 260.)
				var s=shoot(a,a.aim,620.,roundi(220*pow(1.15,int(elapsed/30))),440.,"chicken",24.,start)
				s[8]={"start":start,"tx":p,"age":0.,"alt":0.}
				a.stealth=false
				a.ult=0.
				a.cd[1]=1.12
			else:
				if a.energy<100: return false
				a.energy=0
				a.ult=9.
				a.stealth=true
		11:
			if i==0:
				for j in 3: shoot(a,a.aim.rotated((j-1)*0.14),675,100 if not x.bonus else 130,520,"bean")
				a.cd[0]=1.2
			elif i==1:
				for b in near(a.p,2200,a):
					b.bug=2.4
					b.lag=1.25
					b.extra.rollback=elapsed+2.4
				a.cd[1]=13
			else:
				a.ult=6.
				a.cd[2]=28.
				for b in near(a.p,2300.,a):
					if b.alt>44.: continue
					var field=obj(a,"rain",b.p,6.,92.)
					field.next=.35
					field.interval=.55 if x.bonus>0 else 1.0
					b.bug=maxf(b.bug,2.4)
			if x.bonus: x.bonus-=1
			x.counter+=1
			if x.counter>=5:
				x.bonus=2
				x.counter=0
				if rng.randf()<0.18: a.stun=0.28
		12:
			if i==0:
				if elapsed-x.last>0.58: x.combo=0
				var j=x.combo%(5 if a.ult>0 else 4)
				a.form=j
				x.combo=(j+1)%(5 if a.ult>0 else 4)
				x.last=elapsed
				if j==0: dash(a,a.aim*33)
				var victims=_cone(a,145,0.0)
				if a.ult>0:
					var s=shoot(a,a.aim,1000,125 if j==4 else 80,620,"debt",44)
					s[8]={"pierce":true,"lob":true}
					if j==4:
						dash(a,a.aim*110)
						for b in victims: b.stun=0.38
				else:
					for b in victims:
						damage(a,b,[58,71,85,148][j]*(1.35 if a.buff>0 else 1.0))
						if j==2: b.stun=0.2
					if j==3: shoot(a,a.aim,800,74,420)
					if a.buff<=0: a.energy=minf(25,a.energy+(0.25 if victims.is_empty() else 1.0))
				a.cd[0]=0.22 if a.buff>0 else 0.3
			elif i==1:
				if a.ult>0:
					x.guard=elapsed+0.65
					a.cd[1]=1.8
				else:
					if a.energy<10 or a.buff>0: return false
					a.energy-=10
					a.buff=8
					a.shield=190
					for b in near(a.p,150.,a):
						if b.alt<=44.: damage(a,b,95,"dragon")
			else:
				if a.energy<15 or a.ult>0 or a.buff<=0: return false
				a.energy-=15
				a.ult=8
				a.buff=8
				a.shield+=125
				for b in near(a.p,150.,a):
					if b.alt<=44.: damage(a,b,175,"q")
		13:
			if i==0:
				if a.charges<=0: return false
				a.charges-=1
				x.last=elapsed
				shoot(a,a.aim.rotated(rng.randf_range(-0.075,0.075)),840,54,470,"a",17,a.p+a.aim*44.)
				a.cd[0]=1.6 if not a.charges else (0.083 if a.buff>0 else 0.125)
			elif i==1:
				a.buff=3.5
				a.charges=20
				a.cd[0]=0
				a.cd[1]=12
			else:
				if a.energy<100: return false
				a.energy=0
				a.ult=8
				for b in near(a.p,215,a):
					b.stun=0.72
					damage(a,b,120,"q")
		14:
			if i==0:
				for b in _cone(a,166,-0.1): damage(a,b,103)
				a.cd[0]=0.39
			elif i==1:
				if a.move_dir!=Vector2.ZERO: _place(a,a.p+a.move_dir*175.)
				shoot(a,_assist(a,a.aim,10.,780.),765,206,556,"ice",58,a.p+a.aim*36.)
				a.cd[1]=2.8
			else:
				if a.energy<100: return false
				a.energy=0
				shoot(a,_assist(a,a.aim,10.,820.),850,535,575,"lantern",82,a.p+a.aim*34.)
		15:
			if i==0:
				if a.ghost>0: dream_gain(a,23)
				else:
					var b=target(a)
					if b!=null: shoot(a,a.aim,800,b.maxhp*0.05,540)
					else: shoot(a,a.aim,800,50,540)
				a.cd[0]=0.49 if a.ghost>0 else 0.27
			elif i==1: return false
			else:
				if a.charges<1: return false
				a.charges-=1
				var pool=players.filter(func(b):return allied(b.id,a.id)==(b.dead>0 or b.ghost>0))
				for j in mini(2,pool.size()):
					var b=pool.pop_at(rng.randi_range(0,pool.size()-1))
					if b.dead>0 or b.ghost>0:
						revive(b,true)
						b.hp=roundi(b.maxhp*0.55)
						b.safe=0.65
					else: damage(a,b,b.maxhp*0.26,"q")
					fx(b.p,146,15)
				a.cd[2]=2.6
		16: return fog_cast(a,i)
	return true

func fog_cast(a,i):
	var x=a.extra
	if i==0:
		if x.back>elapsed:
			dash(a,a.aim*147)
			for b in near(a.p,130,a):
				damage(a,b,218)
				b.stun=0.48
			x.back=0
			a.cd[2]=maxf(0,a.cd[2]-2)
		elif x.power or x.swap:
			dash(a,-a.aim*48)
			x.back=elapsed+1.5
			x.power=false
		else:
			x.combo=(x.combo+1)%3
			for b in _cone(a,127,0.0):
				damage(a,b,115 if not x.combo else 93)
				if not x.combo: b.stun=0.18
		a.cd[0]=0.37
	elif i==1:
		if not x.phase:
			var o=obj(a,"shadow",_spawn_point(a,142),2.1,100)
			o.victim=-1
			o.next=0.9
		for o in _owned(a,"shadow"):
			if o.victim>=0: continue
			if x.phase:
				var p=a.p
				a.p=o.p
				o.p=p
				x.power=true
			for b in near(o.p,110,a):
				damage(a,b,86,"e")
				burn(a,b,2,8)
			if x.phase==2: o.ttl=0
		x.phase=(x.phase+1)%3
		x.until=elapsed+1
		a.cd[1]=0.27 if x.phase else 13
	else:
		if a.ult>0:
			for o in _owned(a,"shadow"):
				if o.victim>=0 and not x.swap:
					_place(a,o.p)
					x.swap=true
					break
			a.cd[2]=maxf(0,x.until_q-elapsed)
		else:
			a.ult=8
			x.until_q=elapsed+35
			a.cd[2]=0.65
			for b in near(a.p,2200,a):
				var o=obj(a,"shadow",b.p,8,80)
				o.victim=b.id
				o.next=0.7
	return true

# ── 19 号 混沌·可爱·邪恶·笨笨·桶桶·下划线·粉色生物：重锤（60% 穿甲）、一秒回溯、三叉戟蓄力飞天连锤 ──
func _tri_init(a):
	a.extra={"combo":0,"phase":0,"charge":0.0,"air":false,"tx":Vector2.ZERO}

func _tri_pick(a):
	var best=null
	var best_score=9999.
	for b in near(a.p,620.,a):
		if not visible(a,b) or not clear_line(a.p,b.p) or b.get("alt",0.)>44.: continue
		var ang=absf(a.aim.angle_to(a.p.direction_to(b.p)))
		if ang>0.8: continue
		var score=ang*520.+a.p.distance_to(b.p)*0.25
		if score<best_score:
			best_score=score
			best=b
	return best

# 一秒回溯可选敌方或友方：按与准星方向的夹角挑最近目标，玩家手动瞄准优先。
func _tri_locate(a):
	var best=null
	var best_ang=0.8
	for b in players:
		if b.id==a.id or b.dead>0 or b.get("alt",0.)>44.: continue
		if a.p.distance_squared_to(b.p)>620.*620.: continue
		if not visible(a,b) or not clear_line(a.p,b.p): continue
		var ang=absf(a.aim.angle_to(a.p.direction_to(b.p)))
		if ang<best_ang:
			best_ang=ang
			best=b
	return best

func _tri_aim_point(a):
	var b=_tri_pick(a)
	if b!=null: return b.p
	return (a.p+a.aim*370.).clamp(Vector2.ONE*30,SIZE-Vector2.ONE*30)

func tri_cast(a,i):
	var x=a.extra
	if i==0:
		for b in _cone(a,150,0.02): damage(a,b,170,"pen")
		a.cd[0]=0.95
		fx(a.p+a.aim*82,72,TRI)
	elif i==1:
		a.cd[1]=8.
		var b=_tri_locate(a)
		if b!=null:
			var h=history[b.id]
			var pos=b.p
			if h.size()>=11: pos=h[h.size()-11]
			elif h.size()>0: pos=h[0]
			_place(a,pos)
			if not allied(a.id,b.id): b.rooted=maxf(b.rooted,0.5)
			fx(a.p,76,TRI)
		else:
			_place(a,a.p+a.aim*220.)
	else:
		if a.ult>0: return false
		a.ult=6.
		a.cd[2]=10.
		a.stun=0.
		x.phase=1
		x.charge=0.35
		x.combo=0
		x.air=true
		x.tx=_tri_aim_point(a)
		fx(a.p,92,TRI)
	return true

func _tri_land(a):
	var x=a.extra
	a.alt=0.
	x.phase=0
	var mult=1.+0.1*int(x.combo)
	var dmg=roundi(250*mult)
	var center=a.p
	blast(center,TRI_SLAM_R,TRI)
	# 先检查瞄准落点附近的核心目标：只有核心区出现有效命中，才展开周围 AOE。
	var core=near(center,TRI_CORE_R,a)
	core.sort_custom(func(u,v): return center.distance_squared_to(u.p)<center.distance_squared_to(v.p))
	var hit=false
	var primary=null
	for b in core:
		if b.get("alt",0.)>44.: continue
		var pool0=b.hp+b.shield
		damage(a,b,dmg,"slam")
		if b.hp+b.shield<pool0:
			hit=true
			primary=b
			break
	if not hit:
		# 落点附近没有有效目标：不展开 AOE，单纯边缘蹭到不算续连。
		x.combo=0
		a.ult=0.
		x.air=false
		a.cd[2]=10.
		return
	# 主目标有效命中后展开 AOE：范围内其余地面敌人也受到重击并被击退。
	if primary!=null:
		var push=primary.p-center
		if push==Vector2.ZERO: push=a.aim
		dash(primary,push.normalized()*78.)
	for b in near(center,TRI_SLAM_R,a):
		if b==primary or b.get("alt",0.)>44.: continue
		var pool1=b.hp+b.shield
		damage(a,b,dmg,"slam")
		if b.hp+b.shield<pool1:
			var push2=b.p-center
			if push2==Vector2.ZERO: push2=a.aim
			dash(b,push2.normalized()*78.)
	x.combo=int(x.combo)+1
	x.phase=1
	x.charge=0.15
	x.tx=_tri_aim_point(a)
	# 原文为可无限续连直到 miss：每次有效命中刷新连锤窗口。
	a.ult=6.
	fx(a.p,70,TRI,0.22)

func _tri_interrupt(b):
	b.ult=0.
	b.alt=0.
	b.extra["phase"]=0
	b.extra["combo"]=0
	b.extra["air"]=false
	b.cd[2]=4.
	fx(b.p,112,TRI,0.4)

func _tri_step(a,dt):
	var x=a.extra
	if a.ult>0:
		a.stun=0.
		a.slow=0.
		if int(x.phase)==1:
			a.alt=0.
			x.charge=float(x.charge)-dt
			if x.charge<=0:
				x.phase=2
				x.charge=0.30
				x.tx=_tri_aim_point(a)
				fx(a.p,70,TRI,0.22)
		elif int(x.phase)==2:
			a.alt=move_toward(a.alt,128.,520.*dt)
			x.charge=float(x.charge)-dt
			if x.charge<=0:
				x.phase=3
				x.charge=0.34
		elif int(x.phase)==3:
			if a.p.distance_to(x.tx)>10.: a.p=a.p.move_toward(x.tx,820.*dt)
			a.alt=move_toward(a.alt,0.,620.*dt)
			x.charge=float(x.charge)-dt
			if x.charge<=0 and a.alt<=2.:
				_tri_land(a)
		a.info="三叉戟连击 ×%d"%int(x.combo) if a.ult>0 else "重锤 / 一秒回溯"
	elif a.alt>0.:
		a.alt=move_toward(a.alt,0.,560.*dt)
		a.info="重锤 / 一秒回溯"

# ── 20 号 皮德斐艾尔：导电、强化普攻、麻痹/超频与球状闪电 ──
func _pide_init(a):
	a.extra={"enh":0,"enh_n":0,"enh_hp":0,"balls":[],"charges":0}

func _pide_target(a):
	var best=null
	var best_ang=0.95
	for b in near(a.p,560.,a):
		if not visible(a,b) or not clear_line(a.p,b.p): continue
		var ang=absf(a.aim.angle_to(a.p.direction_to(b.p)))
		if ang<best_ang:
			best_ang=ang
			best=b
	if best!=null: return best
	var ally_best=null
	var ally_ang=0.5
	for b in players:
		if b.id!=a.id and allied(a.id,b.id) and b.dead<=0 and a.p.distance_to(b.p)<560.:
			var ang2=absf(a.aim.angle_to(a.p.direction_to(b.p)))
			if ang2<ally_ang:
				ally_ang=ang2
				ally_best=b
	if ally_best!=null: return ally_best
	return a

func _pide_add_cond(a,b,n):
	if allied(a.id,b.id):
		var st=int(b.extra.get("_cond",0))
		var base=float(b.extra.get("_cond_base",b.maxhp))
		var ns=mini(14,st+n)
		b.extra["_cond"]=ns
		b.extra["_cond_base"]=base
		b.extra["_cond_ally"]=true
		var newmax=roundi(base*(1.+0.14*ns))
		var d=newmax-b.maxhp
		b.maxhp=newmax
		b.hp=clampi(b.hp+d,1,b.maxhp)
	else:
		var st2=int(b.extra.get("_cond",0))
		b.extra["_cond"]=mini(14,st2+n)
		if not b.extra.get("_cond_ally",false): b.extra["_cond_ally"]=false

func _pide_clear_cond(b):
	var st=int(b.extra.get("_cond",0))
	if b.extra.get("_cond_ally",false) and b.extra.has("_cond_base"):
		var base=roundi(float(b.extra["_cond_base"]))
		b.maxhp=base
		b.hp=clampi(b.hp,1,b.maxhp)
	b.extra["_cond"]=0
	b.extra.erase("_cond_ally")
	b.extra.erase("_cond_base")
	return st

func _pide_zap(a,b,ratio,st):
	if allied(a.id,b.id):
		if b.safe<=0 and b.dodge<=0: damage(a,b,1,"allyzap")
	else:
		damage(a,b,roundi(122.*ratio),"zap")
	effects.append([a.p,0.16,0,PIDE,0.16,b.p])
	if not (b.safe>0 or b.dodge>0): _pide_add_cond(a,b,st)
	fx(b.p,42,PIDE,0.18)

func _pide_enhanced(a,b):
	var x=a.extra
	var st=int(x.enh_n)
	if allied(a.id,b.id):
		b.shield+=float(x.enh_hp)
		for k in st: x.balls.append(elapsed+14.)
		if b.safe<=0 and b.dodge<=0:
			damage(a,b,1,"allyzap")
			damage(a,b,1,"allyzap")
		effects.append([a.p,0.2,0,PIDE,0.2,b.p])
		fx(b.p,92,PIDE,0.35)
	else:
		for k in 2+st: damage(a,b,roundi(122.*0.72),"enh")
		effects.append([a.p,0.2,0,PIDE,0.2,b.p])
		fx(b.p,86,PIDE,0.3)
	x.enh=0
	x.enh_n=0
	x.enh_hp=0

func pide_cast(a,i):
	var x=a.extra
	var b=_pide_target(a)
	if b==null: return false
	if i==0:
		if int(x.enh)>0:
			_pide_enhanced(a,b)
			a.cd[0]=maxf(a.cd[0],0.5)
		else:
			_pide_zap(a,b,1.0,1)
			a.cd[0]=0.9
	elif i==1:
		var before_max=int(b.maxhp)
		var st=_pide_clear_cond(b)
		var gained=maxi(0,before_max-int(b.maxhp))
		if st<=0:
			# 消耗失败：立即获得 1 次额外释放机会（不进 14 秒冷却）并强制叠 1 层导电。
			_pide_add_cond(a,b,1)
			a.cd[1]=0.0
			fx(b.p,64,PIDE)
		else:
			x.enh=1
			x.enh_n=st
			# 记录消耗前这些导电层实际提供的最大生命增量，而非清层后整条最大生命。
			x.enh_hp=gained
			x.charges=mini(30,int(x.charges)+st)
			a.cd[1]=14.
			fx(b.p,84,PIDE)
	else:
		if int(x.charges)<14: return false
		x.charges=int(x.charges)-14
		if allied(a.id,b.id):
			b.extra["_oc"]=int(b.extra.get("_oc",0))+1
			b.extra["_oc_t"]=elapsed+14.
		else:
			b.extra["_para_n"]=int(b.extra.get("_para_n",0))+1
			b.extra["_para_stacks"]=int(b.extra.get("_para_stacks",0))+1
			b.extra["_para"]=elapsed+14.
		fx(b.p,96,PIDE,0.4)
		a.cd[2]=0.8
	return true

func _pide_step(a,dt):
	var x=a.extra
	var live=[]
	for e in x.balls:
		if float(e)>elapsed: live.append(e)
	x.balls=live
	a.info="导电强化 ×%d"%int(x.enh_n) if int(x.enh)>0 else "充能 %d / 30"%int(x.charges)

func late_step(a,dt,cmd=null):
	if a.hero==TRI: _tri_step(a,dt)
	elif a.hero==PIDE: _pide_step(a,dt)
	elif a.hero==DIRTY: _dirty_step(a,dt,cmd)

# ── 21 号 黑心腐竹脏小豆：画饼普攻、15 秒傀儡鞭（10 秒自动傀儡）与大运冲撞 ──
func _dirty_init(a):
	a.extra={"combo":0,"last":-10.0,"tick":0.0,"power":false,"stock":0.0,"counter":0,"echo":0,"bonus":0,
		"marks":[0,0,0,0,0,0],"debt":[0,0,0,0,0,0],"phase":0,"until":0.0,"back":0.0,"swap":false,
		"guard":0.0,"protection":0.0,"_truck_dir":Vector2.RIGHT,"_truck_hit":{},
		"_puppet":0.0,"_puppet_by":-1,"_flat":0.0,"_fly":0.0,"_fly_t0":0.0,"_fly_h":0.0}

# 傀儡自动控制：朝服主的敌人靠近并用画饼普攻攻击场上其他玩家，不改动其原技能冷却。
func _puppet_input(a):
	var master=int(a.extra.get("_puppet_by",-1))
	if master<0: master=a.id
	var best=null
	var best_d=1.0e12
	for b in players:
		if b.id==a.id or b.dead>0 or b.ghost>0 or b.alt>44.0: continue
		if b.id==master: continue
		var d=a.p.distance_squared_to(b.p)
		if d<best_d:
			best_d=d
			best=b
	if best==null:
		var roam=a.aim if a.aim!=Vector2.ZERO else Vector2.RIGHT
		return [roam*0.45,roam,0]
	var dir=a.p.direction_to(best.p)
	var dist=sqrt(best_d)
	var step=dir*clampf((dist-165.)/65.,-1.,1.)+dir.orthogonal()*sin(elapsed*2.6+a.id)*0.45
	return [step,dir,1 if dist<430. else 0]

func _segment_near(a,b,p,r):
	var ab=b-a
	var rr=r*r
	if ab.length_squared()<0.0001: return a.distance_squared_to(p)<=rr
	var t=clampf((p-a).dot(ab)/ab.length_squared(),0.0,1.0)
	return (a+ab*t).distance_squared_to(p)<=rr

func _dirty_truck_bump(a,b,dir):
	if rng.randf()<0.5:
		b.extra["_fly_t0"]=elapsed
		b.extra["_fly"]=elapsed+0.72
		b.extra["_fly_h"]=114.0+rng.randf_range(-8.0,14.0)
		b.stun=maxf(b.stun,0.55)
		b.windup=0.0
		b.charge=0.0
		knock(b,dir.normalized()*195.0+dir.orthogonal()*rng.randf_range(-55.0,55.0))
		fx(b.p,86,DIRTY,0.32)
		effects.append([b.p,0.42,0,DIRTY,0.42,"launch"])
	else:
		b.extra["_flat"]=elapsed+2.4
		b.flat=2.4
		b.stun=maxf(b.stun,0.9)
		b.rooted=maxf(b.rooted,1.4)
		b.windup=0.0
		b.charge=0.0
		fx(b.p,88,DIRTY,0.32)
		effects.append([b.p,0.55,0,DIRTY,0.55,"flatten"])

func dirty_cast(a,i):
	var x=a.extra
	if i==0:
		var s=shoot(a,a.aim,760.0,102.0,560.0,"pancake",DIRTY_PANCAKE_R,a.p+a.aim*(DIRTY_PANCAKE_R+24.0))
		s[8]["spin"]=0.0
		a.cd[0]=0.62
		fx(a.p+a.aim*48.0,38,DIRTY,0.18)
		return true
	elif i==1:
		a.cd[1]=15.0
		var hits=_cone(a,205.0,0.35)
		for b in hits:
			var valid=b.dead<=0 and b.ghost<=0 and b.safe<=0 and b.dodge<=0
			damage(a,b,108.0,"whip")
			if valid and b.dead<=0 and b.ghost<=0:
				b.extra["_puppet"]=elapsed+DIRTY_PUPPET_TIME
				b.extra["_puppet_by"]=a.id
				b.puppet=DIRTY_PUPPET_TIME
				b.puppet_by=a.id
				b.windup=0.0
				fx(b.p,84,DIRTY,0.38)
				effects.append([a.p,0.36,0,DIRTY,0.36,b.p])
		fx(a.p+a.aim*76.0,70,DIRTY,0.28)
		return true
	else:
		if a.ult>0.0 or a.dead>0.0: return false
		var dir=a.aim.normalized() if a.aim!=Vector2.ZERO else Vector2.RIGHT
		a.ult=DIRTY_TRUCK_TIME
		a.cd[2]=24.0
		a.stun=0.0
		a.slow=0.0
		x["_truck_dir"]=dir
		x["_truck_hit"]={}
		for o in _owned(a,"truck"): o.ttl=0.0
		var truck=obj(a,"truck",a.p,1.3,62.0)
		truck.dir=dir
		truck.stage=1
		fx(a.p,100,DIRTY,0.35)
		return true

func _dirty_step(a,dt,cmd=null):
	a.info="大运冲撞" if a.ult>0.0 else "画饼 / 傀儡鞭"
	if a.ult>0.0 and a.dead<=0.0:
		a.stun=0.0
		a.slow=0.0
		a.moving=false
		var x=a.extra
		var steer=cmd[0] if cmd!=null and cmd.size()>0 else Vector2.ZERO
		var dir=x.get("_truck_dir",a.aim)
		# 大运行驶中跟随玩家的移动输入改变车头与冲撞方向；松开方向键则保持当前方向。
		if steer.length_squared()>0.01:
			dir=steer.normalized()
			x["_truck_dir"]=dir
			a.aim=dir
			a.cast_aim=dir
		if dir==Vector2.ZERO: dir=a.aim if a.aim!=Vector2.ZERO else Vector2.RIGHT
		dir=dir.normalized()
		var before=a.p
		var stepv=dir*760.0*dt
		move_player(a,stepv)
		if a.alt>0.0: a.alt=move_toward(a.alt,0.0,520.0*dt)
		var hit=x["_truck_hit"]
		for b in players:
			if allied(a.id,b.id) or b.dead>0 or b.ghost>0 or b.alt>44.0: continue
			if hit.has(b.id): continue
			if _segment_near(before,a.p,b.p,82.0) or a.p.distance_squared_to(b.p)<=82.0*82.0:
				hit[b.id]=true
				var valid=b.safe<=0.0 and b.dodge<=0.0
				damage(a,b,190.0,"truck")
				if valid and b.dead<=0 and b.ghost<=0:
					_dirty_truck_bump(a,b,dir)
		var truck=null
		for o in _owned(a,"truck"):
			truck=o
			break
		if truck==null:
			truck=obj(a,"truck",a.p,1.4,62.0)
		truck.p=a.p
		truck.dir=dir
		truck.stage=1
		truck.ttl=maxf(0.08,a.ult+0.06)
		if before.distance_to(a.p)<stepv.length()*0.35:
			a.ult=0.0
			truck.ttl=0.08
			blast(a.p,88,DIRTY)
			fx(a.p,100,DIRTY,0.3)
	else:
		for o in _owned(a,"truck"):
			if o.ttl>0.12: o.ttl=0.10
