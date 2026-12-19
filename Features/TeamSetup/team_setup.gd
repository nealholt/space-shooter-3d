class_name TeamSetup extends Node3D

# This script should be attached to organizational nodes
# holding all members of a given team. The purpose of
# this script is to consolidate all the code that sets
# team colors and groups for opposing teams.

# Static references to red and blue teams.
static var red_team:TeamSetup = null
static var blue_team:TeamSetup = null

@export var team : String = "red team"
var color:Color = Color.RED
var reticle_color:Color = Color.GREEN
var enemy:String = "blue team"
var team_material:String = "res://Assets/Materials/red_team_material.tres"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Set up team colors and static references
	if team == "blue team":
		color = Color.BLUE
		reticle_color = Color.WHITE
		enemy = "red team"
		team_material = "res://Assets/Materials/blue_team_material.tres"
		blue_team = self
	else:
		red_team = self
	# Set team properties for all children of self
	# and all their children and children's children,
	# and so on
	set_team_properties(self)


func set_team_properties(parent_node:Node3D) -> void:
	# Loop through parent_node, all its children, and all
	# their children's children's children
	var children:Array = Global.get_all_children(parent_node)
	# Add in the parent
	children.push_back(parent_node)
	# Set teams and team colors of all
	# relevant nodes that are encountered.
	for child:Node in children:
		# Members of the "team member" group are assigned to the
		# 'red team' or 'blue team' which are used for targeting
		# by character_body_control_parent.select_target_screen_center
		if child.is_in_group("team member"):
			child.add_to_group(team)
		
		# This may be outdated and not needed now
		# that I have the BlenderModel class (see below)
		if child.is_in_group("team color"):
			var newMaterial :StandardMaterial3D = StandardMaterial3D.new()
			# Set color of new material
			newMaterial.albedo_color = color
			# Assign new material to material overrride
			child.material_override = newMaterial
		
		if child is BlenderModel:
			child.apply_material(team_material)
		
		# Set team property
		if child.has_method("set_team"):
			child.set_team(team)
		
		if child is TargetReticles:
			child.set_color(reticle_color)
		
		if child is Contrail:
			child._startColor = color


# TODO I feel like the next three functions are bad
# maybe and I should be using groups instead and then using
# get_tree().get_nodes_in_group()
# but it works and it's not a big improvment to change so
# I'm leaving it for now.

# Returns count of non-dead ships under this team node.
# You CANNOT just check
#if 0 < get_child_count(): return
# because projectiles are parented to the enemy_team node
# and ships might be dead but going through their death
# animation.
func get_ship_count() -> int:
	var count:int = 0
	for n:Node in get_children():
		if n is Ship and !(n as Ship).is_dead():
			count += 1
	return count

# This is just an efficient alternative to get_ship_count
func any_ships_remain() -> bool:
	for n:Node in get_children():
		if n is Ship and !(n as Ship).is_dead():
			return true
	return false

func any_capital_ships_remain() -> bool:
	for n:Node in get_children():
		if n is Ship and n.is_in_group('capital_ship') and !(n as Ship).is_dead():
			return true
	return false
