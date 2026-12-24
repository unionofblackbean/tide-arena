extends RefCounted

# One request per TCP connection. The reply always contains a status and a fixed room record.
const PORT=8080
const MAGIC="TAL\u0001"
const CREATE=1
const JOIN=2
const HEALTH=3
const OK_ROOM=0
const NOT_FOUND=1
const BUSY=2
const INVALID=3
const UNAVAILABLE=4
const REPLY_SIZE=13

static func address(endpoint):
	var host=str(endpoint).strip_edges().trim_prefix("tide://")
	var port=PORT
	var colon=host.rfind(":")
	if colon>=0:
		var port_text=host.substr(colon+1)
		if not port_text.is_valid_int(): return []
		port=int(port_text)
		host=host.substr(0,colon).trim_prefix("[").trim_suffix("]")
	if host.is_empty() or port<1 or port>65535: return []
	if host.contains("/") or host.contains(" "): return []
	return [host,port]

static func request(tree,endpoint,operation,code=""):
	var failed={"status":UNAVAILABLE}
	var target=address(endpoint)
	if target.is_empty(): return failed
	var tcp=StreamPeerTCP.new()
	if tcp.connect_to_host(target[0],target[1])!=OK: return failed
	var outgoing=MAGIC.to_utf8_buffer()
	outgoing.append(operation)
	if operation==JOIN: outgoing.append_array(code.to_ascii_buffer())
	var sent=0
	var incoming=PackedByteArray()
	var deadline=Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<deadline:
		if tcp.poll()!=OK: break
		var state=tcp.get_status()
		if state==StreamPeerTCP.STATUS_ERROR or state==StreamPeerTCP.STATUS_NONE: break
		if state==StreamPeerTCP.STATUS_CONNECTED:
			if sent<outgoing.size():
				var written=tcp.put_partial_data(outgoing.slice(sent))
				if written[0]!=OK: break
				sent+=written[1]
			var available=mini(tcp.get_available_bytes(),REPLY_SIZE-incoming.size())
			if available>0:
				var chunk=tcp.get_data(available)
				if chunk[0]!=OK: break
				incoming.append_array(chunk[1])
				if incoming.size()==REPLY_SIZE:
					tcp.disconnect_from_host()
					if incoming.slice(0,4)!=MAGIC.to_utf8_buffer(): return failed
					if incoming[4]!=OK_ROOM or operation==HEALTH: return {"status":incoming[4]}
					var room_code=incoming.slice(5,11).get_string_from_ascii()
					var port=incoming[11]*256+incoming[12]
					if port==0 or room_code.length()!=6: return failed
					for ch in room_code:
						if not ch in "0123456789ABCDEF": return failed
					return {"status":incoming[4],"host":target[0],"code":room_code,"port":port}
		await tree.process_frame
	tcp.disconnect_from_host()
	return failed
