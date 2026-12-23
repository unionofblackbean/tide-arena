extends RefCounted
# 本机玩家档案：ID、头像、联机服务器地址都存在 user:// 下，不进仓库也不进发布包。
const PATH="user://profile.cfg"
const AVATAR_PATH="user://avatar.png"
const MIN_NAME=2
const MAX_NAME=12
var id=""
var avatar=0
var server=""
# 自定义头像：上传的图片会裁成正方形、缩到 256×256 并抠成圆形，存成 user://avatar.png。
var custom=false
var audio_state=0
var music_vol=0.80
var sfx_vol=0.90

func load_all():
	var c=ConfigFile.new()
	if c.load(PATH)!=OK: return
	id=clean(c.get_value("profile","id",""))
	avatar=clampi(int(c.get_value("profile","avatar",0)),0,21)
	server=str(c.get_value("net","server","")).strip_edges()
	custom=bool(c.get_value("profile","custom",false))
	audio_state=clampi(int(c.get_value("audio","state",0)),0,2)
	music_vol=clampf(float(c.get_value("audio","music",0.80)),0.0,1.0)
	sfx_vol=clampf(float(c.get_value("audio","sfx",0.90)),0.0,1.0)

func save():
	var c=ConfigFile.new()
	c.set_value("profile","id",id)
	c.set_value("profile","avatar",avatar)
	c.set_value("profile","custom",custom)
	c.set_value("net","server",server)
	c.set_value("audio","state",audio_state)
	c.set_value("audio","music",music_vol)
	c.set_value("audio","sfx",sfx_vol)
	c.save(PATH)

func has_id():
	return valid(id)

# 只有标记了自定义、且图片文件确实还在时才走自定义头像，避免删文件后整块界面空掉。
func has_custom():
	return custom and FileAccess.file_exists(AVATAR_PATH)

# 把任意本地图片做成圆形头像：居中裁方、缩到 256、边缘 1 像素羽化，存进 user://。
func set_avatar_from(path):
	var src=Image.new()
	if src.load(path)!=OK: return false
	src.convert(Image.FORMAT_RGBA8)
	var side=mini(src.get_width(),src.get_height())
	if side<8: return false
	var ox=(src.get_width()-side)/2
	var oy=(src.get_height()-side)/2
	var out=Image.create(side,side,false,Image.FORMAT_RGBA8)
	out.blit_rect(src,Rect2i(ox,oy,side,side),Vector2i.ZERO)
	out.resize(256,256,Image.INTERPOLATE_LANCZOS)
	for y in 256:
		for x in 256:
			var d=Vector2(x+0.5-128.0,y+0.5-128.0).length()
			var a=clampf(128.0-d,0.0,1.0)
			if a<1.0:
				var c=out.get_pixel(x,y)
				c.a*=a
				out.set_pixel(x,y,c)
	if out.save_png(AVATAR_PATH)!=OK: return false
	custom=true
	save()
	return true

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
