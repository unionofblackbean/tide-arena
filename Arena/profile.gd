extends RefCounted
# 本机玩家档案：ID、头像、联机服务器地址都存在 user:// 下，不进仓库也不进发布包。
const PATH="user://profile.cfg"
const MIN_NAME=2
const MAX_NAME=12
var id=""
var avatar=0
var server=""

func load_all():
	var c=ConfigFile.new()
	if c.load(PATH)!=OK: return
	id=clean(c.get_value("profile","id",""))
	avatar=clampi(int(c.get_value("profile","avatar",0)),0,21)
	server=str(c.get_value("net","server","")).strip_edges()

func save():
	var c=ConfigFile.new()
	c.set_value("profile","id",id)
	c.set_value("profile","avatar",avatar)
	c.set_value("net","server",server)
	c.save(PATH)

func has_id():
	return valid(id)

# 只保留可见字符，避免换行/控制符打断房间列表与记分板的排版。
static func clean(s):
	var out=""
	for i in str(s).length():
		var ch=str(s).unicode_at(i)
		if ch<32 or ch==127: continue
		out+=String.chr(ch)
	return out.strip_edges()

static func valid(s):
	var t=clean(s)
	return t.length()>=MIN_NAME and t.length()<=MAX_NAME
