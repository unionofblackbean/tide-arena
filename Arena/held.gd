extends RefCounted
# 手持物显示规则。分组沿用模型节点名：Weapon 右手、WeaponL 左手、WeaponSkill 技能副件。
# 每名角色只在对应招式（0=普攻 1=E 2=Q）的动作窗口内出现该件道具，phase 到 1 即收手。

const HELD={
	0:{"Weapon":[0,2],"WeaponL":[2],"WeaponSkill":[1]},
	1:{"Weapon":[0]},
	2:{"Weapon":[0]},
	3:{"Weapon":[0,1]},
	4:{"Weapon":[0,1]},
	5:{"Weapon":[0],"WeaponL":[1]},
	6:{"Weapon":[0]},
	7:{"Weapon":[0]},
	8:{"Weapon":[0,1]},
	9:{"Weapon":[0]},
	10:{"Weapon":[0]},
	11:{"Weapon":[0]},
	12:{"Weapon":[0]},
	13:{"Weapon":[0,1]},
	14:{"Weapon":[0,1,2]},
	15:{"Weapon":[0]},
	16:{"Weapon":[0]},
	17:{"Weapon":[0],"WeaponL":[1]},
	18:{"Weapon":[0,2],"WeaponL":[1]},
	19:{"Weapon":[0,2],"WeaponL":[2]},
	20:{"Weapon":[0,1,2]},
	21:{"Weapon":[0],"WeaponL":[1]},
}

const GROUPS=["Weapon","WeaponL","WeaponSkill"]

# action 为 2/3/4，对应普攻/E/Q；sheathed 表示角色主动收刃（12 号青龙护体期间普攻无刃）。
static func shown(h,action,phase,sheathed=false):
	var out={"Weapon":false,"WeaponL":false,"WeaponSkill":false}
	if action<2 or phase>=1.0: return out
	var row=HELD.get(h,{})
	for name in row:
		if (action-2) in row[name]: out[name]=true
	if h==14 and action==4 and phase>.20: out.Weapon=false
	if sheathed: out["Weapon"]=false
	return out

static func any(h,action,phase,sheathed=false):
	var out=shown(h,action,phase,sheathed)
	for name in out:
		if out[name]: return true
	return false
