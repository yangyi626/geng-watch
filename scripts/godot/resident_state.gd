class_name ResidentState
extends RefCounted
## Versioned sidecar: importing an older watch never retains its future.
const FILE = "user://watch-residents-v1.json"
const MOODS = ["working_calm", "attentive_warm", "guarded_cold", "anxious_watchful", "grieving_silent"]
static var _profiles: Dictionary = {}
static func profiles() -> Dictionary:
	if _profiles.is_empty(): _profiles = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/profiles.json"))
	return _profiles
static func identity(run: Dictionary) -> String:
	return "run_" + str(run.seed).sha256_text().substr(0,24)
static func signature(reports: Array) -> String:
	# JSON round trips turn integral numbers into floats. Normalize both
	# native V7 reports and HTTP/cache reports before comparing checkpoints.
	return JSON.stringify(JSON.parse_string(JSON.stringify(reports))).sha256_text()
static func valid(w, run: Dictionary) -> bool:
	if not w is Dictionary or w.get("version") != 1 or w.get("run_id") != identity(run): return false
	if not w.get("people") is Dictionary or not w.get("transfers") is Array or not w.get("diaries") is Dictionary: return false
	if w.people.size() != 20 or not w.get("history") is Array or not w.get("state_rev") is float and not w.get("state_rev") is int: return false
	if w.state_rev<0 or w.history.size()>9 or not w.get("night") is float and not w.get("night") is int:return false
	for p in profiles().people:
		if not w.people.get(p.id) is Dictionary or not w.people[p.id].get("alive") is bool or w.people[p.id].get("demeanor") not in MOODS: return false
		var state: Dictionary=w.people[p.id]
		if not state.get("trust") is float and not state.get("trust") is int:return false
		if state.trust<0 or state.trust>10 or state.get("window") not in ["open","half","closed"] or not state.get("props") is Array:return false
		if not state.get("last_line") is String or not w.diaries.get(p.id) is Array:return false
		var rate=state.get("labor_rate",1.0);var gain=state.get("labor_gain",0.0)
		if (not rate is float and not rate is int) or rate<.5 or rate>1.25:return false
		if (not gain is float and not gain is int) or gain< -6 or gain>3:return false
		if not state.get("reaction",{}) is Dictionary:return false
	for t in w.transfers:
		if not t is Dictionary or not t.get("transfer_id") is String or not t.get("holder") is String or not t.get("prop") is String:return false
		if t.get("stage") not in ["created","in_transit","delivered","placed","interrupted"]:return false
	return true
static func create(run: Dictionary) -> Dictionary:
	var w = {"version":1,"run_id":identity(run),"state_rev":0,"night":0,"people":{},"transfers":[],"diaries":{},"events":[],"history":[],"offline_mode":true}
	var diaries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/offline_diaries.json")).entries
	for p in profiles().people:
		w.people[p.id] = {"id":p.id,"alive":true,"trust":p.trust,"demeanor":"working_calm","demeanor_known":false,"last_line":"","window":"open","props":[],"grieving_nights":0,"labor_rate":1.0,"labor_gain":0.0,"reaction":{},"morning_window":false}
		w.diaries[p.id] = [{"night":null,"text":diaries[p.id],"mode":"offline-prior-fragment"}]
	return advance(w,run)
static func advance(input: Dictionary, run: Dictionary) -> Dictionary:
	var w = input.duplicate(true)
	var old: Array = w.get("history",[])
	if old.size()>run.history.size() or signature(old)!=signature(run.history.slice(0,old.size())): return create(run)
	var map = {}
	for p in profiles().people: map[p.id] = p
	for r in run.history.slice(old.size()):
		var n = int(r.night)
		var dead = r.lost.map(func(p):return p.id)
		for id in dead:
			w.people[id].alive = false
		var losses=ResidentReactions.local_losses(w.history+[r],profiles())
		for p in w.people.values():
			if not p.alive: continue
			_apply_reaction(p,ResidentReactions.select(p.id,losses[p.id],r,profiles()))
		_normalize_windows(w)
		if n==2 and not r.alarm: transfer(w,"fresh_fish","lin-cheng","","lin",n)
		if n==6 and r.rescue: transfer(w,"medicine_package","a-qing","fu","granny",n)
		for t in w.transfers.duplicate():
			if t.stage in ["created","in_transit"] and str(t.get("carrier",""))!="" and not w.people[t.carrier].alive:
				t.stage="interrupted"
				place(w,"folded_note",map[t.carrier].anchor,n)
		if not w.people.granny.alive:
			_remove_placed(w,"warm_bowl","well")
			place(w,"cold_bowl","well",n)
			if w.people.hong.alive: place(w,"gardenias","well",n)
		elif n>=7: place(w,"warm_bowl","well",n)
		if not w.people["lin-cheng"].alive and w.people.lin.alive: place(w,"cold_bowl","tofu",n)
		if w.people.deng.alive and w.people.luo.alive and w.people.luo.grieving_nights>=2: transfer(w,"charcoal_gift","deng","","luo",n)
		if w.people.xu.alive and w.people.xu.demeanor=="attentive_warm": place(w,"drum_wedge","wall",n)
		w.night=n
		w.history.append(r.duplicate(true))
	# Old sidecars gain the new visible fields without changing their choices.
	if not w.history.is_empty():
		var losses=ResidentReactions.local_losses(w.history,profiles())
		for p in w.people.values():
			if p.get("reaction",{}).is_empty() and p.alive:
				var old_trust=p.trust
				_apply_reaction(p,ResidentReactions.select(p.id,losses[p.id],w.history[-1],profiles()))
				p.trust=old_trust
	_normalize_windows(w)
	# Current life flags are authoritative, including old saves lacking lostOn.
	for p in run.residents: w.people[p.id].alive=p.alive
	w.state_rev+=1
	return w
static func _apply_reaction(p: Dictionary,response: Dictionary):
	if response.kind in ["grief","grief_settling"]:p.grieving_nights+=1
	elif response.kind=="false_alarm":p.trust=maxi(0,p.trust+int(response.get("trust_delta",-1)))
	else:p.trust=mini(10,p.trust+1)
	for key in ["demeanor","labor_rate","labor_gain"]:p[key]=response[key]
	p.reaction={}
	for key in ["night","kind","source_night","subject","gesture"]:p.reaction[key]=response[key]
	if response.has("window"):p.window=response.window;p.morning_window=true
	elif p.get("morning_window",false):p.window="open";p.morning_window=false
	p.demeanor_known=true
static func _normalize_windows(w: Dictionary):
	var pharmacy=[w.people["a-qing"],w.people.yue]
	var living=pharmacy.filter(func(p):return p.alive)
	var closed=living.is_empty() or living.any(func(p):return p.window in ["closed","half"])
	var morning=living.any(func(p):return p.get("morning_window",false))
	for p in pharmacy:p.window="closed" if closed else "open";p.morning_window=morning
static func transfer(w: Dictionary, prop: String, sender: String, carrier: String, recipient: String, night: int) -> bool:
	for id in [sender,recipient]+([carrier] if carrier!="" else []):
		if not w.people.has(id) or not w.people[id].alive: return false
	var identity = "%s:%s:%s:%d"%[prop,sender,recipient,night]
	if w.transfers.any(func(t):return t.transfer_id==identity): return false
	w.transfers.append({"transfer_id":identity,"prop":prop,"from":sender,"carrier":carrier,"to":recipient,"stage":"created","holder":sender,"created_night":night,"delivered_night":null})
	return true
static func _remove_placed(w: Dictionary, prop: String, anchor: String):
	w.transfers=w.transfers.filter(func(t):return not(t.prop==prop and t.holder==anchor))
static func place(w: Dictionary,prop: String,anchor: String,night: int):
	var identity = "placed:%s:%s"%[prop,anchor]
	if w.transfers.any(func(t):return t.transfer_id==identity): return
	w.transfers.append({"transfer_id":identity,"prop":prop,"from":"world","carrier":"","to":anchor,"stage":"placed","holder":anchor,"created_night":night,"delivered_night":night})
static func visit(w: Dictionary,street: String):
	var map = {}
	for p in profiles().people: map[p.id]=p
	for t in w.transfers:
		if t.stage=="created" and map.has(t["from"]) and map[t["from"]].street_id!=street:
			t.stage="in_transit"; t.holder=t.carrier if t.carrier!="" else t["from"]
		if t.stage=="in_transit" and map.has(t.to) and map[t.to].street_id==street and w.people[t.to].alive:
			if t.carrier!="" and not w.people[t.carrier].alive: continue
			t.stage="placed"; t.holder=t.to; t.delivered_night=w.night
	w.state_rev+=1
static func save_world(w: Dictionary,run: Dictionary):
	if not valid(w,run): return
	WatchStore.atomic_json(FILE,{"version":1,"seed":run.seed,"world":w})
static func load_world(run: Dictionary) -> Dictionary:
	for path in [FILE,FILE+".bak"]:
		var record=WatchStore.read_json(path)
		if record is Dictionary and record.get("seed")==run.seed and valid(record.get("world"),run): return advance(record.world,run)
	return create(run)
static func line(w: Dictionary,id: String,run: Dictionary) -> String:
	if not w.people[id].alive: return ""
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/offline_lines.json"))
	var p: Dictionary = w.people[id]
	var kind="quiet"
	if p.get("reaction",{}).get("kind","") in ["grief","grief_settling"] or p.demeanor=="grieving_silent": kind="grief"
	elif not run.history.is_empty() and run.history[-1].alarm: kind="alarm"
	var choices: Array=data.people[id].get(kind,data.people[id].quiet)
	for s in choices:
		if s!=p.last_line: return s
	return "（没有再说话。）"
static func aside(w: Dictionary,id: String) -> Dictionary:
	var me: Dictionary={}
	for p in profiles().people:
		if p.id==id: me=p
	for p in profiles().people:
		if p.id!=id and p.anchor==me.anchor and w.people[p.id].alive:
			return {"resident_id":p.id,"aside":{"fu":"桶放稳了，你慢慢说。","granny":"担子歇一会儿再挑。","he":"缆绳我再看一眼。","lin-cheng":"船已经系稳了。","a-qing":"这副药，我记下了。","yue":"先把药纸折好。","xu":"楔子留在这里。","zhou":"手上的活，不急。"}.get(p.id,"我在旁边听着。"),"mode":"authored"}
	return {}
