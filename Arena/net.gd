extends RefCounted
# 联机服务器地址处理。地址只来自本机档案（user://profile.cfg），仓库和发布包里不出现任何域名。

static func base(url):
	var u=str(url).strip_edges()
	if u.is_empty(): return ""
	if not (u.begins_with("http://") or u.begins_with("https://")): u="https://"+u
	while u.ends_with("/"): u=u.substr(0,u.length()-1)
	return u

static func host_of(url):
	var u=base(url)
	if u.is_empty(): return ""
	var start=u.find("://")+3
	var rest=u.substr(start)
	var slash=rest.find("/")
	if slash>=0: rest=rest.substr(0,slash)
	var colon=rest.find(":")
	if colon>=0: rest=rest.substr(0,colon)
	return rest
