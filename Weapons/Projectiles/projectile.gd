class_name Projectile extends Node3D
# Projectiles includes bullets and missiles and laser bolts

@onready var timer: Timer = $Timer
# Area3D does not collide with static bodies.
# Asteroids are static bodies and so are CSG boxes.
# All bullets should also use the raycast, so here it is
@onready var ray: RayCast3D = $RayCast3D

@export var speed:float = 1000.0
var velocity : Vector3

# This is for guided projectiles
var controller:Controller
enum CONTROLLER {NONE, SIMPLE_SEEK, FIXED_ROTATION_SEEK}
var control_type:CONTROLLER = CONTROLLER.NONE
# Parameters for controllers START
var is_laser_guided:bool = false
# Fixed rotation controller uses steer strength as a literal
# turning rate in radians per second with a recommended range
# of pi to 6pi.
var steer_strength:float = PI
# Parameters for controllers END

# These next two are for projectiles that can be shot
# down, such as missiles.
# These are NOT for the projectile hitting its target.
@export var health_component:HealthComponent
@export var hit_box_component:HitBoxComponent

@export var proxy_fuse_area:Area3D

@export var reticle:TargetReticles

# Duration before the projectile expires
@export var time_out:float = 2.0 #seconds

# Data on shooter and target:
var data:ShootData

@export var deathExplosion:VisualEffectSetting.VISUAL_EFFECT_TYPE
# Different spark effects depending on what gets hit
@export var sparks:VisualEffectSetting.VISUAL_EFFECT_TYPE
@export var shieldSparks:VisualEffectSetting.VISUAL_EFFECT_TYPE
# Bullet hole decal
@export var bullet_hole_decal:VisualEffectSetting.VISUAL_EFFECT_TYPE

# Audio to play when entering a "near miss" area.
var near_miss_audio: AudioStreamPlayer3D

# Time after this projectile "dies" to let it linger
# so its special effects, such as smoke trail, don't
# instantaneously disappear.
@export var wrap_up_time:float = 0.0
var wrap_up_timer:Timer

# Ray length should be distance traveled plus
# projectile_length
@export var projectile_length :float = 1.0
@export var does_ricochet:bool = false

# Flag for whether this projectile automatically finds a target
@export var autotarget:bool = false

# Only set this if a damage-dealing explosion
# should go off when the bullet hits something.
# This is used for missiles and other explosive munitions.
var damaging_explosion:PackedScene
var aoe_range:float

# Use this for timed fuse explosives, explosives go
# off when the bullet times out. If this is true
# then damaging_explosion also needs to be set
@export var explode_on_timeout:bool = false
# Add a random amount in the range of
# plus or minus this percent of bullet timeout
# on the explosion timer for variety. This only
# has an effect if explode_on_timeout is true.
@export var target_range_plus_minus:float = 0.1

var bullet_type:String

# Keep track of all the things this projectile has damaged
# if it has a damaging_explosion so we can prevent dealing
# damage twice over to the same target
var damaged_targets:Array[Node3D] = []


func _ready() -> void:
	# Give the bullet a default velocity.
	# Useful for testing even if the velocity
	# is updated each frame
	velocity = -global_transform.basis.z * speed
	timer.start(time_out)
	# Connect to hitbox signals
	if hit_box_component and hit_box_component.has_collidable():
		var da:DamageableArea = hit_box_component.get_collidable()
		da.area_entered.connect(_on_area_entered)
		da.body_entered.connect(_on_body_entered)
	# Connect to proximity fuse area
	if proxy_fuse_area:
		proxy_fuse_area.area_entered.connect(_on_area_entered)
		proxy_fuse_area.body_entered.connect(_on_body_entered)
	# Connect to health_component signals
	if health_component:
		health_component.died.connect(_on_health_component_died)
	# Error check
	if explode_on_timeout and !damaging_explosion:
		push_error('If explode_on_timeout is true then a damaging_explosion should be set for '+self.name)
	# Add an exception to prevent self collisions.
	# Very few projectiles have both a hitbox and a raycast,
	# but missiles do.
	if hit_box_component and hit_box_component.has_collidable():
		ray.add_exception(hit_box_component.get_collidable())


# This is called by the gun that shoots the bullet.
# The gun passes in a ShootData object that specifies
# a variety of bullet attributes.
func set_data(dat:ShootData) -> void:
	data = dat
	data.bullet_type = bullet_type
	speed = dat.bullet_speed
	time_out = dat.bullet_timeout
	# Position projectile and aim it.
	# Previously the aim_self was deferred, but since
	# flare countermeasures need to override aiming,
	# the deferred mucked with flares and made them
	# fire out the front. I'm not getting any issues
	# with NOT using call_deferred on aim_self, so keep it.
	global_transform = dat.transform
	aim_self()
	# 'Super powered' doubles turn rate (which is done
	# in the controller) and 10xs damage
	if dat.super_powered:
		data.damage *= 10.0
	# Set up controller, if any. This is not NONE for
	# seeking munitions
	match control_type:
		CONTROLLER.NONE:
			controller = null
		CONTROLLER.SIMPLE_SEEK:
			controller = Controller.new()
		CONTROLLER.FIXED_ROTATION_SEEK:
			controller = FixedRotationController.new()
			controller.rotation_speed = steer_strength
	# Make it so a Ship can't shoot their own bullets.
	# More often this is making a shooter not shoot down
	# their own missiles, because most projectiles don't
	# have a hit_box_component, but some missiles do.
	if hit_box_component:
		hit_box_component.add_damage_exception(data.shooter)
	# Override target in order to set target to be
	# centermost enemy.
	if autotarget:
		if dat.shooter and dat.shooter.is_in_group("red team"):
			dat.target = Global.get_center_most_from_group("blue team",self)
		else:
			dat.target = Global.get_center_most_from_group("red team",self)
	# Setup controller after altering data target
	if controller:
		controller.is_laser_guided = is_laser_guided
		controller.set_data(dat)
	# Set up timed fuse explosions and generally deal with timeout
	if explode_on_timeout:
		# Add in a random +- to the timeout.
		time_out += randf_range(-time_out*dat.timeout_vary_percent, time_out*dat.timeout_vary_percent)
	# Start the timer
	timer.start(time_out)
	# If there is a controller, a hitbox, a target, this
	# projectile is targeting the player, AND there is a reticle,
	# then we want to create a special scene to change the
	# reticle based on distance to target
	if controller and hit_box_component and is_instance_valid(data.target) and data.target.owner == Ship.player and reticle:
		MissileOnPlayerReticle.new_missile_on_player(self, reticle)
	# This next bit is important to register self with anyone
	# paying attention to who is targeting the dat.target hitbox.
	# For example, countermeasures want to know about this so
	# they can mess with targeting.
	if is_instance_valid(dat.target):
		dat.target.set_targeted(true, self)


# Randomize heading of this bullet based on ShootData
func apply_spread(dat:ShootData) -> void:
	# Randomize angle that bullet comes out. I'm cutting
	# spread in half so that a 10 degree spread is
	# 10 degrees total, not plus or minus 10 degrees.
	var spread:float = dat.spread
	# I'm not sure why .normalized() is needed here
	# and it concerns me that I either need it
	# everywhere that this sort of rotation is performed
	# or that something is going uniquely wrong
	# such that the bases are not normalized (but should be)
	transform.basis = transform.basis.rotated(transform.basis.x.normalized(), randf_range(-spread, spread))
	transform.basis = transform.basis.rotated(transform.basis.y.normalized(), randf_range(-spread, spread))


func _physics_process(delta: float) -> void:
	# If ray collided then stop. did_collide will
	# handle the rest.
	if did_collide(delta):
		return
	
	# Seeker missiles and other bullets might
	# use one of a number of different controllers
	# that modify the velocity.
	if controller:
		controller.move_me(self, delta)
	
	# Move forward
	global_position += velocity * delta


func aim_self() -> void:
	# If aim assist is on and the target is valid, intercept
	# the target.
	if !data.force_use_transform and data.aim_assist and is_instance_valid(data.target):
		var intercept:Vector3 = Global.get_intercept(
			global_position, speed, data.target)
		look_at(intercept, Vector3.UP)
	# Else if the shooter is the player and the player is
	# using mouse controls, and the player is in first
	# (or third) person...
	# (I added in "if Ship.player" because there is a
	# rare error when there is no player, yet the first
	# three conditions here are true. I think it can occur
	# because null==null is true in Godot, so hopefully
	# this fixes it.)
	elif !data.force_use_transform and Ship.player and data.shooter == Ship.player and InputManager.im.use_mouse_and_keyboard and Ship.player.camera_group.is_first_or_third():
		#shoot at mouse / cursor
		aim_self_at_cursor()
	else:
		# Point the projectile in the direction faced
		# by the gun and give the bullet the global
		# position of the gun
		global_transform = data.transform
	# Apply spread and set velocity
	apply_spread(data)
	velocity = -global_transform.basis.z * speed


func aim_self_at_cursor() -> void:
	var mouse_pos:Vector2 = InputManager.im.mouse_pos
	# The following if makes the projectile head off
	# toward the mouse/cursor if the mouse is near screen
	# center, and makes the projectile head toward the
	# nearest point on the circle that limits the mouse/cursor
	# when the mouse is not near screen center.
	if !Ship.player.is_mouse_near_center():
		# Find the vector toward the mouse from
		# screen center, shrink it to the proper length,
		# and add it to the screen center.
		var half_size : Vector2 = InputManager.im.current_viewport.size / 2
		# Get mouse x and y relative to screen center
		var x_rel_center:float = half_size.x - mouse_pos.x
		var y_rel_center:float = half_size.y - mouse_pos.y
		mouse_pos = Vector2(x_rel_center, y_rel_center)
		var aim_radius:float = data.shooter.get_mouse_center_radius()
		var vect_length :float = mouse_pos.length()
		# Shrink vector to length and subtract it off of screen center
		mouse_pos = half_size - mouse_pos*(aim_radius / vect_length)
		#print(mouse_position)
	var camera :Camera3D = InputManager.im.current_viewport.get_camera_3d()
	# Go to camera position + camera direction times 100000
	var go_to_point :Vector3 = camera.project_ray_origin(mouse_pos) + camera.project_ray_normal(mouse_pos) * 100000
	look_at(go_to_point, Vector3.UP)


func did_collide(delta:float) -> bool:
	# Change ray length to extend from previous bullet
	# position through new position.
	ray.target_position.z = -velocity.length() * delta - projectile_length
	# Update the ray based on its new target_position.z.
	# We can't just let the ray update on its physics frame
	# because then the target_position.z will give the ray
	# the wrong length.
	ray.force_raycast_update()
	# Check for and handle collisions.
	if !ray.is_colliding():
		return false
	var body :Node3D = ray.get_collider()
	# If we hit a near-miss detector
	if body.is_in_group("near-miss detector"):
		start_near_miss_audio()
		# https://forum.godotengine.org/t/possible-to-detect-multiple-collisions-with-raycast2d/27326/2
		# Add body to ray's exception list. This way
		# the ray can detect something behind the body.
		ray.add_exception(body)
		# Update the ray's collision query.
		ray.force_raycast_update()
		# If it's still colliding...
		if ray.is_colliding():
			# ...get the new collider
			body = ray.get_collider()
		else: # Otherwise return
			return false
	if body.is_in_group("damageable"):
		# Stick on a decal before damaging and dying
		# Don't stick decals on shields
		if !body.is_in_group("shield"):
			VfxManager.play_at_angle(bullet_hole_decal, ray.get_collision_point(), ray.get_collision_normal())
		return damage_and_die(body, ray.get_collision_point())
	# Ricochet
	elif does_ricochet:
		ricochet(delta)
	else: # Body is not damageable, but projectile should die anyway
		return die_without_damaging(body, ray.get_collision_point())
	return true # Did collide with something.


# You can't assign null to typed variables so I use Vector3.INF
# to indicate "no collision point"
func damage_and_die(body:Node3D, collision_point:Vector3=Vector3.INF) -> bool:
	if should_skip_body(body):
		return false
	# Register what got hit. This must be done before
	# body.damage(data) because that function ends up
	# in a hit_box_component, which registers damage.
	data.thing_hit = body
	# Damage what was hit
	#https://www.youtube.com/watch?v=LuUjqHU-wBw
	if body.is_in_group("damageable"):
		# Save more data on the hit. This is for adding damage
		# effects.
		if is_instance_valid(ray):
			data.collision_pos = collision_point
			data.collision_surf_norm = ray.get_collision_normal()
		# Deliver damage unless we've already dealt it
		if !damaged_targets.has(body):
			body.damage(data)
			damaged_targets.push_back(body)
		#else:
			#print('preventing redamaging in projectile.damage_and_die')
		
	# Previous was the damage part. Now do the dieing part.
	return die_without_damaging(body, collision_point)


# Called by projectile.damage_and_die, but also called
# by RayCastForProjectiles.did_collide when collided with
# a non-damageable object.
# You can't assign null to typed variables so I use Vector3.INF
# to indicate "no collision point".
func die_without_damaging(body:Node3D, collision_point:Vector3=Vector3.INF) -> bool:
	if should_skip_body(body):
		return false
	# Play feedback for player if relevant
	Global.player_feedback(body, data)
	# Make a spark at collision point
	# You can't assign null to typed variables so I use Vector3.INF
	# to indicate "no collision point".
	if collision_point != Vector3.INF:
		if body.is_in_group("shield"):
			VfxManager.play_with_transform(shieldSparks, collision_point, transform)
		else:
			VfxManager.play_with_transform(sparks, collision_point, transform)
	stop_near_miss_audio()
	VfxManager.play_with_transform(deathExplosion, global_position, transform)
	# Explode maybe
	if damaging_explosion:
		explode_with_damage()
	# Register what got hit
	data.thing_hit = body
	#Delete bullets that strike a body
	wrap_up()
	return true


# If the given body should not be collided with for any
# reason, then return true
func should_skip_body(body:Node3D) -> bool:
	# Null instance can occur when body dies
	# from another source of damage while this
	# projectile is still trying to damage it.
	if !is_instance_valid(body):
		return true
	# Stop early for other collision exceptions.
	# This will be things like the shooter's hitbox
	# and shields.
	if data.collision_exceptions.has(body):
		return true
	# If the body is our own proximity fuse area
	if proxy_fuse_area and body == proxy_fuse_area:
		return true
	# If the body is our own damageable area
	if hit_box_component and hit_box_component.has_collidable() and body == hit_box_component.get_collidable():
		return true
	# If the damage_exception is the shooter, then skip it.
	# This is used to avoid shooting down one's own missiles
	# and to avoid missiles blocking one's own shots.
	if body is DamageableArea and is_instance_valid(body.damage_exception) and body.damage_exception == data.shooter:
		return true
	
	return false


# Start near miss sound upon entering a near miss Area3D
func start_near_miss_audio() -> void:
	# If it doesn't exist yet, create it
	if !near_miss_audio:
		near_miss_audio = AudioStreamPlayer3D.new()
		var audiostream:AudioStream = preload("res://Audio/SoundEffects/whoosh_medium_001.ogg")
		near_miss_audio.set_stream(audiostream)
		add_child(near_miss_audio)
		near_miss_audio.play()


# Stop near miss sound when striking an object
func stop_near_miss_audio() -> void:
	if near_miss_audio:
		near_miss_audio.stop()


func _on_timer_timeout() -> void:
	if explode_on_timeout:
		explode_with_damage()
	wrap_up()


func _on_health_component_died() -> void:
	# Explode
	VfxManager.play_with_transform(deathExplosion, global_position, transform)
	wrap_up()


# This function gives certain projectiles (mostly missiles)
# an opportunity to wrap up their special effects, such as
# smoke trails, before queue_freeing the projectile.
func wrap_up() -> void:
	# If data.actual_damage is 0.0, assume this means
	# the projectile either timed out or collided with
	# something undamageable, in which case this lack
	# of damage was not registered by a hit_box_component.
	# Register it here.
	if data.actual_damage == 0.0:
		EventsBus.register_damage.emit(data)
	# Wrap up immediately if no time is set
	if wrap_up_time <= 0.0:
		queue_free.call_deferred()
		return
	# Turn off physics processes
	set_physics_process(false)
	set_process(false)
	# Tell all GPU particle children to stop emitting
	# Free RayCast3D children
	# Free HitBoxComponent children
	# Cut down the lifespan of Contrail
	# Anything else visible should hide (Stuff like
	# the model of a torpedo)
	if hit_box_component:
		hit_box_component.queue_free.call_deferred()
	if reticle:
		reticle.hide_all()
		reticle.die.call_deferred()
	for child:Node in get_children():
		if child is Contrail:
			child.fade_out_fast()
		elif child is SparkleTrailVisual:
			child.wrap_up()
		elif child is MissileOnPlayerReticle:
			child.set_process(false)
			child.queue_free.call_deferred()
		elif child is GPUParticles3D:
			child.one_shot = true
			child.emitting = false
		elif child is RayCast3D:
			child.queue_free.call_deferred()
		elif child is AudioStreamPlayer3D or child is AudioStreamPlayer:
			child.stop()
		elif child.get('visible'):
			child.hide()
	# Start up a timer and queue_free all the rest when it goes off
	wrap_up_timer = Timer.new()
	add_child(wrap_up_timer)
	wrap_up_timer.timeout.connect(queue_free)
	wrap_up_timer.start(wrap_up_time)


# The next two methods are only used by projectiles
# that are using Area3Ds to detect collisions
func _on_area_entered(area: Area3D) -> void:
	if should_skip_body(area):
		return
	# If we hit a near-miss detector
	elif area.is_in_group("near-miss detector"):
		start_near_miss_audio()
	else:
		# Global position is where to show
		# sparks or other particle effects
		damage_and_die(area, global_position)


func _on_body_entered(body: Node3D) -> void:
	# Global position is where to show
	# sparks or other particle effects
	damage_and_die(body, global_position)


# For now, only projectiles with rays can ricochet
# Source at 6:30 here:
# https://www.youtube.com/watch?v=joMBVo_ZwKI
# It seems that the second ricochet is glitchy,
# though the first bounce works as expected.
# For now I'm moving on.
func ricochet(delta:float) -> void:
	# Move the bullet back to the point of collision
	global_position = ray.get_collision_point()
	# Remove 20% of the speed
	#speed = clampf(speed - speed*0.2, 0.0, 100000.0)
	#velocity = -transform.basis.z * speed
	# Bounce
	var norm :Vector3 = ray.get_collision_normal()
	velocity = velocity.bounce(norm)
	# In the video, the creator uses Global.safe_look_at
	# which I assume is something he created after
	# getting errors from using look_at
	# You might consider creating your own
	# based on the code in the stick_decal function
	# which also had to deal with look_at bugs.
	look_at(global_transform.origin - velocity)
	# Move away from collision location to avoid
	# touching it on the next frame.
	# 1.1 to give that 10% extra assurance of not
	# recolliding.
	global_position += velocity * delta * 1.1


func explode_with_damage() -> void:
	# Add an explosion to main_3d and properly
	# queue free this ship
	var explosion:ExplosionDamaging = damaging_explosion.instantiate()
	# Set damage exceptions. These are things this projectile
	# has already damaged and should not damage again.
	explosion.damage_exceptions = damaged_targets
	# Add to main_3d, not root, otherwise the added
	# node might not be properly cleared when
	# transitioning to a new scene.
	MainScene.main_scene.add_to_scene(explosion)
	# Set explosion's position
	explosion.global_position = global_position
	# Pass forward shoot data
	explosion.set_shoot_data(data)
	# Set explosion radius
	explosion.set_radius(aoe_range)


# This is used by countermeasures
func set_target(new_target:HitBoxComponent) -> void:
	# Tell previous target, if any, that they are no
	# longer targeted
	if is_instance_valid(data.target):
		data.target.set_targeted(false, self)
	# Set the new target
	data.target = new_target
	# Update the controller
	if controller:
		controller.set_data(data)
	# Tell new target that it is targeted
	data.target.set_targeted(true, self)
