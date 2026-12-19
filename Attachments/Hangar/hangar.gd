class_name Hangar extends Node3D
# The hangar spawns ships on a timer.
# For now it spawns NPC fighters and is
# attached to the carrier.

@onready var timer_micro: Timer = $TimerMicro

# The hanger will spawn ships for this team
var team:String

# How many ships to spawn per flight.
@export var ships_per_flight :int = 3
var ships_launched :int = 0

func _on_timermacro_timeout() -> void:
	# Reset cound of ships launched with this flight
	ships_launched = 0
	# Launch first ship and start timer to launch more
	_on_timermicro_timeout()


func _on_timermicro_timeout() -> void:
	if global_transform.basis.z.length() < 0.01:
		push_error('ERROR in hangar.gd: Vector too short. I\'m trying to suss out a different error and I thought this might be the issue.')
	# Spawn a new ship on the hangar's team, at the
	# hangar's location, facing the direction the
	# hangar's -z axis is facing.
	# false for no shield.
	var ship_spawn_res:ShipSpawnResource = ShipSpawnResource.new()
	ship_spawn_res.team = team
	ship_spawn_res.pos = global_position
	ship_spawn_res.direction = -global_transform.basis.z
	ShipSpawner.new_npc_fighter(ship_spawn_res)
	ships_launched += 1
	# If we're not finished with this flight, start the timer to launch another
	if ships_launched < ships_per_flight:
		timer_micro.start()


func set_team(t:String) -> void:
	team = t
