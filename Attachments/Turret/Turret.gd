class_name Turret extends Node3D

const TURRET_SCENE:PackedScene = preload("res://Attachments/Turret/turret.tscn")

var aim_assist:AimAssist
var guns: Array
var gun_stats:GunStats # Resource that specifies this turret's guns
@onready var health_component:HealthComponent = $HealthComponent
@onready var target_selector:TargetSelector = $TargetSelector
var turret_motion:TurretMotionComponent

# Turret components necessary for rotation toward target
var head: Node3D
var body: Node3D
var orientation_data:TargetOrientationData

# If angle to target is less than this number of degrees, then shoot
@export_range(0, 90, 0.1, "radians_as_degrees") var angle_to_shoot: float = deg_to_rad(2.0)

# So turrets know what team they are on. These
# are set in team_setup.gd
var ally_team:String
var enemy_team:String

# Bullets fired by this turret should ignore collisions
# with anything in this array
var collision_exceptions :Array = []

# Reference to the object this turret is attached to.
# It is usually a ship, but not always (as in a testing
# scene and potentially if we want to put turrets on
# asteroids or simply out and about).
# This is used for adding in collision exceptions
# to bullets fired.
var parent_ship:Node3D


# 'maybe_ship' should be the ship this turret is attached to,
# but sometimes we want to test a turret all by itself
# or even attach a turret to things other than a ship.
static func new_turret(my_parent:TurretData, maybe_ship:Node3D) -> Turret:
	var t :Turret = TURRET_SCENE.instantiate()
	# Order matters for these next three lines of code
	t.gun_stats = my_parent.gun
	my_parent.add_child(t)
	t.setup_turret_in_tree(my_parent, maybe_ship)
	return t


func _ready() -> void:
	# Setup head and body
	var nodes_in_group_head:Array = Global.get_group_nodes_on_branch("turret head", self)
	var nodes_in_group_body:Array = Global.get_group_nodes_on_branch("turret body", self)
	# Sanity checks
	if nodes_in_group_head.size() != 1:
		printerr("More than one turret head node detected in turret.gd")
		get_tree().quit()
	if nodes_in_group_body.size() != 1:
		printerr("More than one turret body node detected in turret.gd")
		get_tree().quit()
	head = nodes_in_group_head[0]
	body = nodes_in_group_body[0]
	
	# Setup orientation data
	orientation_data = TargetOrientationData.new()
	
	# Connect signals
	health_component.health_lost.connect(_on_health_component_health_lost)
	health_component.died.connect(_on_health_component_died)
	
	# If no guns are specified, then stop here
	if gun_stats.gun_type == GunSpawner.GUN_TYPE.NO_GUN:
		return
	
	# Otherwise, attach guns as children of all the hardpoints
	var gun_hardpoints:Array = Global.get_group_nodes_on_branch("gun hardpoint", self)
	for i:int in range(gun_hardpoints.size()):
		var g:Gun = GunSpawner.new_gun_from_resource(gun_stats, gun_hardpoints[i], false)
		guns.append(g)
	
	# Add hit box component to collision exceptions to avoid
	# shooting self
	collision_exceptions.push_back($HitBoxComponent)


func setup_turret_in_tree(dat:TurretData, p:Node3D) -> void:
	turret_motion = TurretMotionComponent.new()
	turret_motion.setup_values(dat)
	
	angle_to_shoot = dat.angle_to_shoot
	
	if dat.use_aim_assist:
		aim_assist = AimAssist.new_aim_assist(self, dat.angle_assist_limit)
	
	if target_selector:
		target_selector.prefer_capital_ships = dat.prefer_capital_ships
	
	parent_ship = p


# Called every frame. 'delta' is the elapsed time since the
# previous frame.
func _physics_process(delta: float) -> void:
	# Get target from the target selector
	var target:HitBoxComponent = target_selector.get_target(self)
	# Update profile.orientation_data
	if target:
		orientation_data.update_data(global_position,
			guns[0].stats.bullet_speed, target, global_transform.basis)
	
	# if components are installed, then move the turret
	if orientation_data.target_pos != Vector3.ZERO:
		turret_motion.rotate_and_elevate(body, head, delta, orientation_data.target_pos)
	
	# Abort shooting if no target or beyond angle limit
	if !is_instance_valid(target) or Global.get_angle_to_target(head.global_position, orientation_data.target_pos, head.global_transform.basis.z) > angle_to_shoot:
		return
	# For efficiency, check if the guns are even ready to fire before
	# checking for line of sight
	var one_is_ready:bool = false
	for gun:Gun in guns:
		if gun.ready_to_fire():
			one_is_ready = true
			continue
	if !one_is_ready:
		return
	# Don't shoot if line of sight is blocked by an ally.
	# I did some testing and was seeing 15 out of about 500 shots
	# were friendly fire before I added this in. With this line
	# of sight check I got it lower, but not to zero. Still worth
	# it, I figure.
	# Check for line of sight on target
	var los:bool = RayOnDemand.me.line_is_clear(global_position, orientation_data.target_pos, target)
	# If line of sight is blocked...
	if !los:
		# Get obstacle
		var blocker:CollisionObject3D = RayOnDemand.me.get_obstacle()
		# If line of sight is blocked by an ally, abort
		if 'ally_team' in blocker and ally_team == blocker.ally_team:
			#print('LINE OF SIGHT BLOCKED BY ALLY')
			return
	# Otherwise proceed with targeting
	# Get collision exceptions
	var exempt_colliders:Array = collision_exceptions
	if 'collision_exceptions' in parent_ship:
		exempt_colliders = collision_exceptions+parent_ship.collision_exceptions
	# Fire ze guns!
	for gun:Gun in guns:
		var sd :ShootData = ShootData.new()
		sd.set_shooter(self)
		sd.set_gun(gun)
		sd.target = target
		sd.aim_assist_obj = aim_assist
		sd.collision_exceptions = exempt_colliders
		sd.shoot()
	# Play one sound effect even if both barrels fired
	AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.BIG_GUN_BLAST, global_position)


# amount is the amount of health lost.
func _on_health_component_health_lost(_health:HealthComponent, _amount:float) -> void:
	pass # nothing for now


func _on_health_component_died() -> void:
	VfxManager.play(VisualEffectSetting.VISUAL_EFFECT_TYPE.SINGLE_EXPLOSION_8X, global_position)
	queue_free()
