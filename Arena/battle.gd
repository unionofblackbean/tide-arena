extends "res://duo.gd"

const TIMERS=["safe","reveal","hit","slow","stun","blind","ult","weaken","dodge","mist","bug","lag","buff","paving","drag","locked","rooted"]
const PUBLIC=["id","hero","k","d","a","damage","bot"]
const FULL=["p","aim","hp","maxhp","dead","shield","safe","hit","reveal","ult","buff","moving","action","time","seq","hitseq","ghost","stun","form","locked","lock_id","rooted"]
var rng=RandomNumberGenerator.new()
var history=[[],[],[],[],[],[]]
var accumulator=0.0
# 助攻：死亡前 8 秒内造成实际生命伤害的同队角色各记一次。
const ASSIST_WINDOW=8.0
var contrib=[{},{},{},{},{},{}]
# 睡大觉的幽灵在真实死亡瞬间冻结贡献记录，避免游荡期间重新计时。
var ghost_contrib={}

func _init(ids=[0,1,2,3,4,5]):
	for i in 6:
		var a=dict_player(i,ids[i] if i<ids.size() else i)
		players.append(a)
		init_hero(a)

func init_hero(a):
	if a.hero<8:
		kit_init(a)
	else:
		a.extra={"combo":0,"last":-10.0,"tick":0.0,"power":false,"stock":0.0,"counter":0,"echo":0,"bonus":0,"marks":[0,0,0,0,0,0],"debt":[0,0,0,0,0,0],"phase":0,"until":0.0,"back":0.0,"swap":false,"guard":0.0,"protection":0.0}
		if a.hero in [8,REMI]: a.charges=3
		if a.hero==13: a.charges=20


func snapshot(i):
	var roster=[]
	for b in players:
		var d={}
		for k in PUBLIC: d[k]=b[k]
		d.dead=b.dead if b.dead>0 else -1.0
		if b.id==i or left<=0 or visible(players[i],b):
			for k in FULL: d[k]=b[k]
			if b.id==i:
				for k in ["cd","energy","charges","info","blind","mist","bug","lag","slow","weaken"]: d[k]=b[k]
		roster.append(d)
	var scenery=[]
	for o in objects:
		if o.type in ["void","burn","blood"] and roster[o.id].dead<0: continue
		scenery.append([o.id,o.type,o.p,o.r,o.get("stage",1),o.get("hp",0),snappedf(o.age,.05) if o.type in ["drop","plan","site","slam"] else 0.])
	return [left,roster,shots,effects,scenery]

func damage(a,b,n,kind="a"):
	if allied(a.id,b.id) or b.dead>0 or b.ghost>0 or b.safe>0 or b.dodge>0 or n<=0: return 0
	if b.weaken>0: n*=1.25
	if b.hero==KANA and b.ult>0: n*=.74
	if a.hero==KANA and a.ult>0 and kind=="a": n*=1.3
	if a.hero==REMI and b.lock_id==a.id and b.locked>0 and kind in ["print","stamp"]: n*=1.15
	# FFA tuning after full-length bot matches.
	if kind!="reflect":
		n*=[1.03,0.95,1.0,1.07,0.91,0.86,1.06,1.0,0.97,1.12,1.12,1.04,1.08,1.11,1.12,1.0,1.06,1.,1.][a.hero]
	if kind!="reflect":
		if b.hero<8: n=kit_defend(a,b,n,kind)
		elif (b.hero in [9,10] and b.ult>0) or (b.hero==12 and b.extra.guard>elapsed):
			var val=550 if b.hero==10 else n
			if b.hero!=12: b.ult=0
			fx(b.p,115,b.hero)
			damage(b,a,val,"reflect")
			return 0
		elif b.hero==12 and b.buff>0 and b.extra.protection<=elapsed:
			b.extra.protection=elapsed+2.0
			return 0
	if n<=0: return 0
	var blocked_dmg=minf(n,b.shield)
	b.shield-=blocked_dmg
	var dealt=mini(b.hp,roundi(n-blocked_dmg))
	b.hp-=dealt
	a.damage+=dealt
	# 只有真正扣到生命值才算进助攻贡献；护盾完全吸收时 dealt 为 0。
	if dealt>0 and a.id!=b.id:
		contrib[b.id][a.id]=elapsed
	b.hit=0.13
	b.hitseq+=1
	if kind!="reflect":
		if a.hero<8: kit_hit(a,b,dealt,kind)
		elif a.hero==8 and kind=="a": a.cd[2]=maxf(0,a.cd[2]-2)
		elif a.hero==13 and kind=="a" and a.ult<=0: _gain(a,3.5)
		elif a.hero==14 and kind=="e": _gain(a,50)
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
	b.ghost=0
	b.d+=1
	if not allied(a.id,b.id):
		a.k+=1
		if a.hero<8: kit_kill(a,b)
	fx(b.p,105,b.hero,0.5)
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
		for i in 3: a.cd[i]=maxf(0,a.cd[i]-dt*(0.6 if a.weaken>0 and a.slow>0 else 1.0))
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
		var cmd=bot_input(a) if a.bot else inputs[a.id]
		a.mult=1.0
		a.hold=bool(cmd[2]&1)
		a.moving=cmd[0].length_squared()>0.01 and a.stun<=0
		if a.hero<8: kit_step(a,dt)
		elif a.hero>=KANA: duo_step(a,dt)
		else: step_special(a,dt)
		if a.stun>0 or a.dead>0: continue
		if a.lag>0 and int(a.lag*5)%5==0: continue
		if a.rooted>0: a.moving=false
		if a.drag>0 and a.slow<=0: a.mult*=.8
		if a.moving:
			move_player(a,cmd[0].limit_length()*a.speed*a.mult*dt*(0.65 if a.slow>0 else 1.0))
			a.walk+=dt*16
		a.distance=cmd[1].length()*495 if cmd[1]!=Vector2.ZERO and not a.bot else -1.
		if a.hero==KANA and a.buff>0: a.aim=a.extra.parry
		elif cmd[1]!=Vector2.ZERO: a.aim=cmd[1].normalized()
		elif cmd[2]:
			var nearest=target(a)
			if nearest!=null: a.aim=a.p.direction_to(nearest.p)
			elif a.moving: a.aim=cmd[0].normalized()
		for i in [2,1,0]:
			if cmd[2] & (1<<i) and a.cd[i]<=0:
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

func cast(a,i):
	var ok=kit_cast(a,i) if a.hero<8 else special(a,i)
	if not ok: return false
	if i==0 and a.hero in [0,1,2,4,5,7,9,12,14,16,KANA]: blade_buildings(a)
	a.safe=0
	a.reveal=0.0 if a.hero==10 and i==2 else 1.1
	a.action=i+2
	a.time=0
	a.seq+=1
	if i>0: fx(a.p,70+i*14,a.hero)
	return true

func advance(s,dt):
	var a=players[s[2]]
	if a.hero<8: kit_projectile(s,dt)
	if s[6]=="print" and s[8].focus>=0:
		var b=players[s[8].focus]
		if b.dead<=0: s[1]=s[0].direction_to(b.p)*26*TILE
	var end=s[0]+s[1]*dt
	s[4]-=dt
	if s[4]<=0 or not Rect2(Vector2.ZERO,SIZE).has_point(end) or (not s[8].get("lob",false) and not clear_line(s[0],end)):
		if s[6]=="print": build(a,"scrap",s[0])
		return true
	s[0]=end
	if wall_shot(a,s): return true
	if intercept(s,end): return false

	if a.hero==11 and s[6]=="bean" and s[4]<0.45:
		for k in 5: shoot(a,s[1].rotated((k-2)*0.12),770,s[5]*0.24,320,"code",25,end)
		return true
	if kit_block(s): return true
	for b in players:
		if allied(b.id,a.id) or b.dead>0 or b.safe>0 or b.ghost>0 or end.distance_squared_to(b.p)>s[7]*s[7]: continue
		if s[8].has(b.id): continue
		s[8][b.id]=true
		if a.hero==12 and s[6]=="debt":
			a.extra.debt[b.id]+=int(s[5])
			fx(b.p,52,12)
		else:
			damage(a,b,b.maxhp*0.05 if a.hero==15 else s[5],"a" if a.hero==15 else s[6])
			if a.hero<8: kit_impact(a,b,s)
			elif s[6]=="print": print_hit(a,b,s)
			elif a.hero==11:
				a.extra.marks[b.id]+=1
				if a.extra.marks[b.id]>=5:
					damage(a,b,96,"compile")
					fx(b.p,95,11)
					a.extra.marks[b.id]=0
				burn(a,b,2,12)
			elif a.hero==14:
				b.slow=1.4
				if s[6]=="q":
					b.stun=1.25
					fx(b.p,96,14)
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
	elif o.type=="rain" and o.ttl<=0: _area(a,o.p,88,70,"q")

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
			if x.until>0 and elapsed>=x.until:
				x.until=0
				beam(a,false)
			a.info="超载 ×%d"%a.charges+("  强化" if x.power else "")
		10:
			if a.ult<=0: _gain(a,dt*2.0)
			a.info="成长 %d 阶"%int(elapsed/30)
		11:
			if a.ult>0 and elapsed>=x.tick:
				x.tick=elapsed+(0.55 if x.bonus>0 else 1.0)
				for b in near(a.p,2300,a):
					obj(a,"rain",b.p,0.43,88)
					b.lag=0.6
			a.info="祖传代码 %d / 5"%x.counter
		12:
			if a.buff>0:
				a.mult=1.25
				if elapsed>=x.tick:
					x.tick=elapsed+0.8
					_area(a,a.p,150,44 if a.ult>0 else 26,"dragon")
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

func beam(a,powered):
	var r=54 if powered else 29
	var count=0
	var end=a.p
	for i in 255:
		var p=end+a.aim*9
		if not Rect2(Vector2.ZERO,SIZE).has_point(p) or not clear_line(end,p): break
		end=p
	for b in near(a.p,2100,a):
		var delta=b.p-a.p
		if not clear_line(a.p,b.p) or delta.dot(a.aim)<0: continue
		if absf(delta.cross(a.aim))<r+(125 if a.ult>0 else 0):
			damage(a,b,372 if powered else 265)
			effects.append([a.p,0.18,0,a.hero,0.18,b.p])
			count+=1
			if a.ult<=0: break
	if count==0: effects.append([a.p,0.14,0,a.hero,0.14,end])

func special(a,i):
	if a.hero==KANA: return sword(a,i)
	if a.hero==REMI: return printer(a,i)
	var x=a.extra
	match a.hero:
		8:
			if i==0:
				if x.power: beam(a,true)
				else: x.until=elapsed+0.45
				x.power=false
				a.cd[0]=1.12
			elif i==1:
				if a.charges<=0 or x.power: return false
				a.charges-=1
				x.power=true
				a.buff=2
				a.cd[1]=0.25
			else:
				a.ult=8
				a.shield=490
				a.cd[2]=40
		9:
			if i==0:
				for b in _cone(a,162,-0.05): damage(a,b,166)
				a.cd[0]=0.58
			elif i==1:
				dash(a,Vector2(156,156))
				a.cd[1]=4
			else:
				a.ult=3
				a.cd[2]=13
		10:
			if i==0:
				dash(a,a.aim*120)
				a.cd[0]=0.82
			elif i==1:
				_area(a,a.p,210,roundi(201*pow(1.15,int(elapsed/30))))
				a.cd[1]=1.12
			else:
				if a.energy<100: return false
				a.energy=0
				a.ult=9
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
				a.ult=6
				a.cd[2]=28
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
					_area(a,a.p,150,95)
			else:
				if a.energy<15 or a.buff<=0 or a.ult>0: return false
				a.energy-=15
				a.ult=8
				a.buff=8
				a.shield+=125
				_area(a,a.p,150,175,"q")
		13:
			if i==0:
				if a.charges<=0: return false
				a.charges-=1
				x.last=elapsed
				shoot(a,a.aim.rotated(rng.randf_range(-0.075,0.075)),840,48,418)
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
				shoot(a,a.aim,765,206,556,"e",44)
				a.cd[1]=3.2
			else:
				if a.energy<100: return false
				a.energy=0
				shoot(a,a.aim,850,515,575,"q",67)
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
