extends Level

@onready var camera_3d: Camera3D = $Camera3D

# This bool controls whether the level is playable (true)
# in which case camera_3d is freed and the player ship is kept
# or the player is freed and the camera_3d is kept
# as when we want to use this for the background of the
# main menu.
var playable:bool = true

func _ready() -> void:
	super._ready()
	
	pass
