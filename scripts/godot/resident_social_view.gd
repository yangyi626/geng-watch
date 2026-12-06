class_name ResidentSocialView
extends Control
## A readable, unsolicited exchange on the existing street, never a chat UI.
var street_view: Control
var connection: ResidentClient
var scene: Dictionary={}
var age=0.0
var dwell=0.0
var active_speaker=""
var captions: Array=[]
var origin: Label
var last_street=""
var consumed: Dictionary={}
var residue: Dictionary={}
var residue_age=0.0
var residue_checked=""
func setup(host: Control):
 street_view=host;connection=host.client
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 for i in range(2):
  var label=Label.new();label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  label.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));label.add_theme_font_size_override("font_size",22)
  label.add_theme_color_override("font_color",Color("efe6d4"));label.add_theme_color_override("font_shadow_color",Color.BLACK)
  label.add_theme_constant_override("shadow_offset_x",1);label.add_theme_constant_override("shadow_offset_y",2)
  var box=StyleBoxFlat.new();box.bg_color=Color(.035,.045,.05,.82);box.set_content_margin_all(10);box.corner_radius_top_left=3;box.corner_radius_bottom_right=3
  label.add_theme_stylebox_override("normal",box);add_child(label);captions.append(label);label.hide()
 origin=Label.new();origin.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));origin.add_theme_font_size_override("font_size",17)
 origin.add_theme_color_override("font_color",Color("d8c6a0"));add_child(origin);origin.hide()
func cancel():
 scene={};active_speaker="";age=0
 for label in captions:label.hide()
 origin.hide()
func _residue_candidate():
 var key=str(connection.world.get("night",0))+":"+last_street
 if residue_checked==key:return
 residue_checked=key
 for event in connection.world.get("provenance",[]):
  for listener in event.get("known",{}):
   var route: Dictionary=event.known[listener]
   if not street_view.people.has(listener) or street_view.people[listener].street_id!=last_street:continue
   var via=str(route.get("via",""))
   if int(route.get("night",-1))!=int(connection.world.night) or int(route.get("hop",0))!=1 or not street_view.people.has(via):continue
   var marker="heard:"+str(event.id)+":"+listener
   if connection.social_seen.has(marker):continue
   connection.remember_social(marker)
   residue={"listener":listener,"via":via,"summary":str(event.get("summary",""))};residue_age=0
   return
func _process(delta: float):
 if not street_view.visible or connection.world.is_empty() or street_view.director.game.is_paused:cancel();dwell=0;return
 if last_street!=street_view.street:cancel();dwell=0;last_street=street_view.street;residue={};_residue_candidate()
 if street_view.selected!="" or street_view.waiting:cancel();dwell=0;return
 dwell+=delta
 if not residue.is_empty():
  residue_age+=delta
  var person=street_view.people[residue.listener]
  var via=street_view.people[residue.via]
  origin.visible=true;origin.text=via.name+"方才捎来的话，"+person.name+"还记着。"
  origin.position=Vector2(22,street_view.size.y*.22);origin.size=Vector2(620,48)
  origin.add_theme_color_override("font_shadow_color",Color.BLACK);origin.add_theme_constant_override("shadow_offset_y",2)
  origin.modulate.a=minf(clampf(residue_age/.6,0,1),clampf((2.5-residue_age)/.7,0,1))
  if residue_age<2.5:return
  origin.hide();residue={}
 if scene.is_empty():
  if dwell<3:return
  for candidate in connection.world.get("social_scenes",[]):
   if not ResidentSocial.valid_scene(candidate,connection.world,last_street):continue
   if consumed.has(candidate.id) or connection.social_seen.has(candidate.id):continue
   scene=candidate.duplicate(true);age=0;consumed[scene.id]=true;connection.remember_social(scene.id);break
  if scene.is_empty():return
 if not ResidentSocial.valid_scene(scene,connection.world,last_street):cancel();return
 # Mouse proximity explicitly requested, but ordinary mouse motion alone is irrelevant.
 if street_view.hovered in scene.speakers:cancel();return
 age+=delta
 var hold0=maxf(4.5,scene.lines[0].speech.length()/5.0)
 var hold1=maxf(4.5,scene.lines[1].speech.length()/5.0)
 var second_start=hold0+.8
 var index=0 if age<second_start else 1
 var local_age=age if index==0 else age-second_start
 var hold=hold0 if index==0 else hold1
 active_speaker=scene.lines[index].resident_id if local_age<hold else ""
 var s=street_view.get_viewport_rect().size
 for i in range(2):
  var label: Label=captions[i]
  label.visible=i==index and local_age<hold
  if not label.visible:continue
  var line: Dictionary=scene.lines[i];var p=street_view.people[line.resident_id]
  label.text=p.name+"："+line.speech
  label.add_theme_font_size_override("font_size",26 if street_view.director.game.settings.large_text else 22)
  var hit=street_view.scene_layout.hit_rectangle(line.resident_id)
  var anchor=street_view.scene_layout.project(Vector2(hit.get_center().x,hit.position.y),s,street_view.focus_scale)
  label.position=Vector2(clampf(anchor.x-180,12,s.x-372),clampf(anchor.y-115,s.y*.2,s.y*.7));label.size=Vector2(360,94)
  label.modulate.a=minf(clampf(local_age/.65,0,1),clampf((hold-local_age)/.65,0,1))
 origin.visible=false # Source details belong in the optional record, not a label on each breath.
 if age>=second_start+hold1+.6:cancel()
func listens(id: String) -> bool:
 return not scene.is_empty() and id in scene.speakers and active_speaker!=""
