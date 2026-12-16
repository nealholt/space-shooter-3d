extends Node

# This script is merely supposed to periodically fire its
# parent gun. This is only used in the "Shooting Gallery"
# aka "Shipyard" scene and its purpose is mainly to test the
# near-miss detector that plays the whoosh noise as a 
# laser bolt goes sailing past.

@onready var gun:Gun = $".."

func _ready() -> void:
	setup_gun.call_deferred()

func setup_gun() -> void:
	gun.setup_from_resource(gun.stats)

func _on_timer_timeout() -> void:
	var sd:ShootData = ShootData.new()
	sd.set_gun(gun)
	gun.shoot(sd)
