extends Node

var current_state : State
@onready var grounded_state = $Grounded
@onready var airborne_state = $Airborne
@onready var ground_slide_state = $Ground_Slide
@onready var air_slide_state = $Air_Slide
@onready var wall_bounce_state = $Wall_Bounce

var states : Dictionary

func _ready() -> void:
	states = {
		"Grounded": grounded_state,
		"Airborne": airborne_state,
		"GroundSlide": ground_slide_state,
		"AirSlide": air_slide_state,
		"WallBounce": wall_bounce_state
	}
	for state in states.values():
		state.player = get_parent()
		state.state_machine = self

func change_state(new_state_key : String) -> void:
	var new_state = states[new_state_key]
	
	if current_state == new_state:
		return
	
	if current_state:
		current_state.exit()
	current_state = new_state
	current_state.enter()

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)
