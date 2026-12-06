class_name DirectorResidents
extends Node
## Optional user-configured prose endpoint; zero credentials in the game/export.
## Offline, timeout or malformed responses immediately retain the authored pool.
signal resolved(lines: Array)
signal interaction_resolved(reply: Dictionary)
var http: HTTPRequest
var valid_people: Dictionary = {}
var generation = 0

static func permitted_url(url: String) -> bool:
	if "\n" in url or "\r" in url or "@" in url: return false
	if url.begins_with("https://"): return url.length()>8
	if not url.begins_with("http://"): return false
	var authority = url.substr(7).split("/")[0].to_lower()
	var host = authority.split(":")[0]
	if host not in ["localhost","127.0.0.1"]: return false
	if ":" not in authority: return true
	var port = authority.split(":")
	return port.size()==2 and port[1].is_valid_int() and int(port[1])>0 and int(port[1])<=65535

func cancel_interaction():
	generation += 1
	if is_instance_valid(http):
		http.cancel_request()
		http.queue_free()
		http = null

static func chinese_count(text: String) -> int:
	var pattern = RegEx.new()
	pattern.compile("[一-龥]")
	return pattern.search_all(text).size()

static func valid_text(text: String) -> bool:
	if text.length()>85 or chinese_count(text)<35 or chinese_count(text)>65: return false
	for marker in ["\n","<",">","[","]","{","}","```"]:
		if marker in text: return false
	for term in ["AI","Agent","模型","提示词","互联网","系统","安全","概率","情绪","观察","有什么我可以帮","我能帮您","很高兴为您"]:
		if term.to_lower() in text.to_lower(): return false
	return true

static func offline_reply(actor: Dictionary, trace: Dictionary, request_id: String, observed: Array = []) -> Dictionary:
	var text = str(actor.offline_text)
	if actor.id=="lin" and "lin-cheng" in trace.get("dead_ids",[]):
		text = "那根缆绳我还没解。海上再也等不来林成了。锅里温着豆浆，你上楼前取一碗，夜风冷，别让手冻住。"
	var prefix = ""
	if not trace.get("lost",[]).is_empty() and actor.id not in ["quiet_child","incense_keeper"]:
		prefix = "那屋的灯灭了，天亮没见有人挑水。"
	else:
		if trace.get("hesitated",false) and actor.id not in ["quiet_child","incense_keeper"]:
			prefix = "昨夜四更，鼓楼似响了一声风，又停了。"
		elif trace.get("alarm",false) and actor.id not in ["quiet_child","incense_keeper"]:
			prefix = "昨夜那声鼓，把半条巷子惊醒了。"
	if not observed.is_empty() and trace.get("lost",[]).is_empty():
		var neighbour = DirectorBlackboard.actor_name(observed[-1].actor_id)
		prefix = ("孩子往%s那边望了望。"%neighbour if actor.id=="quiet_child" else "方才见过%s在这儿停了一阵。"%neighbour)+prefix
	text = bounded_authored(prefix+text)
	return {"request_id":request_id,"actor_id":actor.id,"text":text,"source":"authored"}

static func bounded_authored(text: String) -> String:
	var count = 0
	var end = text.length()
	var last_sentence = -1
	for index in range(text.length()):
		var code = text.unicode_at(index)
		if code>=0x4e00 and code<=0x9fa5: count += 1
		if count>65 or index>=84:
			end = index
			break
		if text[index] in ["。","！","？"] and count>=35: last_sentence = index+1
	if end==text.length(): return text
	if last_sentence>0: return text.substr(0,last_sentence)
	return text.substr(0,end).trim_suffix("，")+"。"

static func validate_interaction(input, actor: Dictionary, request_id: String) -> Dictionary:
	if not input is Dictionary or input.get("request_id")!=request_id or input.get("actor_id")!=actor.id or not input.get("text") is String: return {}
	var text = input.text.strip_edges()
	if not valid_text(text) or text.begins_with(actor.name+"：") or text.begins_with(actor.name+":"): return {}
	return {"request_id":request_id,"actor_id":actor.id,"text":text,"source":"llm" if input.get("source")=="llm" else "authored"}

func interact(run: Dictionary, actor: Dictionary, street: String, request_id: String):
	cancel_interaction()
	var board = DirectorBlackboard.ensure(run)
	var trace = board.get("last_night_trace",{})
	var fallback = offline_reply(actor,trace,request_id,DirectorBlackboard.bystanders(run,actor.id,street))
	var config = WatchStore.read_json("user://watch-residents-endpoint.json")
	if not config is Dictionary:
		interaction_resolved.emit(fallback)
		return
	var url = str(config.get("interact_url",config.get("url","")))
	if url.ends_with("/reactions"): url = url.trim_suffix("/reactions")+"/interact"
	if not permitted_url(url): interaction_resolved.emit(fallback); return
	http = HTTPRequest.new()
	http.timeout = 2.5
	http.body_size_limit = 4096
	add_child(http)
	var request_generation = generation
	http.request_completed.connect(func(result,code,_headers,body):
		if request_generation!=generation: return
		var reply: Dictionary = {}
		if result==HTTPRequest.RESULT_SUCCESS and code==200:
			reply = validate_interaction(JSON.parse_string(body.get_string_from_utf8()),actor,request_id)
		interaction_resolved.emit(fallback if reply.is_empty() else reply))
	var payload = {"request_id":request_id,"actor_id":actor.id,"street":street,"run_seed":run.seed,"night":run.night-1,"residents":run.residents,"last_night_trace":trace,"blackboard":board,"bystanders":DirectorBlackboard.bystanders(run,actor.id,street)}
	if http.request(url,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(payload))!=OK:
		interaction_resolved.emit(fallback)

func request(run: Dictionary, report: Dictionary):
	generation += 1
	if is_instance_valid(http): http.cancel_request(); http.queue_free()
	var config = WatchStore.read_json("user://watch-residents-endpoint.json")
	if not config is Dictionary or not config.get("url","") is String: return
	var url = config.url
	# Developer-owned optional service. API keys belong to that server. Only
	# loopback HTTP or HTTPS endpoints can receive this fictional story state.
	if not permitted_url(url): return
	valid_people.clear()
	for person in DirectorRules.alive(run): valid_people[person.id] = person.name
	http = HTTPRequest.new()
	http.timeout = 2.5
	http.body_size_limit = 16384
	add_child(http)
	var request_id = generation
	http.request_completed.connect(func(result, code, _headers, body):
		if request_id != generation or result != HTTPRequest.RESULT_SUCCESS or code != 200: return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		var lines = validate(parsed,valid_people)
		if not lines.is_empty(): resolved.emit(lines))
	var payload = {"night":report.night,"trust":run.trust,"alarm":report.alarm,"rescue":report.rescue,"lost":report.lost.map(func(p): return p.name),"residents":DirectorRules.alive(run).map(func(p): return {"id":p.id,"name":p.name,"role":p.get("role",""),"detail":p.get("detail","")}),"history":run.history.map(func(r): return {"night":r.night,"alarm":r.alarm,"lost":r.lost.map(func(p): return p.name)}),"constraints":{"count_min":3,"count_max":5,"max_characters":40,"no_modern_terms":true,"no_dead_speakers":true}}
	http.request(url,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(payload))

static func validate(input, people: Dictionary) -> Array:
	if not input is Dictionary or not input.get("reactions") is Array: return []
	if input.reactions.size() < 3 or input.reactions.size() > 5: return []
	var lines: Array = []
	var used: Array = []
	for item in input.reactions:
		if not item is Dictionary or not people.has(item.get("id")) or not item.get("text") is String: return []
		var text = item.text.strip_edges()
		if text.length() < 5 or text.length() > 40 or item.id in used: return []
		for term in ["Agent","AI","游戏","模型","提示词","互联网"]:
			if term.to_lower() in text.to_lower(): return []
		if text.contains("\n") or text.contains("<") or text.contains("]"): return []
		used.append(item.id)
		lines.append(people[item.id]+"："+text)
	return lines
