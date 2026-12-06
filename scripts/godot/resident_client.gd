class_name ResidentClient
extends Node
## Only the local service URL/token is stored here; provider keys stay server-side.
signal updated(world: Dictionary)
signal answered(response: Dictionary)
var world: Dictionary = {}
var game_run: Dictionary = {}
var base_url = ""
var token = ""
var generation = 0
var busy = false
var failures = 0
var http: HTTPRequest
var live = false
var event_count = 0
var pending_street = ""
var biography_http: HTTPRequest
var play_session = ""
var anonymous = false
var interaction_timeout = 2.5
var control_timeout = 2.5
var needs_sync = false
const SOCIAL_SEEN_FILE = "user://watch-social-seen-v1.json"
var social_scope = ""
var social_seen: Dictionary = {}
var social_records: Array = []
var social_cache: Dictionary = {}
var social_cache_loaded = false
var pending_diary = ""
var diary_in_flight = ""
func setup(run: Dictionary):
	shutdown()
	game_run=run.duplicate(true)
	world=ResidentState.load_world(run)
	var config=WatchStore.read_json("user://watch-residents-endpoint.json")
	if not config is Dictionary: config=WatchStore.read_json("res://data/residents/play_api.json")
	if not config is Dictionary or OS.get_environment("GENG_RESIDENT_OFFLINE")=="1": config={}
	base_url=str(config.get("base_url","")).trim_suffix("/")
	if base_url=="" and str(config.get("url","")).ends_with("/reactions"): base_url=str(config.url).trim_suffix("/reactions")
	if not base_url.begins_with("https://") and not base_url.begins_with("http://"): base_url=""
	token=str(config.get("token",""))
	anonymous=bool(config.get("anonymous",false))
	interaction_timeout=clampf(float(config.get("interaction_timeout_seconds",2.5)),2.5,30)
	control_timeout=clampf(float(config.get("request_timeout_seconds",15.0 if anonymous else 2.5)),2.5,30)
	play_session=""
	needs_sync=false
	var saved_session=WatchStore.read_json("user://watch-play-session.json")
	if saved_session is Dictionary and saved_session.get("base_url")==base_url:play_session=str(saved_session.get("session_id",""))
	live=base_url!=""
	if not live:
		ResidentSocial.ensure_offline(world)
		ResidentState.save_world(world,game_run)
	_load_social_seen()
	updated.emit(world)
	if live:
		if anonymous:_send("session",{},control_timeout)
		else:_sync()
func _sync():
	var payload={"run_id":world.run_id,"game":game_run}
	if world.get("_restore_requested",false):payload["resident_world"]=world
	_send("sync",payload,control_timeout)
func _headers() -> PackedStringArray:
	var headers=PackedStringArray(["Content-Type: application/json"])
	if token!="": headers.append("Authorization: Bearer "+token)
	if anonymous and play_session!="":headers.append("X-Geng-Play-Session: "+play_session)
	return headers
func _decode(bytes: PackedByteArray):
	if bytes.is_empty():return null
	var parser=JSON.new()
	if parser.parse(bytes.get_string_from_utf8())!=OK:return null
	return parser.data
func _send(kind: String,payload: Dictionary,timeout: float):
	if busy: return
	busy=true
	var request_node=HTTPRequest.new()
	http=request_node
	request_node.timeout=timeout
	request_node.body_size_limit=1024*1024
	add_child(request_node)
	var gen=generation
	request_node.request_completed.connect(func(result,code,_headers,bytes):
		request_node.queue_free()
		if gen!=generation: return
		busy=false
		var data=_decode(bytes)
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or not data is Dictionary:
			_failed(kind,payload)
		else:
			_accept(kind,payload,data)
		if kind=="diary":diary_in_flight=""
		if pending_street!="" and not needs_sync:
			var street=pending_street
			pending_street=""
			visit(street)
		elif pending_diary!="" and not needs_sync:
			var resident=pending_diary
			pending_diary=""
			request_diary(resident))
	var url=base_url.trim_suffix("/residents")+"/session" if kind=="session" else base_url+"/"+kind
	if request_node.request(url,_headers(),HTTPClient.METHOD_POST,JSON.stringify(payload))!=OK:
		request_node.queue_free();busy=false;_failed(kind,payload)
func _failed(kind: String,payload: Dictionary):
	if kind=="diary":diary_in_flight=""
	failures+=1
	# Reconcile with the saved server checkpoint before the next interaction.
	# Never replay an uncertain model transaction.
	needs_sync=true
	world.offline_mode=true
	if kind=="social":ResidentSocial.ensure_offline(world);ResidentState.save_world(world,game_run)
	if kind=="interact": _offline(payload)
	else: updated.emit(world)
func _accept(kind: String,payload: Dictionary,data: Dictionary):
	if kind=="session":
		var sid=str(data.get("session_id",""))
		if RegEx.create_from_string("^[A-Za-z0-9_-]{20,64}$").search(sid)==null:_failed(kind,payload);return
		play_session=sid
		WatchStore.atomic_json("user://watch-play-session.json",{"base_url":base_url,"session_id":sid})
		_sync()
		return
	if kind in ["sync","visit","state","social","diary"]:
		if not _valid_world(data): _failed(kind,payload);return
		if kind!="sync" and int(data.state_rev)<int(world.state_rev): return
		world=data
		needs_sync=false
		failures=0
		ResidentState.save_world(world,game_run)
		updated.emit(world)
	elif kind=="interact":
		if data.get("run_id")!=world.run_id or data.get("event_id")!=payload.event_id or data.get("resident_id")!=payload.resident_id:
			_failed(kind,payload);return
		var id=str(payload.resident_id)
		if data.get("demeanor") not in ResidentState.MOODS or not data.get("speech") is String or not _valid_world(data.get("world")):
			_failed(kind,payload);return
		if not world.people[id].alive or int(data.get("rev",-1))<=int(payload.state_rev):
			_failed(kind,payload);return
		var peer=data.get("bystander_reaction",{})
		if peer is Dictionary and not peer.is_empty():
			var map={}
			for p in ResidentState.profiles().people: map[p.id]=p
			if not map.has(peer.get("resident_id")) or not data.world.people[peer.resident_id].alive or map[peer.resident_id].anchor!=map[id].anchor or peer.resident_id==id:
				data.erase("bystander_reaction")
		world=data.world
		ResidentState.save_world(world,game_run)
		answered.emit(data)
func _valid_world(w) -> bool:
	return ResidentState.valid(w,game_run) and ResidentState.signature(w.history)==ResidentState.signature(game_run.history)
func interact(id: String) -> bool:
	if busy or not world.people.has(id) or not world.people[id].alive: return false
	if live and needs_sync:_recover();return false
	event_count+=1
	var payload={"run_id":world.run_id,"event_id":"n%d-%s-%d-%d"%[world.night,id,event_count,Time.get_ticks_usec()],"resident_id":id,"state_rev":world.state_rev}
	if live: _send("interact",payload,interaction_timeout)
	else:
		var gen=generation
		call_deferred("_deferred_offline",payload,gen)
	return true
func _deferred_offline(payload: Dictionary,gen: int):
	if gen==generation: _offline(payload)
func _offline(payload: Dictionary):
	if payload.get("run_id")!=world.get("run_id"): return
	var id=str(payload.resident_id)
	if not world.people.has(id) or not world.people[id].alive: return
	var line=ResidentState.line(world,id,game_run)
	world.people[id].last_line=line
	world.people[id].demeanor_known=true
	world.state_rev+=1
	ResidentState.save_world(world,game_run)
	answered.emit({"run_id":world.run_id,"event_id":payload.event_id,"resident_id":id,"speech":line,"demeanor":world.people[id].demeanor,"mode":"offline","rev":world.state_rev,"elapsed_ms":0,"action_receipt":{"id":str(payload.event_id)+":action","action":"none","accepted":true},"world":world,"bystander_reaction":ResidentState.aside(world,id)})
func visit(street: String):
	pending_diary="" # Leaving the notebook supersedes an unsubmitted page choice.
	if world.is_empty(): return
	if busy: pending_street=street;return
	if live and needs_sync:pending_street=street;_recover();return
	if live: _send("visit",{"run_id":world.run_id,"street":street},control_timeout)
	else:
		var previous: Array=world.get("transfers",[]).duplicate(true)
		ResidentState.visit(world,street)
		ResidentSocial.ensure_offline(world)
		ResidentSocial.record_arrivals(world,previous)
		ResidentState.save_world(world,game_run)
		updated.emit(world)
func request_social(street: String):
	if not live or busy or world.is_empty():return
	if needs_sync:_recover();return
	_send("social",{"run_id":world.run_id,"street":street},control_timeout)
func request_diary(id: String):
	# Every selection replaces the queued choice, even when it resolves to
	# the page already in flight, a deceased resident, or offline content.
	pending_diary=""
	if not live or not world.people.get(id,{}).get("alive",false) or id==diary_in_flight:return
	if busy:pending_diary=id;return # At most the currently requested page, not twenty jobs.
	if needs_sync:pending_diary=id;_recover();return
	diary_in_flight=id
	_send("diary",{"run_id":world.run_id,"resident_id":id},control_timeout)
func _load_social_seen():
	var next_scope=ResidentSocial.scope(world)
	if social_scope==next_scope:return
	social_scope=next_scope;social_seen={};social_records=[]
	if not social_cache_loaded:
		social_cache_loaded=true
		var saved=WatchStore.read_json(SOCIAL_SEEN_FILE)
		if saved is Dictionary:
			if saved.get("scopes") is Dictionary:social_cache=saved.scopes
			elif saved.get("scope") is String:social_cache[saved.scope]={"seen":saved.get("seen",{}),"records":saved.get("records",[])}
	var saved_scope=social_cache.get(social_scope,{})
	if saved_scope is Dictionary:
		if saved_scope.get("seen") is Dictionary:social_seen=saved_scope.seen
		if saved_scope.get("records") is Array:social_records=saved_scope.records
func has_seen_social(id: String) -> bool:
	_load_social_seen()
	return social_seen.has(id)
func remember_social(id: String, event: Dictionary = {}):
	_load_social_seen()
	if social_seen.has(id):return
	social_seen[id]=true
	if not event.is_empty():social_records.append(event.duplicate(true))
	social_cache[social_scope]={"seen":social_seen,"records":social_records}
	while social_cache.size()>24:
		var oldest=social_cache.keys()[0]
		if oldest==social_scope:oldest=social_cache.keys()[1]
		social_cache.erase(oldest)
	WatchStore.atomic_json(SOCIAL_SEEN_FILE,{"version":1,"scopes":social_cache})
func poll_world():
	if live and not busy:
		if needs_sync:_recover()
		else:_send("state",{"run_id":world.run_id},control_timeout)
func _recover():
	if anonymous and play_session=="":_send("session",{},control_timeout)
	else:_sync()
func biography(id: String):
	if not world.people.has(id): return
	if is_instance_valid(biography_http) and biography_http.get_meta("resident_id","")==id:return
	if is_instance_valid(biography_http): biography_http.cancel_request();biography_http.queue_free()
	if not live:
		answered.emit({"resident_id":id,"biography":"（这本日记还没有写完。）"});return
	var request_node=HTTPRequest.new()
	request_node.process_mode=Node.PROCESS_MODE_ALWAYS
	biography_http=request_node
	request_node.set_meta("resident_id",id)
	request_node.timeout=47
	request_node.body_size_limit=64*1024
	add_child(request_node)
	var gen=generation
	var run_id=str(world.run_id)
	request_node.request_completed.connect(func(result,code,_headers,bytes):
		request_node.queue_free()
		if gen!=generation: return
		var data=_decode(bytes)
		var prose="（这本日记还没有写完。）"
		if result==HTTPRequest.RESULT_SUCCESS and code==200 and data is Dictionary and data.get("text") is String: prose=data.text
		answered.emit({"biography":prose,"resident_id":id}))
	if request_node.request(base_url+"/biography",_headers(),HTTPClient.METHOD_POST,JSON.stringify({"run_id":run_id,"resident_id":id}))!=OK:
		request_node.queue_free();answered.emit({"resident_id":id,"biography":"（这本日记还没有写完。）"})
func request_stone():
	if not live or busy or world.is_empty() or not world.people.stone.alive:return
	var node=HTTPRequest.new()
	node.timeout=3.2;node.body_size_limit=16*1024;add_child(node)
	var gen=generation
	node.request_completed.connect(func(result,code,_headers,bytes):
		node.queue_free()
		if gen!=generation:return
		var data=_decode(bytes)
		if result==HTTPRequest.RESULT_SUCCESS and code==200 and data is Dictionary and data.get("speech") is String:
			answered.emit({"stone_speech":data.speech,"night":data.get("night"),"run_id":data.get("run_id")}))
	if node.request(base_url+"/stone",_headers(),HTTPClient.METHOD_POST,JSON.stringify({"run_id":world.run_id}))!=OK:node.queue_free()
func shutdown():
	generation+=1
	busy=false;pending_street="";pending_diary="";diary_in_flight=""
	for node in [http,biography_http]:
		if is_instance_valid(node): node.cancel_request();node.queue_free()
func _exit_tree():
	shutdown()
