class_name ResidentSocial
extends RefCounted
## Public neighbor events and a deterministic authored fallback; never a chat UI.
static var _pairs: Array = []
static func pairs() -> Array:
	if _pairs.is_empty() and FileAccess.file_exists("res://data/residents/social_scenes.json"):
		var decoded=JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/social_scenes.json"))
		if decoded is Dictionary and decoded.get("pairs") is Array:_pairs=decoded.pairs
	return _pairs
static func scope(world: Dictionary) -> String:
	return str(world.get("run_id",""))+":"+str(int(world.get("night",0)))+":"+ResidentState.signature(world.get("history",[]))
static func valid_scene(scene, world: Dictionary, street_id: String) -> bool:
	if not scene is Dictionary or scene.get("street")!=street_id or int(scene.get("night",-1))!=int(world.get("night",0)):return false
	if scene.get("status")!="ready" or scene.get("mode") not in ["live","authored"] or not scene.get("id") is String or scene.id.is_empty():return false
	if scene.has("epoch") and scene.epoch!=world.get("epoch"):return false
	if scene.has("run_id") and scene.run_id!=world.get("run_id"):return false
	if not scene.get("speakers") is Array or scene.speakers.size()!=2 or scene.speakers[0]==scene.speakers[1]:return false
	if not scene.get("lines") is Array or scene.lines.size()!=2:return false
	var profiles={}
	for p in ResidentState.profiles().people:profiles[p.id]=p
	for id in scene.speakers:
		if not profiles.has(id) or profiles[id].street_id!=street_id or not world.get("people",{}).get(id,{}).get("alive",false):return false
		if world.people[id].get("window","open")=="closed":return false
	# Mere relationship is insufficient: both people must occupy this place.
	if profiles[scene.speakers[0]].anchor!=profiles[scene.speakers[1]].anchor:return false
	for i in range(2):
		var line=scene.lines[i]
		if not line is Dictionary or line.get("resident_id")!=scene.speakers[i] or not line.get("speech") is String:return false
		if line.speech.is_empty() or line.speech.length()>60 or "<" in line.speech or ">" in line.speech:return false
	return true
static func ensure_offline(world: Dictionary):
	if int(world.get("night",0))<1:return
	if not world.get("social_scenes") is Array:world.social_scenes=[]
	if not world.get("provenance") is Array:world.provenance=[]
	if not world.get("social_archive") is Array:world.social_archive=[]
	var profiles={}
	for p in ResidentState.profiles().people:profiles[p.id]=p
	_rebuild_evidence(world,profiles)
	for pair in pairs():
		var ids: Array=pair.speakers
		var identity="social:%d:%s"%[int(world.night),pair.street]
		if world.social_scenes.any(func(e):return e.get("id")==identity):continue
		if ids.size()!=2 or ids.any(func(id):return not world.people.get(id,{}).get("alive",false)):continue
		if profiles[ids[0]].anchor!=profiles[ids[1]].anchor:continue
		var both_loss=ids.all(func(id):return world.knowledge.get(id,[]).any(func(e):return e.get("original_kind",e.get("kind"))=="loss_known" and int(e.get("night",0))==int(world.night)))
		var both_alarm=ids.all(func(id):return world.knowledge.get(id,[]).any(func(e):return e.get("kind")=="drum_heard" and int(e.get("night",0))==int(world.night)))
		var kind="grief" if both_loss else ("alarm" if both_alarm else "quiet")
		var lines=[]
		for i in range(2):lines.append({"resident_id":ids[i],"speech":pair.lines[kind][i],"demeanor":world.people[ids[i]].demeanor})
		var scene={"id":identity,"night":world.night,"street":pair.street,"speakers":ids.duplicate(),"status":"ready","mode":"authored","lines":lines,"cause":kind,"source":"同处一地的交谈"}
		if not valid_scene(scene,world,pair.street):continue
		world.social_scenes.append(scene)
		if not world.social_archive.any(func(e):return e.get("id")==identity):world.social_archive.append(scene.duplicate(true))
		var known={}
		for i in range(2):
			known[ids[i]]={"via":ids[1-i],"night":world.night,"hop":0}
			if not world.people[ids[i]].get("heard_words") is Array:world.people[ids[i]].heard_words=[]
			world.people[ids[i]].heard_words.append({"event_id":identity,"from":ids[1-i],"night":world.night,"speech":lines[1-i].speech})
		if not world.provenance.any(func(e):return e.get("id")==identity):
			world.provenance.append({"id":identity,"night":world.night,"kind":"neighbor_exchange","street":pair.street,"subject":ids[0],"source":ids[0],"known":known,"summary":profiles[ids[0]].name+"说：“"+lines[0].speech+"”；"+profiles[ids[1]].name+"说：“"+lines[1].speech+"”。"})
	world.social_scenes=world.social_scenes.filter(func(e):return int(e.get("night",0))==int(world.night))
	if world.social_archive.size()>36:world.social_archive=world.social_archive.slice(world.social_archive.size()-36)
	_project_knowledge(world)
static func _normalize_facts(world: Dictionary) -> Dictionary:
	# Online snapshots omit the private offline replay cursor, but their
	# existing routes already include all committed dawns in their history.
	var checkpoint=int(world.get("_social_evidence_night",0))
	if not world.has("_social_evidence_night"):
		for report in world.get("history",[]):checkpoint=maxi(checkpoint,int(report.night))
	var indexed={};var normalized=[];var committed={}
	for event in world.provenance:
		if event.get("kind") in ["drum_heard","rescue_seen","loss_known"]:
			event.id="%s:%d:%s:%s"%[event.kind,int(event.night),event.subject,event.street]
		var identity=str(event.id)
		committed[identity]=checkpoint
		if not indexed.has(identity):
			indexed[identity]=event;normalized.append(event)
			continue
		# Coalesce old short IDs and canonical IDs without losing any resident's
		# earliest hearing date or attribution. Other kinds retain their IDs.
		var target: Dictionary=indexed[identity]
		for id in event.get("known",{}):
			var route: Dictionary=event.known[id]
			var old: Dictionary=target.known.get(id,{})
			if old.is_empty() or int(route.night)<int(old.night) or (int(route.night)==int(old.night) and int(route.hop)<int(old.hop)):
				target.known[id]=route.duplicate(true)
	world.provenance=normalized
	return committed
static func _rebuild_evidence(world: Dictionary, profiles: Dictionary):
	# Advance each saved dawn once. Freeze the previous known set before
	# moving a rumor one relationship edge; a rumor never becomes eyewitness.
	# Current alive flags describe the latest dawn, not every historical dawn.
	var losses={}
	for past in world.get("history",[]):
		for person in past.get("lost",[]):losses[person.id]=int(past.night)
	var committed=_normalize_facts(world)
	for report in world.get("history",[]):
		var n=int(report.night)
		if n<=int(world.get("_social_evidence_night",0)):continue
		for event in world.provenance:
			if n<=int(committed.get(str(event.id),0)):continue
			var frozen: Dictionary=event.get("known",{}).duplicate(true)
			for edge in ResidentState.profiles().edges:
				for route in [[edge.a,edge.b],[edge.b,edge.a]]:
					var source_alive=not losses.has(route[0]) or int(losses[route[0]])>n
					var listener_alive=not losses.has(route[1]) or int(losses[route[1]])>n
					if source_alive and listener_alive and frozen.has(route[0]) and int(frozen[route[0]].night)<n and not event.known.has(route[1]):
						event.known[route[1]]={"via":route[0],"night":n,"hop":int(frozen[route[0]].hop)+1}
		var drafts=[]
		if report.alarm:
			var silent=n==8 or (n==9 and int(report.get("trust_before",1))==0)
			drafts.append({"kind":"drum_heard","street":"all","subject":"tower","source":"own_hearing","summary":"鼓楼的更鼓响过，巷里没有人出门。" if silent else "鼓楼的更鼓响过。"})
		if report.get("rescue",false):drafts.append({"kind":"rescue_seen","street":"jing","subject":"granny","source":"own_sight","summary":"井边的人看见更夫下楼，把婆婆从井里救起。"})
		for lost in report.lost:drafts.append({"kind":"loss_known","street":profiles[lost.id].street_id,"subject":lost.id,"source":"neighbors","summary":profiles[lost.id].name+"没有回来，街坊在清晨确认了消息。"})
		for event in drafts:
			event["id"]="%s:%d:%s:%s"%[event.kind,n,event.subject,event.street];event["night"]=n;event["known"]={}
			if world.provenance.any(func(e):return e.get("id")==event.id):continue
			for p in profiles.values():
				var loss_night=int(losses.get(p.id,0))
				if (loss_night==0 or loss_night>n) and (event.street=="all" or event.street==p.street_id):event.known[p.id]={"via":event.source,"night":n,"hop":0}
			world.provenance.append(event)
		world["_social_evidence_night"]=n
	_project_knowledge(world)
static func _project_knowledge(world: Dictionary):
	var knowledge={}
	for id in world.people:knowledge[id]=[]
	for event in world.provenance:
		for id in event.get("known",{}):
			if not knowledge.has(id):continue
			var route: Dictionary=event.known[id]
			var item={"id":event.id,"kind":"street_gossip" if int(route.get("hop",0))>0 else event.kind,"original_kind":event.kind,"night":event.night,"summary":event.summary,"source":event.source}
			if int(route.get("hop",0))>0 and world.people.has(str(route.get("via",""))):
				item["heard_from"]=str(route.via)
				item["heard_night"]=route.night
			knowledge[id].append(item)
	world.knowledge=knowledge
static func record_arrivals(world: Dictionary, previous: Array):
	if not world.get("provenance") is Array:world.provenance=[]
	var profiles={}
	for p in ResidentState.profiles().people:profiles[p.id]=p
	for transfer in world.get("transfers",[]):
		if transfer.get("stage")!="placed" or not profiles.has(transfer.get("to")) or not profiles.has(transfer.get("from")):continue
		if previous.any(func(before):return before.get("transfer_id")==transfer.get("transfer_id") and before.get("stage")=="placed"):continue
		var identity="arrival:"+str(transfer.transfer_id)
		if world.provenance.any(func(e):return e.get("id")==identity):continue
		var sender=str(transfer["from"]);var recipient=str(transfer.to)
		var known={};known[sender]={"via":"own_action","night":world.night,"hop":0};known[recipient]={"via":sender,"night":world.night,"hop":0}
		world.provenance.append({"id":identity,"night":world.night,"kind":"transfer_arrived","street":profiles[recipient].street_id,"subject":recipient,"source":sender,"known":known,"summary":profiles[sender].name+"捎来的东西，已放在"+profiles[recipient].name+"身边。"})
	_project_knowledge(world)
