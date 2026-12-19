class_name TargetSelector extends Node

var team:String
var enemy_team:String

# current target
var target:HitBoxComponent
var prefer_capital_ships:bool = false


func update_target(targeter:Node3D) -> Node3D:
	# Keep it simple for now
	# Set target to be centermost in view from group
	if prefer_capital_ships:
		target = Global.get_center_most_from_groups([enemy_team,'capital_ship'], targeter)
	else:
		target = Global.get_center_most_from_group(enemy_team, targeter)
	return target


func get_target(targeter:Node3D) -> Node3D:
	# If the target died or whatever, get a new one
	if !is_instance_valid(target):
		update_target(targeter)
	return target


func set_team(t:String) -> void:
	team = t
	if team == "red team":
		enemy_team = "blue team"
	else:
		enemy_team = "red team"
