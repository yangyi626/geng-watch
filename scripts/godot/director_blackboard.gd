class_name DirectorBlackboard
extends RefCounted
## Fictional observations and single-direction gifts, persisted with checkpoints.

static var _streets: Dictionary = {}

static func streets() -> Dictionary:
	if _streets.is_empty():
		_streets = JSON.parse_string(FileAccess.get_file_as_string("res://data/streets.json"))
	return _streets

static func ensure(run: Dictionary) -> Dictionary:
	if not run.get("blackboard") is Dictionary:
		run.blackboard = {"active_items":{}, "observations":[], "sequence":0}
	return run.blackboard

static func living(run: Dictionary, id: String) -> bool:
	return run.residents.any(func(person): return person.id == id and person.alive)

static func actor_name(id: String) -> String:
	for street in streets().streets:
		for actor in street.actors:
			if actor.id==id: return actor.name
	for person in WatchRules.story().RESIDENTS:
		if person.id==id: return person.name
	return "街坊"

static func update(run: Dictionary, report: Dictionary):
	var board = ensure(run)
	var items = board.active_items
	if run.history.size()>=1 and not items.has("herb_pack_well"):
		items.herb_pack_well = {"item_id":"herb_pack", "from_actor":"a-qing", "to_actor":"granny", "location":"well_lane", "visual_anchor":"well_rim", "status":"delivered", "inspected_by_player":false, "flavor_text":"粗麻绳扎着的草药包，散着苦艾味。阿青清晨偷偷搁在这的。"}
		if report.night==1: observe(run,"a-qing","well_lane","清晨把药包搁在井圈上")
	if not living(run,"granny") and items.has("herb_pack_well"):
		items.herb_pack_well.status = "rain_damaged"
		items.herb_pack_well.flavor_text = "药包被雨水淋散了。麻绳陷在井圈的水痕里，再没有人来收。"
	elif not living(run,"a-qing") and items.has("herb_pack_well"):
		items.herb_pack_well.flavor_text = "粗麻绳扎着旧药包，苦艾味淡了。这是阿青先前搁在井圈上的。"
	if living(run,"lin") and run.trust >= 40 and (not items.has("tofu_bowl_tower") or items.tofu_bowl_tower.get("delivered_on",0)<report.night):
		items.tofu_bowl_tower = {"item_id":"tofu_bowl", "from_actor":"lin", "to_actor":"player", "location":"drum_tower_base", "visual_anchor":"steps", "status":"delivered", "delivered_on":report.night, "inspected_by_player":false, "flavor_text":"一碗冒着热气的豆浆，碗底压着粗纸片：趁热喝，夜里还要守。"}
		observe(run,"lin","east_wharf","叫人把热豆浆送到了鼓楼阶下")
	elif items.has("tofu_bowl_tower") and items.tofu_bowl_tower.status=="delivered":
		items.tofu_bowl_tower.flavor_text = "那碗豆浆已经凉了。粗纸片被风压在碗沿，阶下没有人再来。"
	board["last_night_trace"] = {"night":report.night, "alarm":report.alarm, "rescue":report.rescue, "hesitated":report.get("hesitated",false), "lost":report.lost.map(func(person): return person.name), "dead_ids":run.residents.filter(func(person): return not person.alive).map(func(person): return person.id)}

static func observe(run: Dictionary, actor: String, street: String, action: String):
	var board = ensure(run)
	board.sequence += 1
	board.observations.append({"sequence":board.sequence,"actor_id":actor,"street":street,"action":action,"night":run.night-1})
	if board.observations.size() > 40: board.observations.pop_front()

static func actors(run: Dictionary, street_id: String) -> Array:
	var result: Array = []
	for street in streets().streets:
		if street.id != street_id: continue
		for definition in street.actors:
			if living(run,definition.linked_resident): result.append(definition.duplicate(true))
	return result

static func bystanders(run: Dictionary, actor: String, street: String) -> Array:
	var related: Array = []
	for pair in streets().affinities:
		if pair[2] < 60: continue
		if pair[0] == actor: related.append(pair[1])
		elif pair[1] == actor: related.append(pair[0])
	var present = actors(run,street).map(func(person): return person.id)
	# Deliveries by living neighbours are also witnessed, without inventing visits.
	for person in DirectorRules.alive(run): present.append(person.id)
	return ensure(run).observations.filter(func(entry): return entry.night==run.night-1 and entry.street == street and entry.actor_id in related and entry.actor_id in present).slice(-4)

static func inspect_item(run: Dictionary, id: String) -> String:
	var items = ensure(run).active_items
	if not items.has(id): return ""
	items[id].inspected_by_player = true
	if items[id].to_actor=="player": items[id].status = "received"
	return items[id].flavor_text

static func valid(board) -> bool:
	if not board is Dictionary or not board.get("active_items") is Dictionary or not board.get("observations") is Array: return false
	if board.active_items.size() > 20 or board.observations.size() > 40: return false
	if not DirectorRules.whole_number(board.get("sequence"),0,100000): return false
	for id in board.active_items:
		if id not in ["herb_pack_well","tofu_bowl_tower"]: return false
		var item = board.active_items[id]
		if not item is Dictionary or not item.get("inspected_by_player") is bool: return false
		for field in ["item_id","from_actor","to_actor","location","visual_anchor","status","flavor_text"]:
			if not item.get(field) is String or item[field].length() > 300: return false
		if item.status not in ["delivered","received","rain_damaged"]: return false
	for entry in board.observations:
		if not entry is Dictionary: return false
		for field in ["actor_id","street","action"]:
			if not entry.get(field) is String or entry[field].length() > 200: return false
		if not DirectorRules.whole_number(entry.get("night"),0,9) or not DirectorRules.whole_number(entry.get("sequence"),0,100000): return false
	return true
