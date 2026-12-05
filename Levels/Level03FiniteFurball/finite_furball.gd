extends Level

@onready var enemy_team: TeamSetup = $RedTeam
@onready var timer: Timer = $Timer

var current_wave:int = 1

@export var wave1:Array[ShipSpawnResource]
var time_to_wave1:float = 12.0 ## Seconds

@export var wave2:Array[ShipSpawnResource]
var time_to_wave2:float = 5.0 ## Seconds
var wave2_offset:Vector3 = Vector3(200, -200, -700)

@export var wave3:Array[ShipSpawnResource]
var time_to_wave3:float = 5.0 ## Seconds
var wave3_offset:Vector3 = Vector3(-400, 700, -900)

# Spawn this repeatedly during wave 3 every time the
# timer goes off. Don't start timer until wave 3 begins.
@export var wave3_recurring:Array[ShipSpawnResource]
var time_to_wave3_recurring:float = 5.0 ## Seconds
var wave3_recurring_offset:Vector3 = Vector3(0, 0, -1200)


func _ready() -> void:
	super._ready()
	spawn_wave.call_deferred(wave1, time_to_wave1)


func spawn_wave(wave:Array[ShipSpawnResource], delay:float) -> void:
	for w:ShipSpawnResource in wave:
		# 0.2 is random percent that delay will be decreased
		WarpIn.new_warpin(w, self, delay, 0.2)


# Override parent class function
func check_win_loss(dead_thing:Ship) -> void:
	# Some of the following is duplicated from the overriden 
	# parent function, but at present there's no other way
	# to die and still win, but I want this level to give
	# stars and a "win" if you die after completing a wave or two
	
	# If there is no end screen, return.
	# There's nothing to do here.
	if !end_screen: return
	# If the player died...
	if Ship.player == dead_thing:
		# Update elapsed time
		end_screen.time_label.text = 'Elapsed Time '+get_elapsed_time()
		# Victory if played completed at least one wave
		match current_wave:
			1:
				end_screen.defeat()
			2:
				end_screen.victory([true, false, false])
			3:
				end_screen.victory([true, true, false])
		# Prevent reactivation of end_screen.
		EventsBus.ship_died.disconnect(check_win_loss)
	# Otherwise, something other than the player died.
	
	# If a friendly died, stop early
	if dead_thing.ally_team != enemy_team.team:
		return
	# Otherwise an enemy died.
	
	# Stop early if more enemy ships remain. 
	# This function will trigger when last enemy dies, but they
	# won't have despawned yet, that's why it's 1 < instead of
	# zero. The last enemy must be the one that just died.
	# You CANNOT just check
	#if 1 < enemy_team.get_child_count(): return
	# because projectiles are parented to the enemy_team node
	var enemy_count:int = 0
	for n:Node in enemy_team.get_children():
		if n is Ship:
			enemy_count += 1
	if 1 < enemy_count: return
	
	# Advance to next wave if all enemies cleared.
	current_wave += 1
	
	if 2 == current_wave:
		adjust_wave_and_spawn(wave2, time_to_wave2, wave2_offset)
	
	elif 3 == current_wave:
		adjust_wave_and_spawn(wave3, time_to_wave3, wave3_offset)
		# Begin timer for recurring wave 3 spawn
		# unless it's already begun
		if timer.is_stopped():
			timer.start()
	
	# Victory!
	elif 3 < current_wave:
		# Update elapsed time
		end_screen.time_label.text = 'Elapsed Time '+get_elapsed_time()
		# Display victory with 3/3
		end_screen.victory([true, true, true])
		# Prevent reactivation of end_screen.
		EventsBus.ship_died.disconnect(check_win_loss)


# Spawn recurring waves during wave 3
func _on_timer_timeout() -> void:
	adjust_wave_and_spawn(wave3_recurring, time_to_wave3_recurring, wave3_recurring_offset)


# Reposition the given wave relative to the player with the given offset
# then spawn in the wave with a time_to_wave delay.
# This is done so that the spawn in always occurs a particular
# orientation and distance from the player, regardless of where
# the player moves to in the battle volume.
func adjust_wave_and_spawn(
	wave:Array[ShipSpawnResource],
	time_to_wave:float,
	wave_offset:Vector3
) -> void:
	for w:ShipSpawnResource in wave:
		w.pos += Ship.player.global_position + wave_offset
		w.direction = -wave_offset
	spawn_wave.call_deferred(wave, time_to_wave)


# Override parent class function
func get_level_description() -> String:
	return 'Fight through a wave of enemies to win.\n'+\
	'3 waves for 3 ships.\n'+\
	'2 waves for 2 ships.\n'+\
	'1 wave for 1 ship.'
