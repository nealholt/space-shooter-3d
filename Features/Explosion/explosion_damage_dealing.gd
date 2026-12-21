class_name ExplosionDamaging extends Node3D

@onready var area_3d: Area3D = $Area3D
@onready var collision_shape: CollisionShape3D = $Area3D/CollisionShape3D

@export var explosion_vfx:VisualEffectSetting.VISUAL_EFFECT_TYPE

var shoot_data:ShootData
# Use this to delete the scene after dealing
# damage OR after two runs through _process.
var delete_me:bool = false


func set_shoot_data(_shoot_data:ShootData) -> void:
	shoot_data = _shoot_data
	shoot_data.bullet_type = 'Explosion'


func set_radius(r:float) -> void:
	var sphere:SphereShape3D = collision_shape.get_shape()
	sphere.set_radius(r)


func _physics_process(_delta: float) -> void:
	if !delete_me:
		VfxManager.play_with_transform(explosion_vfx, global_position, transform)
	# Damage all overlapping areas and bodies
	var damage_these:Array[Node3D] = area_3d.get_overlapping_bodies()
	damage_these.append_array( area_3d.get_overlapping_areas() )
	# Damage all overlapping areas
	for n:Node3D in damage_these:
		if n.is_in_group("damageable"):
			n.damage(shoot_data)
			delete_me = true
	# Wait until the end of the frame to execute queue_free
	if delete_me:
		queue_free.call_deferred()
	# If nothing was damaged, wait one more frame
	delete_me = true
