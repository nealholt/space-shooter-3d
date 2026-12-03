class_name EngineAV extends Node3D

# This class manages the audio visual aspects of
# ship engines.
# For now there is just some audio.

# Audio came from here originally:
# https://imgur.com/gallery/f-18-carrier-catapult-assisted-takeoff-JcPruZg
# I (Neal) edited it in Audacity.

@export var afterburner_volume:float = -15 # dB
@export var afterburner_pitch:float = 1.5

@export var default_volume:float = -25 # dB
@export var default_pitch:float = 1.0

@export var drift_volume:float = -40 # dB
@export var drift_pitch:float = 0.01 # I got an error...
# ...when I tried to set drift_pitch to 0.0

@export var brake_volume:float = -30 # dB
@export var brake_pitch:float = 0.3

@onready var engine_audio :AudioStreamPlayer3D = $AudioStreamPlayer3D
var tween:Tween

# Use state to control whether or not to change audio
var state :PlayerMovement4.EngineState = PlayerMovement4.EngineState.DEFAULT

var controller:PlayerMovement4


func _ready() -> void:
	engine_audio.play()


func _process(_delta: float) -> void:
	if !controller:
		push_error('No controller in EngineAV. Was this on purpose? Typically player controller is connected to EngineAV.')
		set_process(false)
		return
	if !('state' in controller):
		push_error('In EngineAV, Controller doesn\'t have a state.')
		set_process(false)
		return
	if !(controller.state is PlayerMovement4.EngineState):
		push_error('In EngineAV, Controller\'s state is the wrong type.')
		set_process(false)
		return
	# Update only when the state changes. Stop early if no change
	if state == controller.state: return
	# Update state
	state = controller.state
	# Kill any old tweens
	# Official documentation recommends this pattern for
	# cutting off the old tween and starting a new one
	#https://docs.godotengine.org/en/stable/classes/class_tween.html
	if tween: tween.kill()
	# Tween to new audio
	match state:
		PlayerMovement4.EngineState.DEFAULT:
			shift2default(2.0)
		PlayerMovement4.EngineState.AFTERBURNER:
			shift2afterburners(4.0)
		PlayerMovement4.EngineState.DRIFT:
			shift2drift(1.0)
		PlayerMovement4.EngineState.BRAKE:
			shift2brake(0.0)


func shift2default(time:float) -> void:
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(engine_audio, "volume_db", default_volume, time)
	tween.tween_property(engine_audio, "pitch_scale", default_pitch, time)

func shift2afterburners(time:float) -> void:
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(engine_audio, "volume_db", afterburner_volume, time)
	tween.tween_property(engine_audio, "pitch_scale", afterburner_pitch, time)

func shift2drift(time:float) -> void:
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(engine_audio, "volume_db", drift_volume, time)
	tween.tween_property(engine_audio, "pitch_scale", drift_pitch, time)

func shift2brake(_time:float) -> void:
	# This one doesn't tween, but snaps to
	# desired values
	engine_audio.volume_db = brake_volume
	engine_audio.pitch_scale = brake_pitch
