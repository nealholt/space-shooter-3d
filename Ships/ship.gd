class_name Ship extends CharacterBody3D

signal destroyed # Emitted when this ship is destroyed

# Static self reference.
# Now any script can reference the player like so:
# Ship.player
# BE WARNED: This will not work correctly if there is more
# than one player in a scene.
static var player:Ship = null

@onready var hit_box_component: HitBoxComponent = $HitBoxComponent
@onready var target_reticles: TargetReticles = $TargetReticles

@export var contrails: Array[Contrail] ## Add any contrails to this so they can be hidden in third person

@export var stats:ShipStats

@export var aim_assist:AimAssist
@export var burning_trail:BurningTrail # This is a visual effect
var camera_group:CameraGroup
@export var controller:CharacterBodyControlParent
var countermeasure:Countermeasure
@export var hangar:Hangar
@export var health_component:HealthComponent
@export var missile_lock:MissileLockGroup
@export var obstacle_detector:ObstacleDetector
@export var shield:Shield
@export var turret_group:TurretGroup
@export var weapon_handler:WeaponHandler

# For testing purposes, I want some ships to just sit there
# and do nothing. This is easy for fighters and corvettes
# because by default they do not have a controller attached
# to them because they could be player or NPC controlled.
# However, capital ships DO have controllers attached so
# this bool here disables them.
@export var disable_for_testing :bool = false

# The following is so different ships can have different
# camera positions.
@export var fps_cam_position :Vector3 = Vector3(0, 0, 0)
@export var fps_cam_rotation_deg :Vector3 = Vector3(0, 180, 0) # 180 is straight ahead
@export var side_cam_position :Vector3 = Vector3(0, 0, 0)
@export var side_cam_rotation_deg :Vector3 = Vector3(0, -135, 0)

# Maximum collision damage is received at 180 degree
# collisions (head on). Collision damage drops off
# linearly down to 1 at the minimum at 90 degrees or less.
# This is collision damage received.
# For now I'm not factoring in if a large object
# hits a small object, or the speed of collision.
@export var max_collision_damage:float = 10.0


var death_animation_timer:Timer
# The deathExplosion happens when the ship
# is first killed. Then the finalExplosion
# happens after the death animation completes.
# This, like many other things, was inspired
# by House of the Dying Sun.
@export var deathExplosion:VisualEffectSetting.VISUAL_EFFECT_TYPE
@export var finalExplosion:VisualEffectSetting.VISUAL_EFFECT_TYPE

@export var death_animation_duration_min:float = 1.5
@export var death_animation_duration_max:float = 4.5

# So ships know what team they are on. These
# are set in team_setup.gd
var team:String

# Bullets fired by this ship should ignore collisions
# with anything in this array
var collision_exceptions :Array = []


#I really like the idea of _ready functions
# searching through and equipping components
# they find as children.
# Search subtree for components. If found,
# save a reference to them and subscribe to
# their signals.
# Inspired by luislodosm's response here:
# https://forum.godotengine.org/t/easy-way-to-get-certain-type-of-children/21496/2
# And also the part of the following example
# https://www.gdquest.com/tutorial/godot/design-patterns/entity-component-pattern/
# at this part:
# "func _find_power_source_child(parent: Node) -> PowerSource:"
# This link is not saved elsewhere. It's a good
# little read, but acknowledges at the bottom
# that it's best for simulation-type games.
func _ready() -> void:
	if aim_assist:
		aim_assist.set_assist_limit(stats.aim_assist_angle)
	if hit_box_component and stats.countermeasure != Countermeasure.CM_TYPE.NONE:
		countermeasure = Countermeasure.new_countermeasure(stats.countermeasure)
		add_child(countermeasure)
		# Connect up signals
		hit_box_component.is_targeted.connect(countermeasure.change_targeters)
		countermeasure.target_block_activated.connect(hit_box_component.set_untargetable)
		countermeasure.target_block_deactivated.connect(hit_box_component.set_targetable)
	if disable_for_testing:
		controller = null
		if hangar:
			hangar.queue_free.call_deferred()
		if turret_group:
			turret_group.disable_for_testing()
	if health_component:
		health_component.set_max_health(stats.max_health)
		# Connect signals
		if controller:
			health_component.health_lost.connect(controller.took_damage)
		if burning_trail:
			health_component.health_lost.connect(burning_trail.display_damage)
		health_component.died.connect(_on_health_component_died)
	# Attach the obstacle detector to the controller
	# but only if this is an NPC ship
	if controller and obstacle_detector and controller is NPCController:
		controller.set_obstacle_detector(obstacle_detector)
	# Loop through gun resources and add new guns to the
	# weapon handler then reset the weapon handler
	if weapon_handler:
		for gun_res:GunStats in stats.guns:
			GunSpawner.new_gun_from_resource(gun_res, weapon_handler)
		weapon_handler.reset_weapon_handler()
	# Set up missile launcher, if any
	if missile_lock and controller:
		missile_lock.setup_missile_lock_group(self, stats.missile_launcher)
	# Add self (CharacterBody3D) to collision exceptions so
	# bullets don't hit self.
	collision_exceptions.push_back(self)
	# Add shield, if any, to collision exceptions.
	# Also add this ship to the damageable area exception.
	if shield:
		var dam_area:DamageableArea = shield.get_damageable_area()
		collision_exceptions.push_back(dam_area)
		dam_area.damage_exception = self
	# If there's no controller, then don't use physics process
	if !controller:
		set_physics_process(false)
	# Set this ship up differently if it's the player
	if controller:
		if controller.is_player:
			setup_for_player()
		else: # This is not a player
			setup_for_npc()
	else:
		print('In ship.gd there is no controller on this ship ',self)
		print('This might have been done on purpose as in a testing')
		print('or target practice scene. Or you might have forgotten')
		print('to attach a controller as child of this ship AND drag')
		print('that controller into the ship\'s export field.')


func setup_for_player() -> void:
	if not is_inside_tree(): await ready
	# Make this scene statically accessible
	if player:
		push_error('ERROR: Unique static Ship.player reference has already been set. This should only ever get set once.')
	player = self
	# Connect missile cues to the player
	MissileCues.mc.connect_to_player(player)
	# Attach a camera group
	var cam_group_scene:PackedScene = load("res://Cameras/camera_group.tscn")
	camera_group = cam_group_scene.instantiate()
	add_child(camera_group)
	camera_group.switching_cameras.connect(_on_camera_switch)
	# Add first person camera's near miss detector to collision exceptions
	# so one's own bullets don't trigger it
	collision_exceptions.push_back(camera_group.get_first_person_near_miss())
	collision_exceptions.push_back(camera_group.get_third_person_near_miss())
	# Attach engine audio visuals
	var engineAV:EngineAV = load("res://Audio/EngineAudio/engine_audio_visuals.tscn").instantiate()
	add_child(engineAV)
	if controller: # Connect engineAV to controller's signals
		controller.transitioned.connect(engineAV.transition_audio)
	# Remove target reticle on this player ship
	target_reticles.queue_free.call_deferred()
	# Add aiming reticles for all the guns on this ship
	if weapon_handler:
		for g:Gun in weapon_handler.get_children():
			g.add_new_reticle()
		weapon_handler.reset_weapon_handler()
	# Likewise, add aiming reticles for all missile launchers,
	# which are guns.
	if missile_lock:
		for n:Node in missile_lock.get_children():
			if n is Gun:
				(n as Gun).add_new_reticle()

func setup_for_npc() -> void:
	if not is_inside_tree(): await ready
	# Remove children of the aim assist. This should just
	# be removing one AudioStreamPlayer
	if aim_assist and 0 < aim_assist.get_child_count():
		# Error check
		if aim_assist.get_child_count() != 1:
			push_error('Why does aim assist have multiple children? Should be at most one audio player')
		var aim_child:AudioStreamPlayer = aim_assist.get_child(0)
		aim_child.queue_free()
	# Set as a missile lock for NPCs
	if missile_lock:
		missile_lock.set_as_NPC()
	# Turn off the "got hit" audio
	hit_box_component.turn_off_audio()
	# Attach target reticle unless none is requested
	if stats.target_reticle_text == 'NONE':
		target_reticles.queue_free.call_deferred()
	else:
		target_reticles.setup_from_stats.call_deferred(stats)

func _physics_process(delta:float) -> void:
	# Update the controller
	controller.Update(self, delta)
	# If there's a missile lock component, update it
	if missile_lock:
		missile_lock.update(delta)


# This is used by NPC controller to put this ship in position
# to shoot at a target based on current gun's range and
# projectile speed.
func get_current_gun() -> Gun:
	if weapon_handler:
		return weapon_handler.current_weapon
	elif missile_lock:
		return missile_lock.missile_launcher
	else:
		return null


func _on_health_component_died() -> void:
	# Disconnect the camera group
	if camera_group:
		camera_group.reparent(get_parent())
	# Explode
	VfxManager.play_with_transform(deathExplosion, global_position, transform)
	# Tell controller to enter death animation state
	# which should be some sort of chaotic tumble
	if controller:
		controller.enter_death_animation()
	# Delete targeting reticle
	if target_reticles:
		target_reticles.die()
		target_reticles = null
	# Fade out the contrails
	for contrail:Contrail in contrails:
		contrail.fade_out_fast()
	# Stop the burning trail
	if burning_trail:
		burning_trail.last_time()
	# Create and start a timer, if you haven't
	# already done so.
	# Go into death animation for this duration.
	if !death_animation_timer:
		death_animation_timer = Timer.new()
		add_child(death_animation_timer)
		death_animation_timer.timeout.connect(_on_death_timer_timeout)
		death_animation_timer.start(randf_range(
			death_animation_duration_min,
			death_animation_duration_max))


func _on_death_timer_timeout() -> void:
	destroyed.emit()
	# At the end of the timer, add an explosion
	VfxManager.play_with_transform(finalExplosion, global_position, transform)
	# Emit a signal that a ship died
	EventsBus.ship_died.emit(self)
	# Queue free this ship
	Callable(queue_free).call_deferred()


# This function is called by the ship's controller,
# inheritor of CharacterBodyControlParent, when a
# collision occurs.
# collision_severity is a percent from 0 to 1
# Full damage is dealt when the collision is
# head on at 180 degrees (pi radians). Damage falls
# off linearly from there down to zero at an angle of
# 90 degrees (pi/2) or less, but speed also factors in.
func collision_occurred(collision_severity:float) -> void:
	health_component.health -= max(1.0, max_collision_damage*collision_severity)
	# Play sound effect. Sound effect source:
	# https://pixabay.com/sound-effects/sound-design-elements-impact-sfx-ps-094-369576/
	# Creator:
	# https://pixabay.com/users/audiopapkin-14728698/
	# Edited by Neal Holtschulte using Audacity
	AudioManager.play_remote_transform(SoundEffectSetting.SOUND_EFFECT_TYPE.COLLISION_IMPACT, self)


# Projectiles ask if the cursor / mouse is centered enough to
# aim at it instead of aiming straight ahead. This code gives
# me the heeby jeebies, because it's just a wrapper for the
# camera group, which NPCs won't even have, but it's what I'm
# going with for now.
func is_mouse_near_center() -> bool:
	if is_instance_valid(camera_group):
		return camera_group.is_mouse_near_center()
	return false
func get_mouse_center_radius() -> float:
	if is_instance_valid(camera_group):
		return sqrt(camera_group.MOUSE_CENTER_RADIUS)
	return 0.0


# Pass along damage to the hitbox component.
# But also get the before and after percent health for
# potentially displaying damage effects.
func damage(dat:ShootData) -> void:
	var health_percent_pre :float = health_component.get_percent_health()
	hit_box_component.damage(dat)
	var health_percent_post :float = health_component.get_percent_health()
	display_damage(dat, health_percent_pre, health_percent_post)


func is_dead() -> bool:
	return health_component.is_dead()


# TODO
# The following function would be better as a component that gets
# attached only to capital ships and preloads the damage efects
# scene, but for now it works fine as a proof of concept.
# For capital ships, we're going to add a damage effect every
# time the damage crosses a 10% threshold.
func display_damage(dat:ShootData, health_percent_pre:float, health_percent_post:float) -> void:
	# Stop if not a capital ship
	if !is_in_group('capital_ship'): return
	# Stop if not crossing a ten percent health threshold
	var tens_digit:int = int(health_percent_pre*10) - int(health_percent_post*10)
	if tens_digit == 0: return
	# Stop if there's no collision point set
	if !dat.collision_pos: return
	# Spawn damage effect
	# Add the effect to scene
	var particle_scene:PackedScene = load('res://vfx/DamageEffects/damage_fire.tscn')
	var effect:Node3D = particle_scene.instantiate()
	add_child(effect)
	# Put effect at correct location
	effect.global_position = dat.collision_pos
	# Rotate the effect so its Z axis points along the surface normal.
	# Pick an "up" direction that isn't parallel to the normal,
	# otherwise you get an error.
	var up :Vector3 = Vector3.UP
	var hit_normal :Vector3 = dat.collision_surf_norm
	# The looking_at function can't look at a hit_normal of 0,0,0
	# which did occasionally crop up. This if fixes it, though
	# it's hacky.
	if hit_normal.is_zero_approx(): # Too close to zero
		hit_normal = Vector3.RIGHT
	if abs(hit_normal.dot(up)) > 0.95: # Too close to parallel
		up = Vector3.RIGHT # use alternate "up"
	# -Z axis points toward the target.
	effect.global_basis = Basis.looking_at(hit_normal, up)


func get_controller() -> CharacterBodyControlParent:
	if !controller:
		push_error('No controller found. Did you forget to attach a controller to '+self.name)
	return controller

func get_hitbox() -> HitBoxComponent:
	return hit_box_component

func get_new_shootdata() -> ShootData:
	var sd :ShootData = ShootData.new()
	sd.set_shooter(self)
	if weapon_handler:
		sd.set_gun(weapon_handler.current_weapon)
	sd.aim_assist_obj = aim_assist
	sd.collision_exceptions = collision_exceptions
	return sd

func _on_camera_switch(new_cam:CameraGroup.CameraState) -> void:
	# Toggle contrail visibility off when in third person.
	# It just gets in the way.
	for c:Contrail in contrails:
		c.visible = new_cam != CameraGroup.CameraState.THIRDPERSON

func launch_countermeasures() -> void:
	if is_instance_valid(countermeasure):
		countermeasure.activate_countermeasure(get_new_shootdata())

func reset_target() -> void:
	if controller:
		controller.target_update_requested = true
		controller.select_target(self)

func set_team(t:String) -> void:
	team = t
