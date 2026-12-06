class_name ResidentSocial
extends RefCounted
## Offline neighbors have separate local loss scopes and attributed hear-say.
static var _pairs: Array=[]
static func pairs() -> Array:
 if _pairs.is_empty():_pairs=JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/social_scenes.json")).pairs
 return _pairs
static func ensure(w: Dictionary):
 if int(w.get("night",0))<1:return
 if not w.has("social_scenes"):w.social_scenes=[]
 if not w.has("provenance"):w.provenance=[]
 var profiles={}
 for p in ResidentState.profiles().people:profiles[p.id]=p
 for event in w.provenance:
  if int(event.night)>=int(w.night):continue
  var frozen: Dictionary=event.get("known",{}).duplicate(true)
  for edge in ResidentState.profiles().edges:
   for route in [[edge.a,edge.b],[edge.b,edge.a]]:
    if frozen.has(route[0]) and int(frozen[route[0]].night)<int(w.night) and not event.known.has(route[1]) and w.people[route[1]].alive:
     event.known[route[1]]={"via":route[0],"night":w.night,"hop":int(frozen[route[0]].hop)+1}
 for pair in pairs():
  var ids: Array=pair.speakers
  if ids.any(func(id):return not w.people[id].alive):continue
  var identity="social:%d:%s"%[int(w.night),pair.street]
  if w.social_scenes.any(func(e):return e.id==identity):continue
  var grief=ids.all(func(id):return w.people[id].demeanor=="grieving_silent")
  var alarm=not w.history.is_empty() and bool(w.history[-1].alarm)
  var kind="grief" if grief else ("alarm" if alarm else "quiet")
  var lines=[]
  for i in range(2):lines.append({"resident_id":ids[i],"speech":pair.lines[kind][i],"demeanor":w.people[ids[i]].demeanor})
  var scene={"id":identity,"night":w.night,"street":pair.street,"speakers":ids.duplicate(),"status":"ready","mode":"authored","lines":lines,"cause":kind,"source":"同处一地的交谈"}
  w.social_scenes.append(scene)
  var known={}
  for i in range(2):
   var id=ids[i];var other=ids[1-i]
   known[id]={"via":ids[0],"night":w.night,"hop":0}
   if not w.people[id].has("heard_words"):w.people[id].heard_words=[]
   w.people[id].heard_words.append({"event_id":identity,"from":other,"night":w.night,"speech":lines[1-i].speech})
  w.provenance.append({"id":identity,"night":w.night,"kind":"neighbor_exchange","street":pair.street,"subject":ids[0],"source":ids[0],"known":known,"summary":profiles[ids[0]].name+"与"+profiles[ids[1]].name+"在街边说了两句。"})
 w.knowledge=knowledge(w)
 w.social_scenes=w.social_scenes.filter(func(e):return int(e.night)==int(w.night) and e.speakers.all(func(id):return w.people[id].alive))
static func valid_scene(scene,world: Dictionary,street_id: String) -> bool:
 if not scene is Dictionary or scene.get("street")!=street_id or scene.get("night")!=world.get("night"):return false
 if not scene.get("speakers") is Array or scene.speakers.size()!=2 or not scene.get("lines") is Array or scene.lines.size()!=2:return false
 for line in scene.lines:
  if not line is Dictionary or not line.get("speech") is String or line.speech.length()>60 or line.get("resident_id") not in scene.speakers:return false
 return scene.speakers.all(func(id):return world.people.has(id) and world.people[id].alive)

static func advance_evidence(w: Dictionary,r: Dictionary,profiles: Dictionary):
 if not w.has("provenance"):w.provenance=[]
 var n=int(r.night)
 for event in w.provenance:
  var frozen: Dictionary=event.known.duplicate(true)
  for edge in ResidentState.profiles().edges:
   for route in [[edge.a,edge.b],[edge.b,edge.a]]:
    if frozen.has(route[0]) and int(frozen[route[0]].night)<n and not event.known.has(route[1]) and w.people[route[1]].alive:
     event.known[route[1]]={"via":route[0],"night":n,"hop":int(frozen[route[0]].hop)+1}
 var drafts=[]
 if r.alarm:drafts.append({"kind":"drum_heard","street":"all","subject":"tower","source":"own_hearing","summary":"鼓楼的更鼓响过，街坊被唤醒。"})
 if r.get("rescue",false):drafts.append({"kind":"rescue_seen","street":"jing","subject":"granny","source":"fu","summary":"井边的人看见更夫把婆婆救起。"})
 for lost in r.lost:drafts.append({"kind":"loss_known","street":profiles[lost.id].street_id,"subject":lost.id,"source":"neighbors","summary":profiles[lost.id].name+"没有回来，街坊在清晨确认了消息。"})
 for event in drafts:
  event["id"]="%s:%d:%s"%[event.kind,n,event.subject];event["night"]=n;event["known"]={}
  if w.provenance.any(func(e):return e.id==event.id):continue
  for p in profiles.values():
   if w.people[p.id].alive and (event.street=="all" or event.street==p.street_id):event.known[p.id]={"via":event.source,"night":n,"hop":0}
  w.provenance.append(event)
static func knowledge(w: Dictionary) -> Dictionary:
 var result={}
 for id in w.people:result[id]=[]
 for event in w.get("provenance",[]):
  for id in event.get("known",{}):
   var route: Dictionary=event.known[id]
   result[id].append({"id":event.id,"kind":("street_gossip" if int(route.hop)>0 else event.kind),"original_kind":event.kind,"night":event.night,"summary":event.summary,"source":event.source,"heard_from":route.via,"heard_night":route.night})
 return result
