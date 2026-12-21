class_name DamageableArea extends Area3D

signal damaged(data:ShootData)

# Anyone can damage this except for the damage_exception
# ship. Currently this is used to prevent ships from
# shooting down their own missiles and also to prevent
# AoE explosions from damaging shields and in the same
# explosion damaging the ship within the shield.
var damage_exception:Ship

func damage(data:ShootData) -> void:
	damaged.emit(data)
