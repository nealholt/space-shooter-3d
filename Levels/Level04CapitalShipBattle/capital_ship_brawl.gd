extends Level

@onready var enemy_team: TeamSetup = $RedTeam

@onready var camera_3d: Camera3D = $Camera3D
@onready var player: Ship = $BlueTeam/Player

# Enemy wave to spawn in every 90 seconds
@export var wave:Array[ShipSpawnResource]

# This bool controls whether the level is playable (true)
# in which case camera_3d is freed and the player ship is kept
# or the player is freed and the camera_3d is kept
# as when we want to use this for the background of the
# main menu.
var playable:bool = true

# How fast to finish to get various amounts of stars/ship icons
var time_to_3_stars:float = 240.0
var time_to_2_stars:float = 300.0
var time_to_1_star:float = 360.0


func _ready() -> void:
	super._ready()
	
	if playable:
		camera_3d.queue_free.call_deferred()
	else:
		player.queue_free()
		camera_3d.current = true


# Override parent class function
func check_win_loss(dead_thing:Ship) -> void:
	# If the level is in "not playable" mode, don't ever
	# transition to the end screen, no matter what.
	# This will be the case when the level is being used
	# as a background to the main menu. I could spawn in
	# more ships, but for now, this is fine.
	if !playable: return
	# If there is no end screen, return.
	# There's nothing to do here.
	if !end_screen: return
	
	# Update elapsed time
	end_screen.time_label.text = 'Elapsed Time '+get_elapsed_time()
	
	# If the player died...
	if Ship.player == dead_thing:
		end_screen.defeat()
		# Prevent reactivation of end_screen.
		EventsBus.ship_died.disconnect(check_win_loss)
		return
	
	# If a friendly died, stop early
	if dead_thing.ally_team != enemy_team.team: return
	# Otherwise an enemy died.
	
	# Stop early if more enemy capital ships remain.
	if enemy_team.any_capital_ships_remain(): return
	# Otherwise victory
	
	# Award stars / ship icons
	var awards:Array[bool] = [
		elapsed_time < time_to_1_star,
		elapsed_time < time_to_2_stars,
		elapsed_time < time_to_3_stars
	]
	end_screen.victory(awards)
	# Prevent reactivation of end_screen.
	EventsBus.ship_died.disconnect(check_win_loss)


# Override parent class function
func get_level_description() -> String:
	return 'Defeat enemy capital ships in\n'+\
	str(int(time_to_3_stars))+' seconds for 3 ships,\n'+\
	str(int(time_to_2_stars))+' seconds for 2 ships,\n'+\
	str(int(time_to_1_star))+' seconds for 1 ship.'


func _on_timer_timeout() -> void:
	# 4.0 is time it takes this wave to spawn in, basically
	# it's the duration of the warp in animation.
	spawn_wave.call_deferred(wave, 4.0)
