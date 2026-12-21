class_name Weakpoint extends Node3D

signal destroyed

@export var hitpoints:int = 10
var is_dead:bool = false

func _ready() -> void:
	$HealthComponent.set_max_health(hitpoints)

func _on_health_component_died() -> void:
	# It's important to set is_dead before emitting
	# so the health component can check if all the
	# weakpoints have been destroyed.
	is_dead = true
	destroyed.emit()
	#VfxManager.play(VisualEffectSetting.VISUAL_EFFECT_TYPE.SHIELD_EXPLOSION, global_position)
	#AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.POP, global_position)
	AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.FALLING_HIT, global_position)
	Callable(queue_free).call_deferred()
