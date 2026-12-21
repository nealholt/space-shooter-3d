class_name ExplosionDamaging extends Node3D

# KNOWN ISSUE: Though I have taken pains to prevent these AoE
# explosions from damaging both the shield of a ship and the
# ship within the shield on the same explosion, nothing
# prevents these explosions from damaging a shield and
# damageable ship components such as turrets within the shield.
# FURTHERMORE, missiles fired from within a shield may still
# damage the shield without damaging the ship within.

@onready var area_3d: Area3D = $Area3D
@onready var collision_shape: CollisionShape3D = $Area3D/CollisionShape3D

@export var explosion_vfx:VisualEffectSetting.VISUAL_EFFECT_TYPE

var shoot_data:ShootData
# Use this to delete the scene after dealing
# damage OR after two runs through _process.
var delete_me:bool = false
# Use this to prevent re-damaging something already
# damaged, for instance when a projectile hits a target
# but also explodes with a damaging explosion.
var damage_exceptions:Array[Node3D] = []


func set_shoot_data(_shoot_data:ShootData) -> void:
	shoot_data = _shoot_data
	shoot_data.bullet_type = 'Explosion'


func set_radius(r:float) -> void:
	var sphere:SphereShape3D = collision_shape.get_shape()
	sphere.set_radius(r)


func _physics_process(_delta: float) -> void:
	if !delete_me:
		VfxManager.play_with_transform(explosion_vfx, global_position, transform)
	# Remove no-longer-valid references
	Global.remove_invalid_references(damage_exceptions)
	# If there are any shields in damage_exceptions, then add
	# the ship within the shield to damage_exceptions
	for n:Node3D in damage_exceptions:
		if n is DamageableArea and n.is_in_group("shield"):
			damage_exceptions.push_back((n as DamageableArea).damage_exception)
			#print('damage_exceptions adding collision exception ',(n as DamageableArea).damage_exception)
	# Damage all overlapping areas. Loop through areas first
	# because if a ship has a shield and the explosion hits
	# the shield, the explosion should not also hit the
	# underlying ship.
	for n:Node3D in area_3d.get_overlapping_areas():
		if n.is_in_group("damageable") and !damage_exceptions.has(n):
			#print('damaged area ',n)
			n.damage(shoot_data)
			delete_me = true
		# Don't hit the ship if you already hit the shield
		if n is DamageableArea and n.is_in_group("shield"):
			damage_exceptions.push_back((n as DamageableArea).damage_exception)
			#print('overlapping areas adding collision exception ',(n as DamageableArea).damage_exception)
	# Damage all overlapping bodies
	for n:Node3D in area_3d.get_overlapping_bodies():
		if n.is_in_group("damageable") and !damage_exceptions.has(n):
			#print('damaged body ',n)
			n.damage(shoot_data)
			delete_me = true
	# Wait until the end of the frame to execute queue_free
	if delete_me:
		queue_free.call_deferred()
	# If nothing was damaged, wait one more frame
	delete_me = true
