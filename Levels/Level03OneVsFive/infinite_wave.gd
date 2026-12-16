extends Level

# Infinite Wave Survival: survive a certain number of enemy waves for 1, 2, or 3 stars.
# -wave 1: 1 fighter
# -wave 2: 1 destroyer
# -wave 3: fighters + destroyers in a 2/1 ratio
# -wave n: same as wave n-3 but x3
# -every even numbered set of 3 (after wave 0) has half
#  as many ships but with shields
# -Every 8th wave is a carrier

@onready var enemy_team: TeamSetup = $RedTeam

const SPAWN_DELAY:float = 5.0

const WAVES4STAR1:int = 6
const WAVES4STAR2:int = 12
const WAVES4STAR3:int = 18

var current_wave:int = 0


func _ready() -> void:
	super._ready()
	spawn.call_deferred()


func spawn() -> void:
	# Every third wave uses the same set of ships, but 3x more
	# than the previous set of 3 waves. So divide by 3 and
	# round down, but then multiply that by 3. Have a minimum
	# of 1. So, this should go:
	# 1, 1, 1, 3, 3, 3, 6, 6, 6, and so on
	var multiplier:int = max(int(current_wave/3.0)*3, 1)
	#print('Test multiplier START')
	#for test_current_wave:int in 30:
		#print(max(int(test_current_wave/3.0)*3, 1))
	#print('Test multiplier END')
	
	# Every even numbered set of 3 (after wave 0) has half
	# as many ships but with shields
	var use_shields:bool = (multiplier % 2)==0
	if use_shields:
		multiplier = int(multiplier / 2.0)
	
	# Increment current wave
	current_wave += 1

	var wave:Array[ShipSpawnResource]
	
	# Every 8th wave is a carrier battle
	if (current_wave % 8) == 0:
		wave = construct_wave(multiplier, ShipSpawner.SHIP_TYPE.CARRIER, Vector3.ZERO, use_shields)
		print('carrier battle')
		spawn_wave(wave, SPAWN_DELAY)
	
	# Spawn fighters, destroyers, or a combination
	match (current_wave % 3):
		1:
			print('fighters + shields ',use_shields)
			wave = construct_wave(multiplier, ShipSpawner.SHIP_TYPE.FIGHTER, Vector3.ZERO, use_shields)
		2:
			print('destroyers + shields ',use_shields)
			wave = construct_wave(multiplier, ShipSpawner.SHIP_TYPE.DESTROYER, Vector3.ZERO, use_shields)
		0:
			print('fighters and destroyers + shields ',use_shields)
			wave = construct_wave(multiplier*2, ShipSpawner.SHIP_TYPE.FIGHTER, Vector3.ZERO, use_shields)
			# TODO Should calculate this offset so the two ship types
			# don't spawn on top of each other. OR come up with a system
			# for the ships to spawn in on the same grid.
			var offset:Vector3 = Vector3(0,0,1500)
			wave.append_array(construct_wave(multiplier, ShipSpawner.SHIP_TYPE.DESTROYER, offset, use_shields))
	# Spawn
	spawn_wave(wave, SPAWN_DELAY)


func construct_wave(
	count:int,
	typ:ShipSpawner.SHIP_TYPE,
	offset:Vector3=Vector3.ZERO,
	use_shields:bool=false
) -> Array[ShipSpawnResource]:
	var wave:Array[ShipSpawnResource] = []
	var res:ShipSpawnResource
	# Spawn in the ships in a cube formation so they don't appear
	# on top of each other
	# TODO the "magic number" 100 for the width will have to be
	# a calculated value at some point. This is NOT sufficient
	# for carriers, and probably too close for destroyers.
	var pos:Array[Vector3] = get_cube_positions(count, 100)
	# Populate wave array
	for i:int in count:
		# Construct ShipSpawnResources for current wave
		res = ShipSpawnResource.new()
		res.ship_type = typ
		# Always just put the wave ahead of the player, but spread
		# out the ships so they don't warp in on top of each other
		res.pos = Ship.player.global_position + Ship.player.transform.basis.z * -1500.0 + offset + pos[i]
		res.with_shield = use_shields
		wave.push_back(res)
	return wave


func spawn_wave(wave:Array[ShipSpawnResource], delay:float) -> void:
	for w:ShipSpawnResource in wave:
		# TODO 0.2 is random percent that delay will be decreased
		WarpIn.new_warpin(w, self, delay, 0.2)


# Returns an array of n Vector3s arranged in a cube with dimensions
# cube root of n, where each grid cell has a width of width.
# Position within the cell is randomized by +-rand_dist
func get_cube_positions(n:int, width:float, rand_radius:float=0.0) -> Array[Vector3]:
	var to_return:Array[Vector3] = []
	to_return.resize(n) # Preallocate
	# cubed root rounded up. Used for the number of rows, columns,
	# and pages of the cube.
	var root:int = int( ceilf( pow(n, 1.0/3.0) ) )
	# Populate the to_return array with positions in the cube
	var index:int = 0
	for i:int in root:
		for j:int in root:
			for k:int in root:
				if to_return.size() <= index: break
				to_return[index] = Vector3(i,j,k)*width
				index += 1
	# Add in random adjustments if they are non zero
	if rand_radius <= 0.0: return to_return
	for i:int in to_return.size():
		to_return[i] += Vector3(
			randf_range(-rand_radius,rand_radius),
			randf_range(-rand_radius,rand_radius),
			randf_range(-rand_radius,rand_radius)
		)
	return to_return


# Override parent class function
func check_win_loss(dead_thing:Ship) -> void:
	# If there is no end screen, return.
	# There's nothing to do here.
	if !end_screen: return
	
	# Update elapsed time
	end_screen.time_label.text = 'Elapsed Time '+get_elapsed_time()
	
	# If the player died...
	if Ship.player == dead_thing:
		# Victory if player completed sufficient waves
		if WAVES4STAR3 < current_wave:
			end_screen.victory([true, true, false])
		elif WAVES4STAR2 < current_wave:
			end_screen.victory([true, true, false])
		elif WAVES4STAR1 < current_wave:
			end_screen.victory([true, false, false])
		else:
				end_screen.defeat()
		# Prevent reactivation of end_screen.
		EventsBus.ship_died.disconnect(check_win_loss)
	# Otherwise, something other than the player died.
	
	# If a friendly died, stop early
	if dead_thing.ally_team != enemy_team.team:
		return
	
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
	spawn()


# Override parent class function
func get_level_description() -> String:
	return 'Fight through infinite waves of enemies.\n'+\
	str(WAVES4STAR3)+' waves for 3 ships.\n'+\
	str(WAVES4STAR2)+' waves for 2 ships.\n'+\
	str(WAVES4STAR1)+' waves for 1 ship.'
