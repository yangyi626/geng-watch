class_name ResidentReactions
extends RefCounted
## Shared authored data; the evidence argument contains only this person's knowledge.
static var _data: Dictionary = {}
static func data() -> Dictionary:
	if _data.is_empty():_data=JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/reactions.json"))
	return _data
static func select(id: String,evidence: Array,report: Dictionary,profiles: Dictionary) -> Dictionary:
	var n=int(report.night)
	var authored: Dictionary=data().people[id]
	var selected: Dictionary={}
	var best=-100
	var best_night=-1
	for event in evidence:
		if event.get("original_kind",event.get("kind"))!="loss_known":continue
		var relation=""
		for edge in profiles.edges:
			if (edge.a==id and edge.b==event.subject) or (edge.b==id and edge.a==event.subject):relation=edge.type;break
		var grief: Dictionary=authored.grief
		var days=int(grief.family_days if relation in data().close_relations else (grief.familiar_days if relation in data().familiar_relations else grief.neighbor_days))
		var remaining=days-(n-int(event.get("heard_night",event.night)))
		if remaining+int(grief.settle_days)<=0:continue
		if remaining<best:continue
		if remaining==best and int(event.night)<best_night:continue
		if remaining==best and int(event.night)==best_night and not selected.is_empty() and str(event.subject)<=str(selected.subject):continue
		best=remaining;best_night=int(event.night)
		selected=grief.duplicate(true)
		selected.demeanor="grieving_silent" if remaining>0 else "working_calm"
		selected.kind="grief" if remaining>0 else "grief_settling"
		if remaining<=0:selected.merge({"gesture":"slow_work","labor_rate":.86,"labor_gain":-1.5},true)
		selected.subject=event.subject;selected.source_night=int(event.night)
	if selected.is_empty():
		selected=authored.false_alarm.duplicate(true) if report.get("alarm",false) and int(report.get("threat",0))==0 else authored.quiet.duplicate(true)
		selected.kind="false_alarm" if report.get("alarm",false) and int(report.get("threat",0))==0 else "quiet"
		selected.source_night=n;selected.subject="tower" if selected.kind=="false_alarm" else id
	selected.night=n
	return selected
static func local_losses(reports: Array,profiles: Dictionary) -> Dictionary:
	# Rebuild the same frozen one-edge-per-morning audience as the server. This
	# is presentation knowledge, never a grant to know every dead resident.
	var people={};var alive={};var events=[]
	for p in profiles.people:people[p.id]=p;alive[p.id]=true
	for report in reports:
		var n=int(report.night)
		for person in report.lost:alive[person.id]=false
		for event in events:
			var frozen: Dictionary=event.known.duplicate(true)
			for listener in people:
				if frozen.has(listener) or not alive[listener]:continue
				var neighbors=[]
				for edge in profiles.edges:
					if listener in [edge.a,edge.b]:neighbors.append(edge.a if edge.b==listener else edge.b)
				var candidates=[]
				for speaker in frozen:
					if speaker in neighbors and alive[speaker] and int(frozen[speaker].night)<n:candidates.append(speaker)
				if candidates.is_empty() and people[listener].street_id=="bridge":
					for speaker in ["chen","tian"]:
						if frozen.has(speaker) and alive[speaker] and int(frozen[speaker].night)<n:candidates.append(speaker)
				if not candidates.is_empty():
					candidates.sort();var source=candidates[0]
					event.known[listener]={"via":source,"night":n,"hop":int(frozen[source].hop)+1}
		for person in report.lost:
			var known={}
			for listener in people:
				if alive[listener] and people[listener].street_id==people[person.id].street_id:known[listener]={"via":"neighbors","night":n,"hop":0}
			events.append({"kind":"loss_known","night":n,"subject":person.id,"known":known})
	var result={}
	for id in people:
		result[id]=[]
		for event in events:
			if not event.known.has(id):continue
			var item={"kind":"loss_known","night":event.night,"subject":event.subject}
			var route: Dictionary=event.known[id]
			if int(route.hop)>0:item.merge({"kind":"street_gossip","original_kind":"loss_known","heard_night":route.night},true)
			result[id].append(item)
	return result
