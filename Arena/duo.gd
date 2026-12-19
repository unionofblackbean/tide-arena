extends "res://kits.gd"

const KANA=17
const REMI=18
const TILE=55.0
const COVER=["pillar","scrap","brick"]
const BUILDS=["pillar","scrap","brick","giant"]

func duo_step(a,dt):
	var x=a.extra
	if a.hero==KANA:
		if a.ult>0: a.mult*=1.25
		a.info="肋差反弹" if a.buff>0 else "连斩 %d / 3"%(x.combo+1 if elapsed-x.last<0.95 else 1)
		return
	if a.charges<3:
		x.stock+=dt*(1.25 if a.paving>0 else 1.0)
		if x.stock>=1.55:
			x.stock-=1.55
			a.charges+=1
			if a.charges==3: x.stock=0.
		if not a.charges: a.cd[0]=(1.55-x.stock)/(1.25 if a.paving>0 else 1.)
	if a.paving>0: a.mult*=1.2
	a.info="打印 %d / 3   %s"%[a.charges,"READY TO PRINT" if a.energy>=100 else "施工 %d%%"%int(a.energy)]

func sword(a,i):
	var x=a.extra
	match i:
		0:
			if elapsed-x.last>0.95: x.combo=0
			var j=x.combo
			x.last=elapsed
			a.form=j
			x.combo=(j+1)%3
			a.cd[0]=[0.33,0.35,0.56][j]
			var radius=[131,144,191][j]
			if j==2: dash(a,a.aim*46)
			for b in _cone(a,radius,[0.3,-0.05,0.82][j]):
				damage(a,b,[84,97,162][j])
			fx(a.p+a.aim*(radius*.57),57,KANA,.19)
		1:
			a.buff=1.05
			a.cd[1]=6
			x.parry=a.aim
		2:
			a.ult=6
			a.cd[2]=24
	return true

# A parried shot changes owner. Strip tracking and secondary effects from the original caster.
func intercept(s,end):
	for b in players:
		if b.hero!=KANA or b.buff<=0 or b.dead>0 or allied(b.id,s[2]): continue
		var normal=b.extra.parry
		if end.distance_squared_to(b.p)>119*119 or normal.dot(end-b.p)<0 or normal.dot(s[1])>=0: continue
		if not clear_line(b.p,end): continue
		var back=end.direction_to(players[s[2]].p)
		if back==Vector2.ZERO: back=normal
		s[1]=back*s[1].length()
		s[2]=b.id
		s[4]=maxf(s[4],.65)
		s[6]="return"
		s[8]={}
		fx(end,44,KANA,.16)
		return true
	return false

func print_target(a,r):
	if a.bot or a.distance<0:
		var b=target(a)
		if b!=null: return a.p+(b.p-a.p).limit_length(r)
	return (a.p+a.aim*minf(r,a.distance if a.distance>=0 else r*.68)).clamp(Vector2.ONE*24,SIZE-Vector2.ONE*24)

func printer(a,i):
	match i:
		0:
			if a.charges<=0: return false
			a.charges-=1
			a.cd[0]=.47
			var guide=-1
			var best=-2.
			for b in near(a.p,8.5*TILE,a):
				if b.locked>0 and b.lock_id==a.id:
					var alignment=a.aim.dot(a.p.direction_to(b.p))
					if alignment>best:
						best=alignment
						guide=b.id
			var hits={}
			var ad=_assist(a,a.aim,10.,8.5*TILE)
			for j in [-1,0,1]:
				var s=shoot(a,ad.rotated(j*PI/24),26*TILE,84,8.5*TILE,"print",29)
				s[8]={"focus":guide,"volley":hits}
		1:
			a.cd[1]=9
			obj(a,"plan",print_target(a,8.5*TILE),.35,1.5*TILE)
		2:
			if a.energy<100: return false
			a.energy=0
			a.charges=3
			a.extra.stock=0
			a.cd[0]=0
			a.cd[2]=5.8
			var zone=obj(a,"site",print_target(a,9*TILE),5.8,4.5*TILE)
			zone.wave=0
	return true

func print_hit(a,b,s):
	var count=s[8].volley.get(b.id,0)+1
	s[8].volley[b.id]=count
	if count==3 and b.dead<=0:
		damage(a,b,68,"print")
		b.rooted=.60
		build(a,"pillar",b.p)
		fx(b.p,55,REMI)

func build(a,type,p):
	if type=="scrap":
		var old=_owned(a,type)
		if old.size()>=6:
			var retired=old[0]
			retired.type="expired"
			retired.ttl=.3
			retired.hp=0
	var block=obj(a,type,p,3. if type=="pillar" else 5.,TILE/2.)
	block.hp=180
	return block

func breakable(a,o,n):
	o.hp-=n
	if o.hp<=0 and o.ttl>0:
		o.ttl=0
		fx(o.p,o.r,REMI)
		if o.type in ["scrap","pillar"]: _gain(players[o.id],4)

func wall_shot(a,s):
	for o in objects:
		if o.ttl<=0 or allied(a.id,o.id) or o.type not in BUILDS: continue
		if absf(s[0].x-o.p.x)>o.r+6: continue
		if absf(s[0].y-o.p.y)>o.r+6: continue
		breakable(a,o,s[5])
		return true
	return false

func blade_buildings(a):
	for o in objects:
		if o.ttl<=0 or allied(a.id,o.id) or o.type not in BUILDS: continue
		if o.p.distance_to(a.p)<146+o.r and a.aim.dot(o.p-a.p)>=0 and clear_line(a.p,o.p):
			breakable(a,o,115)

func inside_square(p,center,r):
	return absf(p.x-center.x)<=r and absf(p.y-center.y)<=r

func site_tick(o,dt):
	var a=players[o.id]
	match o.type:
		"plan":
			if o.ttl>0: return
			for b in near(o.p,120,a):
				if not inside_square(b.p,o.p,o.r) or b.safe>0 or b.dodge>0: continue
				var inner=inside_square(b.p,o.p,TILE)
				damage(a,b,255 if inner else 115,"stamp")
				if inner: b.rooted=.5
				else: b.slow=2
				b.locked=4
				b.lock_id=a.id
				b.reveal=4
			obj(a,"floor",o.p,5.,o.r)
			fx(o.p,o.r,REMI)
		"floor":
			if inside_square(a.p,o.p,o.r): a.paving=.06
			for b in near(o.p,120,a):
				if inside_square(b.p,o.p,o.r): b.drag=.06
		"site":
			if o.age<.8:
				for b in near(o.p,351,a):
					if inside_square(b.p,o.p,o.r): b.drag=.06
			if o.wave<12 and o.age>=.8+o.wave*.4:
				for j in 2:
					var cell=(o.wave*2+j)*37%81
					var p=o.p+Vector2(cell%9-4,cell/9-4)*TILE
					if j==0 and o.wave%3==0:
						var enemies=near(o.p,o.r,a)
						if not enemies.is_empty(): p=o.p+((enemies[0].p-o.p)/TILE).round()*TILE
					var drop=obj(a,"drop",p.clamp(Vector2.ONE*22,SIZE-Vector2.ONE*22),.35,TILE*1.5)
					drop.site=o.uid
				o.wave+=1
			if o.ttl<=0:
				for block in _owned(a,"brick"):
					if block.site==o.uid: block.ttl=0
				for b in near(o.p,351,a):
					if inside_square(b.p,o.p,o.r):
						damage(a,b,165,"finish")
						knock(b,o.p.direction_to(b.p)*TILE*1.5)
				var giant=obj(a,"giant",o.p,12.,49)
				giant.hp=1550
				giant.next=.5
				fx(o.p,o.r,REMI)
		"drop":
			if o.ttl<=0:
				_area(a,o.p,o.r,98,"rain")
				blast(o.p,o.r,a.hero)
				var block=build(a,"brick",o.p)
				block.site=o.site
		"giant":
			var best=INF
			var mark=null
			for b in near(o.p,950,a):
				if not visible(a,b) or b.ghost>0: continue
				var distance=o.p.distance_to(b.p)-(1000 if b.locked>0 and b.lock_id==a.id else 0)
				if distance<best:
					best=distance
					mark=b
			if mark!=null:
				if o.p.distance_to(mark.p)>90:
					o.p=o.p.move_toward(mark.p,181*dt)
				elif o.next<=o.age:
					o.next=o.age+1.4
					var warning=obj(a,"slam",o.p,.4,137.5)
					warning.parent=o.uid
			if o.ttl<=0: fx(o.p,119,REMI)
		"slam":
			if o.ttl<=0:
				for giant in _owned(a,"giant"):
					if giant.uid==o.parent: _area(a,o.p,o.r,228,"slam")
