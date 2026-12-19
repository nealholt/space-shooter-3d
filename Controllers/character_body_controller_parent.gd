@abstract
class_name CharacterBodyControlParent extends Node
# Parent class for movement controllers for fighters,
# whether NPC or player

# The following signals were added to decouple controllers
# from missile lock components. The idea is that ship.gd
# will now connect these signals to the missile_lock_group,
# if any.
# These signals are used in inheriting classes.
@warning_ignore("unused_signal") # Added so the debugger stops nagging me.
signal line_of_sight_lost
@warning_ignore("unused_signal") # Added so the debugger stops nagging me.
signal target_updated(new_target:HitBoxComponent)
@warning_ignore("unused_signal") # Added so the debugger stops nagging me.
signal attempt_to_fire_missile
# Currently only used by player controller
@warning_ignore("unused_signal") # Added so the debugger stops nagging me.
signal transitioned(new_state:EngineState)

@export var stats:ControllerStats

# Set to true only if this controller is for a human player
var is_player:bool = false

# Currently targeted hitbox
var target:HitBoxComponent

# Fundamental control inputs
var pitch_input: float = 0.0
var roll_input: float = 0.0
var yaw_input: float = 0.0

var friction: float = 1.0 # Friction is multiplied by delta
var impulse: float = 0.0 # z-axis impulse / speed
var x_impulse: float = 0.0 # strafe left / right
var y_impulse: float = 0.0 # strafe up / down

# The following two variables get set by team_setup.gd
var team:String
var enemy_team:String

# Use state to control audio in EngineAV class.
# This is currently only used by player controller
enum EngineState {
	DEFAULT,
	AFTERBURNER,
	DRIFT,
	BRAKE
}
var engine_state :EngineState = EngineState.DEFAULT


func _ready() -> void:
	# Set friction from stats
	friction = stats.friction_std


# Update every physics frame. This is called from ship
func Update(ship:Ship, delta:float) -> void:
	select_target(ship)
	move_and_turn(ship, delta)
	# Handle shooting of guns and missiles
	shoot(ship.get_new_shootdata())
	# Miscellaneous action (for now just switch weapon)
	misc_actions(ship)

func turn(mover:Ship, delta:float) -> void:
	# Pitch roll and yaw
	mover.transform.basis = mover.transform.basis.rotated(mover.transform.basis.z, roll_input*delta)
	mover.transform.basis = mover.transform.basis.rotated(mover.transform.basis.x, pitch_input*delta)
	mover.transform.basis = mover.transform.basis.rotated(mover.transform.basis.y, yaw_input*delta)
	# Prevent floating point errors from accumulating. (Not sure if necessary)
	mover.transform.basis = mover.transform.basis.orthonormalized()

func move_and_turn(mover:Ship, delta:float) -> void:
	turn(mover, delta)
	# New velocity is old velocity * friction + impulse in current direction
	var new_dir:Vector3 = (-mover.transform.basis.z * impulse + mover.transform.basis.x * x_impulse + mover.transform.basis.y * y_impulse) * delta
	# Apply friction on a per unit time basis
	mover.velocity = mover.velocity * (1-clamp(friction*delta,0,1)) + new_dir
	
	# Move, collide, and bounce off
	# Resources used:
	# https://docs.godotengine.org/en/stable/tutorials/physics/using_character_body_2d.html
	var collision :KinematicCollision3D = mover.move_and_collide(mover.velocity * delta)
	if collision:
		#print()
		#print(mover)
		#print('collided with')
		#var temp_collider = collision.get_collider()
		#print(temp_collider.get_parent())
		
		# Deal collision damage.
		# Factor in collision angle and speed.
		var temp:Vector3 = collision.get_normal()
		var collision_severity:float = get_collision_severity(temp.angle_to(mover.velocity), mover.velocity.length())
		mover.collision_occurred(collision_severity)
		# Collision angles close to 180 are essentially head on.
		# Collision angles close to 90 are glancing blows.
		#print('\nAngle of collision %d' % int(rad_to_deg(collision.get_angle(0, -mover.global_basis.z))))
		# The following gets the exact same value as the
		# above print statement.
		#var temp:Vector3 = collision.get_normal()
		#print('Angle of normal to heading %d' % int(rad_to_deg(temp.angle_to(-mover.global_basis.z))))
		# HOWEVER, The following are almost never the same! Weird.
		#print('\nAngle of collision %d' % int(rad_to_deg(collision.get_angle(0, mover.velocity))))
		#var temp:Vector3 = collision.get_normal()
		#print('Angle of normal to heading %d' % int(rad_to_deg(temp.angle_to(mover.velocity))))
		
		# Bounce off
		mover.velocity = mover.velocity.bounce(collision.get_normal())
		
		# Apply an impulse and a torque to whatever we hit.
		# Except don't really because you should check that
		# we hit a rigid body, otherwise this throws an error.
		# https://docs.godotengine.org/en/stable/classes/class_rigidbody2d.html#class-rigidbody2d-method-apply-central-impulse
		# https://www.youtube.com/watch?v=SJuScDavstM
		#collision.get_collider().apply_central_impulse(-collision.get_normal()*100)
		#collision.get_collider().apply_torque_impulse(mover.transform.basis.y)


# Returns a number between 0 and 1.
# 0 is a trivial collision.
# 1 is a catastrophic collision.
# collision_angle_rads is the angle from the ship to the
# collision point in radians. Pi (180) is a head-on
# collision. Pi/2 (90) is a glancing blow to the side of
# the ship.
# speed is literally the length of the velocity vector.
func get_collision_severity(collision_angle_rads:float, speed:float) -> float:
	# collision_angle_rads/PI ranges between 1/2 and 1
	# so, multiply it by 2 so it ranges between 1 and 2
	# then subtract 1 so it ranges between 0 and 1 as desired.
	# Sometimes it's slightly below 1/2, not sure why, but
	# we're talking fractions of degrees so I'm just going to
	# clamp it to be sure.
	var angle:float = clamp((2*collision_angle_rads/PI - 1), 0.0, 1.0)
	# This is hacky as fuck, but we're just going to assume that
	# a speed of 100 is a lot.
	return clamp(angle * (speed/100.0), 0.0, 1.0)

# Only the player should call this function
func select_target_screen_center(targeter:Ship) -> void:
	# Target most central enemy team member
	set_target(targeter, Global.get_center_most_from_group(enemy_team, targeter))

# Only the player should call this function
func select_target_from_mouse(targeter:Ship) -> void:
	# Target most central enemy team member
	# based on where the mouse is looking.
	# Point in direction of mouse viewed from camera
	var camera :Camera3D = InputManager.im.current_viewport.get_camera_3d()
	var origin :Vector3 = camera.project_ray_origin(InputManager.im.mouse_pos)
	var direction :Vector3 = camera.project_ray_normal(InputManager.im.mouse_pos)
	set_target(targeter, Global.get_lowest_angleto_from_group(enemy_team, origin, direction))

func get_target_or_null() -> HitBoxComponent:
	if is_instance_valid(target):
		return target
	else:
		return null

# Switch to a new target. 'targ' is the new target
func set_target(targeter:Ship, targ:HitBoxComponent) -> void:
	# If current target is non-null, unset current target
	if is_instance_valid(target):
		target.set_targeted(false, targeter)
		target = null
	# If new target is valid
	if is_instance_valid(targ):
		# Set new target
		target = targ
		target.set_targeted(true, targeter)
		# Signal
		target_updated.emit(targ)

func misc_actions(_actor:Ship) -> void:
	pass

# This lets the controller decide how to respond
# to damage. For now it exists so npcs can take
# evasive maneuvers when they get shot.
# amount is the amount of health lost.
# ship.gd connects health_lost signal to this function
func took_damage(_health:HealthComponent, _amount:float) -> void:
	#printerr('For the near future, took_damage in character_body_control_parent should be overriden by child class.')
	pass # Player controller doesn't currently use this function

@abstract func select_target(_targeter:Ship) -> void

@abstract func shoot(data:ShootData) -> void

@abstract func enter_death_animation() -> void

func set_team(t:String) -> void:
	team = t
	if team == "red team":
		enemy_team = "blue team"
	else:
		enemy_team = "red team"
