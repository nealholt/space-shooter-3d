extends Node

enum SHIP_TYPE {FIGHTER, CORVETTE, DESTROYER, CAPSHIP_FRIGATE, CARRIER}

# According to this: https://forum.godotengine.org/t/parse-error-referenced-non-existent-resource/95356/5
# "you shouldn’t use preload in autoload script because there will
# be a 'race' of loading files and your program will try to load
# non referenced file or things like that."
# The error is this "Parse Error: referenced non-existent resource"
# and it can be caused by circular references.
var FIGHTER_SCENE:PackedScene = load("res://Ships/fighter.tscn")
var CORVETTE_SCENE:PackedScene = load("res://Ships/corvette.tscn")
var DESTROYER_SCENE:PackedScene = load("res://Ships/destroyer.tscn")
var CAPSHIP_FRIGATE_SCENE:PackedScene = load("res://Ships/capital_ship_frigate.tscn")
var CARRIER_SCENE:PackedScene = load("res://Ships/carrier.tscn")

var NPC_CONTROLLER_SCENE:PackedScene = load("res://Controllers/npc_controller.tscn")


func new_npc_fighter(ship_spawn_res:ShipSpawnResource) -> Ship:
	# Create a new fighter
	var f:Ship
	var movement_stats:ControllerStats
	# Different sized ships have different shield sizes
	var shield_scale:float = 100.0
	
	match ship_spawn_res.ship_type:
		SHIP_TYPE.FIGHTER:
			f = FIGHTER_SCENE.instantiate()
			f.stats = load("res://Ships/Resources/ship_stats_fighter.tres")
			movement_stats = load("res://Controllers/Resources/controller_stats_fighter.tres")
			shield_scale = 20.0
		SHIP_TYPE.CORVETTE:
			f = CORVETTE_SCENE.instantiate()
			f.stats = load("res://Ships/Resources/ship_stats_corvette.tres")
			movement_stats = load("res://Controllers/Resources/controller_stats_fighter.tres")
			shield_scale = 30.0
		SHIP_TYPE.DESTROYER:
			f = DESTROYER_SCENE.instantiate()
			f.stats = load("res://Ships/Resources/ship_stats_destroyer.tres")
			movement_stats = load("res://Controllers/Resources/controller_stats_capship_above.tres")
			shield_scale = 100.0
		SHIP_TYPE.CAPSHIP_FRIGATE:
			f = CAPSHIP_FRIGATE_SCENE.instantiate()
			f.stats = load("res://Ships/Resources/ship_stats_capitalshipfrigate.tres")
			movement_stats = load("res://Controllers/Resources/controller_stats_capship_forward.tres")
			shield_scale = 350.0
		SHIP_TYPE.CARRIER:
			f = CARRIER_SCENE.instantiate()
			f.stats = load("res://Ships/Resources/ship_stats_carrier.tres")
			movement_stats = load("res://Controllers/Resources/controller_stats_capship_carrier.tres")
			shield_scale = 800.0
		_: # Default / Otherwise
			push_error('Unrecognized ship type ',ship_spawn_res.ship_type)
	
	# Attach an NPC controller
	var controller :CharacterBodyControlParent = NPC_CONTROLLER_SCENE.instantiate()
	controller.stats = movement_stats
	f.add_child(controller)
	f.controller = controller
	# Attach a shield
	if ship_spawn_res.with_shield:
		Shield.new_shield(f, shield_scale)
	# Attach new fighter to a particular team node
	Global.add_to_team_group(f, ship_spawn_res.team)
	# Position and orient the fighter
	f.global_position = ship_spawn_res.pos
	# I added 
	# direction.rotated(Vector3.RIGHT, PI/2.0)
	# on the next line to avoid the warning:
	# "look_at target and up vectors are colinear" but I'm concerned
	# that colinearity can still occur at certain orientations.
	f.look_at(ship_spawn_res.pos + ship_spawn_res.direction, ship_spawn_res.direction.rotated(Vector3.RIGHT, PI/2.0))
	return f
