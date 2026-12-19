extends "res://core.gd"

# Timers in extra use absolute simulation time. Roster indices are stable per seat.
func kit_init(a):
	a.extra={}
	a.charges=0
	match a.hero:
		1: a.extra.flight=false
		2:
			a.charges=3
			a.extra={ "faces":[0,0,0,0,0,0],"stacks":[0,0,0,0,0,0],"offense":[0,0,0,0,0,0],
				"expiry":[0.,0.,0.,0.,0.,0.],"gaze":[0.,0.,0.,0.,0.,0.],"round":0,"swing":0,
				"rush":0.,"returning":0.,"voided":false }
			a.rescue=a.get("rescue",15.)
		4: a.extra={"combo":0,"last":-5.,"pool":0.,"blood":Vector2.ZERO}
		5: a.extra={"good":0,"evil":0,"marks":[0.,0.,0.,0.,0.,0.],"power":0.,"bonus":0.,"god":false}
		6:
			a.charges=3
			a.extra.focus=-1
		7:
			a.shield=260
			a.extra={"hurt":-8.,"won":false,"weak":0.,"loose":false}

func _gain(a,n):
	if a.hero==2: n*=0.08 if a.ult>0 else 0.34
	a.energy=clampf(a.energy+n,0,100)

func _stock(a,dt):
	if a.charges>=3:
		a.extra.rest=5.
		return
	a.extra.rest=a.extra.get("rest",5.)-dt
	if a.extra.rest<=0:
		a.charges+=1
		if a.charges==1: a.cd[1]=0.
		a.extra.rest=5.
	if a.charges==0 and a.ult<=0:
		a.cd[1]=a.extra.rest

func _area(a,p,r,n,kind="e"):
	fx(p,r,a.hero)
	for b in near(p,r,a):
		damage(a,b,n,kind)

func _cone(a,r,cosine=0.15):
	var hits=[]
	for b in near(a.p,r,a):
		if b.get("alt",0.0)>44.0: continue
		if (a.p.distance_to(b.p)<36 or a.aim.dot(a.p.direction_to(b.p))>=cosine) and clear_line(a.p,b.p):
			hits.append(b)
	return hits

# 技能索敌辅助：只在准星附近存在可见且无遮挡的合适目标时微调方向；手动瞄准优先。
func _assist(a,dir,deg=9.0,radius=640.0):
	# 每个候选都与玩家最初的瞄准方向比较夹角，避免被前一个候选带偏。
	var base=dir.normalized()
	if base==Vector2.ZERO: return dir
	var best_dir=base
	var best=deg_to_rad(deg)
	for b in near(a.p,radius,a):
		if not visible(a,b) or not clear_line(a.p,b.p): continue
		var d=a.p.direction_to(b.p)
		var ang=absf(base.angle_to(d))
		if ang<best:
			best=ang
			best_dir=d
	return best_dir

func _assist_target(a,dir,radius,spread=0.9):
	var best=null
	var best_ang=spread
	for b in near(a.p,radius,a):
		if not visible(a,b) or not clear_line(a.p,b.p): continue
		var ang=absf(dir.angle_to(a.p.direction_to(b.p)))
		if ang<best_ang:
			best_ang=ang
			best=b
	return best

func _place(a,p):
	# Resolve the final point against walls, allowing a teleport across a wall.
	var v=p-a.p
	if barrier_blocks(a,a.p,p): return
	for i in range(12,-1,-1):
		var origin=a.p
		move_player(a,v*(i/12.))
		if a.p.distance_to(origin+v*(i/12.))<3: return
		a.p=origin

func _spawn_point(a,d):
	var from=a.p
	_place(a,from+a.aim*d)
	var result=a.p
	a.p=from
	return result

func _closest(a,p,r,except_id=-1):
	var best=null
	for b in near(p,r,a):
		if b.id!=except_id and visible(a,b) and clear_line(p,b.p) and (best==null or p.distance_squared_to(b.p)<p.distance_squared_to(best.p)):
			best=b
	return best

func _owned(a,type):
	var found=[]
	for o in objects:
		if o.id==a.id and o.type==type and o.ttl>0: found.append(o)
	return found

func kit_cast(a,i):
	if i==2 and a.hero in [1,2,4,5,7]:
		if a.energy<100 or a.ult>0: return false
		a.energy=0
		a.cd[2]=0.5
	match a.hero:
		0:
			if i==0:
				a.cd[0]=0.5
				for b in _cone(a,120,-0.15): damage(a,b,139)
				fx(a.p+a.aim*68,53,0)
			elif i==1:
				var eggs=_owned(a,"egg")
				if eggs.size()>=3: eggs.front().ttl=0
				obj(a,"egg",_spawn_point(a,68),16.,28.)
				a.cd[1]=5.
			else:
				a.ult=2.1
				a.extra.counter=elapsed
				a.cd[2]=16.
		1:
			if i==0:
				if a.ult>0:
					_fire_missile(a)
					a.cd[0]=0.72
				else:
					var close=_cone(a,120,-.25)
					if close.is_empty() and a.pose==0:
						var nearby=_closest(a,a.p,116.)
						if nearby!=null and nearby.alt<=44.:
							a.aim=a.p.direction_to(nearby.p)
							a.cast_aim=a.aim
							close=[nearby]
							a.pose=1
					if not close.is_empty():
						for b in close: damage(a,b,156)
						a.cd[0]=0.55
						fx(a.p+a.aim*70,54,1)
					elif a.pose==0:
						var s=shoot(a,a.aim,730,160,535,"basketball",33,a.p+a.aim*35)
						s[8].bounce=3
						s[8].lob=true
						a.cd[0]=0.78
					else: a.cd[0]=.55
			elif i==1:
				var raid=obj(a,"raid",a.p,1.95,105.)
				raid.dir=a.aim
				raid.index=0
				a.cd[1]=14.
			else:
				a.ult=8.
				a.extra.flight=true
				a.shield=320
				a.cd[0]=0.
				a.cd[2]=0.5
				a.extra.pylon=1
		2: return _frame_cast(a,i)
		3:
			if i==0:
				shoot(a,a.aim,755,137 if a.ult>0 else 102,525,"flame",28,a.p+a.aim*35)
				a.cd[0]=0.38
			elif i==1:
				var o=obj(a,"fire",_spawn_point(a,300),3.8,147.)
				o.next=0.28
				a.cd[1]=6.
			else:
				a.ult=6.
				a.cd[1]=0.
				a.cd[2]=20.
		4: _blood_cast(a,i)
		5: _planner_cast(a,i)
		6:
			if i==0:
				shoot(a,a.aim,750,98,540,"yarn",28,a.p+a.aim*32)
				a.cd[0]=0.43
			elif i==1:
				if a.charges<1: return false
				a.charges-=1
				a.cd[1]=.65
				var p=_spawn_point(a,256)
				for cat in _owned(a,"cat"):
					if p.distance_to(cat.p)<88:
						cat.ttl=0
						var center=(p+cat.p)/2
						_area(a,center,159,270)
						blast(center,159,6)
						return true
				obj(a,"cat",p,13.,31.)
			else:
				var cats=_owned(a,"cat")+_owned(a,"light")
				if cats.is_empty(): cats.append(obj(a,"tiger",a.p-a.aim*62.,8.,31.))
				for n in cats.size():
					var cat=cats[n]
					cat.type="tiger"
					cat.ttl=8.
					cat.power=52.
					cat.slot=n
					cat.count=cats.size()
					cat.next=cat.age+.18+n*.14
				a.cd[2]=18.
				a.ult=8.
		7: return _collar_cast(a,i)
	return true

func target_id(a):
	var b=target(a)
	return b.id if b!=null else -1

func _fire_missile(a):
	var x=a.extra
	x.pylon=-int(x.get("pylon",1))
	var dir=a.aim
	var lock=null
	var score=INF
	for b in near(a.p,840.,a):
		if b.alt>44. or b.ghost>0 or b.stealth: continue
		var rank=a.p.distance_to(b.p)-160.*dir.dot(a.p.direction_to(b.p))
		if rank<score:
			score=rank
			lock=b
	var start=a.p+dir*36+dir.orthogonal()*x.pylon*46.
	var goal=lock.p if lock!=null else a.p+dir*610.
	_rocket(a,start,goal,maxf(60.,a.alt),250.,lock.id if lock!=null else -1)

func _rocket(a,start,goal,height,power,lock=-1,kind="missile"):
	goal=goal.clamp(Vector2.ONE*12,SIZE-Vector2.ONE*12)
	var s=shoot(a,start.direction_to(goal),775.,power,1200.,kind,24.,start)
	s[8]={"guide":lock,"tx":goal,"alt":height,"height":height}

func _rocket_step(a,s,dt):
	var x=s[8]
	if x.guide>=0:
		var b=players[x.guide]
		if b.dead<=0 and b.alt<=44. and not b.stealth: x.tx=b.p
	var dir=s[0].direction_to(x.tx)
	s[1]=dir*775.
	s[0]=s[0].move_toward(x.tx,775.*dt)
	x.alt=maxf(8.,minf(x.alt,x.height*s[0].distance_to(x.tx)/300.))
	s[4]-=dt
	if s[0].distance_squared_to(x.tx)>.01 and s[4]>0.: return false
	var radius=82. if s[6]=="missile" else 54.
	for b in near(s[0],radius,a):
		if b.alt>44.: continue
		var falloff=lerpf(1.,.4,b.p.distance_to(s[0])/radius)
		damage(a,b,s[5]*falloff,s[6] if s[6]=="missile" else "e")
	blast(s[0],radius,1)
	return true

func _frame_cast(a,i):
	var x=a.extra
	var b=target(a)
	if i==0:
		var close=_cone(a,166)
		if not close.is_empty():
			x.swing=(x.swing+1)%4
			for enemy in close:
				damage(a,enemy,[62,30,35,43][x.swing])
				if x.swing==0: enemy.stun=maxf(enemy.stun,0.16)
			fx(a.p+a.aim*86,72,2)
		if close.is_empty() or a.ult>0:
			x.round+=1
			var s=shoot(a,a.aim,810,62 if x.round%5==0 else 35,660,"a",28,a.p+a.aim*36)
			s[8].guide=target_id(a)
			s[8].orb=x.round%5==0
		var factor=1.0
		if a.hp<0.5*a.maxhp: factor+=0.18
		if x.rush>elapsed: factor+=0.17
		if a.ult>0: factor+=0.22
		a.cd[0]=0.265/factor
		for o in _owned(a,"echo"):
			shoot(a,a.aim,720,11,345,"echo",25,o.p)
	elif i==1:
		if a.ult<=0:
			if a.charges<1: return false
			a.charges-=1
		a.stun=0.
		a.slow=0.
		a.dodge=0.08
		obj(a,"echo",a.p,1.7,30.)
		var p=a.p+a.aim*350
		if b!=null and a.p.distance_to(b.p)<490:
			for f in 4:
				if not (x.faces[b.id] & (1<<f)):
					p=b.p+Vector2.RIGHT.rotated(f*PI/2)*73
					break
		_place(a,p)
		if b!=null: a.aim=a.p.direction_to(b.p)
		fx(a.p,123,2)
		for enemy in near(a.p,123,a):
			var n=x.stacks[enemy.id]
			x.stacks[enemy.id]=0
			x.rest=x.get("rest",5.)-n*0.21
			enemy.stun=maxf(enemy.stun,0.26 if n==5 else 0.05)
			damage(a,enemy,32+n*8+maxf(0,enemy.maxhp-enemy.hp)*0.026,"e")
			heal(a,6)
			x.rush=elapsed+2.
		a.cd[1]=1.45
	else:
		a.ult=4.
		x.voided=true
		a.slow=0.
		a.charges=3
		a.cd[1]=0.
		heal(a,50)
		for enemy in near(a.p,600,a):
			x.gaze[enemy.id]=elapsed+6.
			x.stacks[enemy.id]=5
			x.expiry[enemy.id]=elapsed+5.
			damage(a,enemy,120,"q")
		obj(a,"void",a.p,4.,235.)
	return true

func _blood_cast(a,i):
	var x=a.extra
	if i==0:
		x.combo=0 if elapsed-x.last>1.2 else (x.combo+1)%4
		a.form=x.combo
		x.last=elapsed
		if x.combo==2: dash(a,a.aim*87)
		var scale=1.+0.42*(1.-float(a.hp)/a.maxhp)
		if a.ult>0: scale*=1.24
		for b in _cone(a,147,-1.1 if x.combo==3 else 0.05):
			damage(a,b,[59,64,89,128][x.combo]*scale)
			if x.combo==3: knock(b,a.p.direction_to(b.p)*83)
		var haste=1.3 if a.ult>0 else 1.
		if x.pool>elapsed and a.p.distance_to(x.blood)<190: haste+=0.4
		a.cd[0]=0.52/haste
		fx(a.p if x.combo==3 else a.p+a.aim*84,145 if x.combo==3 else 65,4)
	elif i==1:
		var cost=mini(a.hp-1,roundi(a.hp*0.10))
		var low=a.hp<a.maxhp*0.5
		a.hp-=cost
		a.shield=cost*(1.75 if low else 1.3)
		x.pool=elapsed+3.
		x.blood=a.p
		obj(a,"blood",a.p,3.,190.)
		for b in near(a.p,190,a):
			damage(a,b,cost*(2.3 if low else 1.45),"e")
			x["bleed"+str(b.id)]=[elapsed+5.1,elapsed+1.,cost*0.15]
		a.cd[1]=8.
	else:
		a.ult=6.
		var field=obj(a,"blood",a.p,6.,305.)
		field.lost=maxi(0,a.maxhp-a.hp)
		field.next=1.
		x.finish=field.lost
		for b in near(a.p,305.,a): damage(a,b,field.lost*.16,"q")


func _planner_cast(a,i):
	var x=a.extra
	var factor=1.+0.02*floorf(x.evil/100.)+(x.bonus if x.power>elapsed else 0.)
	if i==0:
		var group=_cone(a,140)
		if not group.is_empty():
			for b in group:
				damage(a,b,(144+42*(group.size()-1)+(40 if x.marks[b.id]>elapsed else 0))*factor)
				x.evil=mini(999,x.evil+10)
			fx(a.p+a.aim*82,72,5)
			a.cd[0]=0.8
		else:
			var target_enemy=target(a)
			if a.ult>0:
				for b in players:
					if not allied(a.id,b.id) and b.dead<=0 and (target_enemy==null or a.aim.dot(a.p.direction_to(b.p))>a.aim.dot(a.p.direction_to(target_enemy.p))):
						target_enemy=b
			if target_enemy!=null:
				x.snake=[target_enemy.id,0,elapsed,factor]
			else:
				shoot(a,a.aim,825,83,575)
			a.cd[0]=0.6
	elif i==1:
		var max_count=6 if a.ult>0 else 3
		var existing=_owned(a,"cube")
		if existing.size()>=max_count: _detonate(a,existing.front())
		var c=obj(a,"cube",_spawn_point(a,425 if a.ult>0 else 228),1.25,44.)
		c.stored=0.
		c.stage=1
		c.fuse=1.25
		a.cd[1]=0.75 if a.ult>0 else (2. if absf(x.good-x.evil)<=100 else 4.)
	else:
		a.ult=6.5
		a.extra.god=true
		a.cd[1]=0.
		x.converted=x.evil
		x.reduction=floorf(x.good/100.)*0.015
		x.good=0
		x.evil=0
		for o in _owned(a,"cube"): o.stage=mini(3,o.stage+1)

func _detonate(a,c):
	if c.get("exploded",false): return
	c.exploded=true
	c.ttl=0.
	var factor=1.+floorf(a.extra.get("converted",0)/100.)*0.1
	var radius=190 if c.stage==3 else 145
	for b in near(c.p,radius,a):
		if b.alt<=44.: damage(a,b,130+mini(230,c.stored*factor),"cube")
	blast(c.p,radius,5)
	_gain(a,8.)

func kit_block(s):
	for c in objects:
		if c.type=="cube" and not allied(c.id,s[2]) and c.ttl>0 and c.p.distance_squared_to(s[0])<43*43:
			var a=players[c.id]
			if a.hero!=5 or a.dead>0: continue
			c.stored+=s[5]
			_gain(a,s[5]*0.009)
			if c.stored>=335: _detonate(a,c)
			return true
	return false

func _collar_cast(a,i):
	var x=a.extra
	if x.weak>elapsed or a.roll>0.: return false
	if i==0:
		var prey=target(a)
		if prey and a.p.distance_to(prey.p)>85 and a.aim.dot(a.p.direction_to(prey.p))>0.65:
			dash(a,a.aim*(43 if a.ult>0 else 58))
		for b in _cone(a,134,-0.18):
			damage(a,b,77 if a.ult>0 else 135)
		a.cd[0]=0.21 if a.ult>0 else 0.415
		fx(a.p+a.aim*64,54,7)
	elif i==1:
		a.cd[1]=5.
		a.roll=.42
		a.cast_aim=a.aim
		x.roll_pounce=a.ult>0.
		if not x.roll_pounce: a.dodge=.55
	else:
		a.ult=7.
		a.cd[1]=0.
		x.won=false
		x.loose=true
		var ring=obj(a,"ring",a.p,7.,34.)
		ring.dir=a.aim
		ring.left=a.shield
		ring.victims=[]
		a.shield=0.
	return true

func _finish_roll(a):
	if a.extra.get("roll_pounce",false):
		a.aim=a.cast_aim
		fx(a.p,164,7)
		for b in _cone(a,168,-.05):
			b.slow=maxf(b.slow,1.5)
			b.stun=maxf(b.stun,.27)
			var k="bleed"+str(b.id)
			var bleed=a.extra.get(k,[0,0,0])[2]
			damage(a,b,87+bleed*3,"e")
			if bleed>0.: blast(b.p,68.,7)
			a.extra.erase(k)
	else:
		for b in near(a.p,113.,a): b.slow=maxf(b.slow,.55)

func _bleeds(a):
	for b in players:
		var k="bleed"+str(b.id)
		if not a.extra.has(k): continue
		var mark=a.extra[k]
		if b.dead>0 or mark[0]<elapsed:
			a.extra.erase(k)
			continue
		if a.hero==7: b.reveal=maxf(b.reveal,0.15)
		if mark[1]<=elapsed:
			mark[1]+=1.
			damage(a,b,mark[2],"bleed")

func kit_step(a,dt):
	var x=a.extra
	if x.get("ui",0.)<=elapsed:
		x.ui=elapsed+0.12
		match a.hero:
			0: a.info="格挡中" if a.ult>0 else "奶蛋 ×%d"%_owned(a,"egg").size()
			1: a.info=("空中  %.1f 秒"%a.ult if a.ult>0 else ("落地收伞" if a.alt>2. else "近肘击  远投球"))
			2: a.info="终末解放" if a.ult>0 else "跃迁 ×%d"%a.charges
			3: a.info="燃尽  %.1f 秒"%a.ult if a.ult>0 else "火焰弹"
			4: a.info="不死领域" if a.ult>0 else "血刃  %d / 4"%(x.combo+1 if elapsed-x.last<=1.2 else 0)
			5: a.info="善 %d  恶 %d"%[x.good,x.evil]
			6: a.info="投猫 ×%d"%a.charges
			7: a.info="虚弱" if x.weak>elapsed else ("哈气  %.1f 秒"%a.ult if a.ult>0 else "圈盾  %d"%a.shield)
	if a.hero==2 or a.hero==6: _stock(a,dt)
	if a.hero==4 or a.hero==7: _bleeds(a)
	match a.hero:
		1:
			if a.ult>0:
				if a.cd[0]<=0.:
					_fire_missile(a)
					a.cd[0]=.72
				a.mult*=1.21
				a.stun=0.
				a.slow=0.
				if a.shield<=0: a.ult=0.
			if a.ult<=0 and x.flight:
				x.flight=false
				a.shield=0.
				a.dodge=0.42
		2:
			if x.returning>0 and x.returning<=elapsed:
				x.returning=0
				a.charges=3
				a.cd[1]=0.
				heal(a,a.maxhp*0.10)
			for b in players:
				if x.expiry[b.id]<elapsed or b.dead>0: x.stacks[b.id]=0
				if x.stacks[b.id]>=4: b.slow=maxf(b.slow,0.08)
			if a.ult>0:
				a.mult*=1.2
				a.stun=0.
			elif x.voided:
				x.voided=false
				var echoes=_owned(a,"echo").size()
				blast(a.p,326,2)
				for enemy in near(a.p,326,a):
					damage(a,enemy,168+echoes*18+maxf(0,enemy.maxhp-enemy.hp)*0.14,"q")
			if a.hp<a.maxhp*0.2: a.mult*=1.17
		3:
			if a.ult>0:
				a.cd[1]=maxf(0,a.cd[1]-1.35*dt)
				if elapsed>=x.get("fire_tick",0.):
					x.fire_tick=elapsed+.5
					for b in near(a.p,85.,a):
						if b.alt<=44.: damage(a,b,28.,"q")
		4:
			if x.pool+1.<elapsed: a.shield=0.
			if a.ult<=0 and x.has("finish"):
				for b in near(a.p,305.,a): damage(a,b,x.finish*0.11,"q")
				blast(a.p,180.,4)
				x.erase("finish")
				a.hp=maxi(a.hp,roundi(a.maxhp*0.1))
		5:
			_gain(a,dt*0.5)
			if a.ult>0:
				a.slow=0.
				a.stun=0.
			elif x.god:
				x.god=false
				for c in _owned(a,"cube"): _detonate(a,c)
				x.converted=0
			if x.has("snake"):
				var pulse=x.snake
				var b=players[pulse[0]]
				if b.dead>0 or (a.ult<=0 and not clear_line(a.p,b.p)):
					x.erase("snake")
				elif pulse[2]<=elapsed:
					pulse[1]+=1
					pulse[2]+=0.078
					damage(a,b,(38 if pulse[1]==6 else 16)*pulse[3],"snake")
					x.marks[b.id]=elapsed+5.
					x.evil=mini(999,x.evil+5)
					effects.append([a.p.lerp(b.p,pulse[1]/6.),.38,25,5,.38,"fangs",a.p.direction_to(b.p)])
					if pulse[1]>=6: x.erase("snake")
		7:
			if a.ult>0:
				a.mult*=1.33
			elif x.loose:
				x.loose=false
				x.weak=elapsed+(0.48 if x.won else 1.75)
				if not x.won: a.weaken=maxf(a.weaken,1.75)
			elif x.weak>elapsed:
				a.mult*=0.38
			else:
				if x.weak>0:
					a.shield=130.
					x.weak=0.
				if hidden(a) and not a.moving: _gain(a,5.*dt)
				if x.hurt+4.<elapsed: a.shield=minf(260.,a.shield+dt*34.)

func kit_defend(a,b,n,kind):
	var x=b.extra
	match b.hero:
		0:
			if b.ult>0:
				if x.counter<=elapsed:
					x.counter=elapsed+0.65
					if b.ult>=1.83:
						var s=shoot(b,b.p.direction_to(a.p),850,175,800,"parry")
						s[8].guide=a.id
					else:
						_place(b,a.p-a.aim*62.)
						b.aim=b.p.direction_to(a.p)
						if b.p.distance_to(a.p)<120 and clear_line(a.p,b.p):
							damage(b,a,108,"reflect")
							fx(a.p,65,0)
				return n*0.5
		1:
			# Q 期间离地后仅投射物/空中单位可命中；地面近战与常规弹道从机体下方穿过。
			if b.ult>0 and (b.get("alt",0.0)>44.0 or (kind=="a" and b.p.distance_to(a.p)<135)) and kind not in ["missile","reflect"]: return 0
		2:
			_offend(b,a,25 if kind=="a" else 40)
			if n>=b.hp+b.shield:
				if b.ult>0: return maxf(0,b.hp+b.shield-1)
				if b.rescue<=elapsed:
					x.returning=elapsed+0.6
					b.rescue=elapsed+55.
					b.stun=0.6
					b.dodge=0.65
					return maxf(0,b.hp+b.shield-1)
		4:
			n*=1.-(1.-float(b.hp)/b.maxhp)*0.16
			_gain(b,minf(n,b.hp)*50./b.maxhp)
			if b.ult>0: return minf(n,maxf(0,b.hp+b.shield-1))
		5:
			_gain(b,0.6)
			if b.ult>0: return n*(1.-x.reduction)*0.46
		7:
			x.hurt=elapsed
			if b.shield>0 and b.ult<=0 and x.weak<=elapsed: _gain(b,minf(n,b.shield)*0.19)
	return n

func _offend(a,b,amount):
	var x=a.extra
	x.offense[b.id]+=amount
	if x.offense[b.id]>=100:
		if x.gaze[b.id]<elapsed: _gain(a,12)
		x.gaze[b.id]=elapsed+6.
		x.offense[b.id]=0

func _frame_hit(a,b,n,kind):
	var x=a.extra
	var j=b.id
	_offend(a,b,10 if kind=="a" else 35)
	var gaze=x.gaze[j]>elapsed
	if gaze:
		x.gaze[j]=elapsed+6.
		b.reveal=maxf(b.reveal,1.)
	var side=roundi((a.p-b.p).angle()/(PI/2))&3
	x.faces[j]|=1<<side
	if a.ult>0: x.faces[j]|=1<<((side+1)%4)
	var ratio=0.055+(0.04 if gaze else 0.)+(0.055 if a.hp<a.maxhp*0.5 else 0.)
	heal(a,n*ratio)
	if kind=="a":
		x.stacks[j]=mini(5,x.stacks[j]+1)
		x.expiry[j]=elapsed+5.
		x.rest=x.get("rest",5.)-(0.17 if gaze else 0.075)
	_gain(a,2.7 if kind=="a" else 5)
	if x.faces[j]==15:
		x.faces[j]=0
		a.charges=mini(3,a.charges+1)
		a.cd[1]=minf(0.72,a.cd[1])
		_gain(a,9)
		heal(a,24)
		b.stun=maxf(b.stun,0.24)
		damage(a,b,40+b.maxhp*0.04,"reflect")
		fx(b.p,121,2)

func kit_hit(a,b,n,kind):
	if n<=0 or a.dead>0: return
	match a.hero:
		1:
			if a.ult<=0: _gain(a,n*0.055)
		2:
			if kind in ["a","e"]: _frame_hit(a,b,n,kind)
		3:
			if a.ult>0: a.cd[1]=maxf(0.,a.cd[1]-n*0.0035)
		4:
			if kind=="a":
				_gain(a,2.)
				var ratio=0.17 if a.hp<a.maxhp*0.3 else 0.075
				heal(a,n*minf(0.45,ratio*(2 if a.ult>0 else 1)))
			elif kind=="e": _gain(a,8.)
		5: _gain(a,1.1 if kind=="snake" else 2.)
		6:
			if kind=="a": a.extra.focus=b.id
		7:
			if kind=="a":
				if a.ult<=0:
					_gain(a,19.)
				else:
					var k="bleed"+str(b.id)
					var prev=a.extra.get(k,[0,elapsed+1.,0])
					a.extra[k]=[elapsed+3.1,prev[1],mini(45,prev[2]+9)]

func kit_kill(a,b):
	if a.hero==2:
		a.charges=mini(3,a.charges+1)
		a.cd[1]=minf(a.cd[1],0.64)
		_gain(a,14.)
	elif a.hero==4 or a.hero==5: _gain(a,15.)
	elif a.hero==7 and a.ult>0: a.extra.won=true


func kit_object(o,dt):
	if o.ttl<=0 and o.type!="cube": return
	var a=players[o.id]
	match o.type:
		"egg","tiger","cat":
			if o.type=="cat" and o.age>=3.:
				o.type="light"
				return
			if o.type=="egg":
				var eggs=_owned(a,"egg")
				var angle=elapsed*2.+TAU*eggs.find(o)/eggs.size()
				o.p=a.p+Vector2.RIGHT.rotated(angle)*62.
			elif o.type=="tiger":
				var angle=(o.slot-(o.count-1)*.5)*.65
				var goal=a.p-a.aim.rotated(angle)*(68.+(o.slot%2)*24.)
				o.dir=o.p.direction_to(goal) if o.p.distance_to(goal)>8. else a.aim
				o.p=o.p.move_toward(goal,355.*dt)
			if o.get("next",0.)>o.age: return
			o.next=o.age+0.18
			var b=null
			if o.type=="tiger" and a.extra.focus>=0:
				var preferred=players[a.extra.focus]
				if visible(a,preferred) and clear_line(o.p,preferred.p) and o.p.distance_to(preferred.p)<490: b=preferred
			if b==null: b=_closest(a,o.p,268 if o.type=="cat" else 406)
			if b!=null:
				o.dir=o.p.direction_to(b.p)
				var shot=shoot(a,o.dir,555,o.get("power",36 if o.type=="egg" else 40),506,"pet",28,o.p)
				shot[8].guide=b.id
				o.next=o.age+(0.99 if o.type=="egg" else 0.63)
		"raid":
			var wave=clampi(1+floori((o.age-.18)/.17),0,6)
			while o.index<wave:
				for lane in [-1,0,1]:
					var goal=o.p+o.dir*(96.+o.index*92.)+o.dir.orthogonal()*lane*51.
					var start=o.p+o.dir*22.+o.dir.orthogonal()*lane*24.
					_rocket(a,start,goal,116.,155.,-1,"raid_rocket")
				o.index+=1
		"void":
			o.p=a.p
			if o.get("next",0.)<=o.age:
				o.next=o.age+0.25
				for b in near(o.p,o.r,a):
					knock(b,b.p.direction_to(a.p)*14.)
					heal(a,damage(a,b,14,"q")*0.3)
		"fire":
			if o.next<=o.age:
				o.next+=0.5
				for b in near(o.p,o.r,a):
					if b.alt<=44.: damage(a,b,66,"e")
		"blood":
			if o.has("lost"):
				o.p=a.p
				if o.age>=o.next:
					o.next+=1.
					for b in near(o.p,o.r,a): damage(a,b,o.lost*.047,"q")
		"cube":
			if o.age>=o.fuse or o.ttl<=0.: _detonate(a,o)
		"ring":
			if o.age<0.45:
				if not clear_line(o.p,o.p+o.dir*dt*630.): o.dir=Vector2.ZERO
				o.p=(o.p+o.dir*dt*630.).clamp(Vector2.ONE*22,SIZE-Vector2.ONE*22)
				for b in near(o.p,49,a):
					if not b.id in o.victims:
						o.victims.append(b.id)
						b.blind=maxf(b.blind,1.55)
						b.slow=maxf(b.slow,1.55)
			elif a.p.distance_to(o.p)<46 and a.ult>0:
				a.ult=0.
				a.shield=o.left*0.65
				a.extra.loose=false
				o.ttl=0.

func _bounce(s,except_id):
	var a=players[s[2]]
	var b=_closest(a,s[0],245,except_id)
	var dir=s[0].direction_to(b.p) if b!=null else -s[1].normalized()
	var next=shoot(a,dir,682,roundi(s[5]*0.75),245,"basketball",31,s[0]+dir*34)
	next[8].lob=true
	next[8].bounce=s[8].bounce-1
	fx(s[0],35,1,0.18)

func kit_projectile(s,dt):
	var x=s[8]
	if x.get("guide",-1)>=0:
		var b=players[x.guide]
		var dir=s[0].direction_to(b.p)
		if b.dead>0 or dir.dot(s[1].normalized())<0.15:
			x.guide=-1
		else:
			s[1]=s[1].lerp(dir*s[1].length(),minf(1.,dt*9.)).normalized()*s[1].length()
	if x.get("bounce",0)>0 and s[4]<=dt:
		_bounce(s,-1)
		s[4]=0.

func kit_impact(a,b,s):
	if s[8].get("bounce",0)>0:
		_bounce(s,b.id)
	if a.hero==2 and s[8].has("orb"):
		if s[8].orb:
			for c in near(b.p,112,a):
				if c.id!=b.id: damage(a,c,53,"splash")
			blast(b.p,112,2)
		else:
			var c=_closest(a,b.p,180,b.id)
			if c!=null: damage(a,c,23,"splash")
