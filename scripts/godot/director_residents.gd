class_name DirectorResidents
extends Node
## Optional user-configured prose endpoint; zero credentials in the game/export.
## Offline, timeout or malformed responses immediately retain the authored pool.
signal resolved(lines: Array)
var http: HTTPRequest
var valid_people: Dictionary = {}
var generation = 0

func request(run: Dictionary, report: Dictionary):
	generation += 1
	if is_instance_valid(http): http.cancel_request(); http.queue_free()
	var config = WatchStore.read_json("user://watch-residents-endpoint.json")
	if not config is Dictionary or not config.get("url","") is String: return
	var url = config.url
	# Developer-owned optional service. API keys belong to that server. Only
	# loopback HTTP or HTTPS endpoints can receive this fictional story state.
	if not url.begins_with("https://") and not url.begins_with("http://127.0.0.1:") and not url.begins_with("http://localhost:"): return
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
