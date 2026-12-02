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
	print('spawning wave in ',delay,' seconds') # TODO TESTING
	for w:ShipSpawnResource in wave:
		# 0.2 is random percent that delay will be decreased
		WarpIn.new_warpin(w, self, delay, 0.2)


# Override parent class function
func check_win_loss(dead_thing:Ship) -> void:
	print('ship died. ',enemy_team.get_child_count()-1,' hostiles remaining') # TODO TESTING
	
	# If a friendly died, check for level lost
	if dead_thing.ally_team != enemy_team.team:
		super.check_win_loss(dead_thing)
		return
	# Otherwise an enemy died.
	
	# Stop early if more enemies remain. 
	# This function will trigger when last enemy dies, but they
	# won't have despawned yet, that's why it's 1 < instead of
	# zero. The last enemy must be the one that just died.
	if 1 < enemy_team.get_child_count(): return
	
	# Advance to next wave if all enemies cleared.
	current_wave += 1
	print('advancing to wave ',current_wave) # TODO TESTING
	
	if 2 == current_wave:
		adjust_wave_and_spawn(wave2, time_to_wave2, wave2_offset)
		# TODO DELETEME
		# Reposition wave2 relative to player position
		#for w:ShipSpawnResource in wave2:
			#w.pos += Ship.player.global_position + wave2_offset
			#w.direction = -wave2_offset
		#spawn_wave.call_deferred(wave2, time_to_wave2)

	elif 3 == current_wave:
		adjust_wave_and_spawn(wave3, time_to_wave3, wave3_offset)
		# TODO DELETEME
		# Reposition wave3 relative to player position
		#for w:ShipSpawnResource in wave3:
			#w.pos += Ship.player.global_position + wave3_offset
			#w.direction = -wave3_offset
		#spawn_wave.call_deferred(wave3, time_to_wave3)
		# Begin timer for recurring wave 3 spawn
		# unless it's already begun
		if timer.is_stopped():
			print('Starting timer for recurring wave 3') # TODO TESTING
			timer.start(time_to_wave3_recurring)
	
	# Only check win loss if waves 1,2, and 3 have been completed
	elif 3 < current_wave:
		super.check_win_loss(dead_thing)


# Spawn recurring waves during wave 3
func _on_timer_timeout() -> void:
	print('Spawning recurring wave 3') # TODO TESTING
	adjust_wave_and_spawn(wave3_recurring, time_to_wave3_recurring, wave3_recurring_offset)
	# TODO DELETEME
	# Reposition wave3_recurring relative to player position
	#for w:ShipSpawnResource in wave3_recurring:
		#w.pos += Ship.player.global_position + wave3_recurring_offset
		#w.direction = -wave3_recurring_offset
	#spawn_wave.call_deferred(wave3_recurring, time_to_wave3_recurring)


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
