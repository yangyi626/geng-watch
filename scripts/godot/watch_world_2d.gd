class_name WatchWorld
extends Node2D
## Flat scene state shared with the illustrated later chapters.
var time = 0.0
var mode = "menu"
var focus_direction = "sea"
var pulse = 0.0
var cinematic_time = 0.0
var reduced_motion = false
var low_quality = false
var prologue_person: Node2D
var prologue_leaving = false
var prologue_walk = 0.0
var current_state = {}
func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	prologue_person = Node2D.new()
	add_child(prologue_person)
	prologue_person.hide()
func set_mode(next: String):
	mode = next
	prologue_person.visible = next == "prologue"
func set_focus(id: String): focus_direction = id
func update_town(state: Dictionary): current_state = state
func set_quality(low: bool,reduced: bool): low_quality = low; reduced_motion = reduced
func strike_drum(): pulse = 1.0
func begin_prologue():
	set_mode("prologue")
	prologue_leaving = false
	prologue_walk = 0
func depart_prologue(): prologue_leaving = true
func prepare_dawn(state: Dictionary,_report: Dictionary,at: float):
	current_state = state
	cinematic_time = at
func _process(delta: float):
	if not reduced_motion: time += delta
	pulse = maxf(0,pulse-delta*2)
	if mode == "dawn": cinematic_time += delta
	if prologue_leaving: prologue_walk += delta
