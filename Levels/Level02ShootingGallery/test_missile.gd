extends Node

# The purpose of this script is to test missiles. It should
# launch a missile at the player when the timer goes off
# if the player is in range.

@export var my_range:float = 3800.0 ## meters

@onready var gun:Gun = $".."
@onready var player:Ship = $"../../../BlueTeam/Corvette"

func _ready() -> void:
	setup_gun.call_deferred()

func setup_gun() -> void:
	gun.setup_from_resource(gun.stats)

func _on_timer_timeout() -> void:
	if my_range*my_range < gun.global_position.distance_squared_to(player.global_position):
		return
	var sd:ShootData = ShootData.new()
	sd.set_gun(gun)
	sd.target = player.get_hitbox()
	gun.shoot(sd)
