class_name MissileLockGroup extends Node3D

# This uses images from the kenney crosshair pack
# https://kenney.nl/assets/crosshair-pack

# Determines how the reticle moves and if skill is required
# to get the lock.
enum LockStyle {STANDARD, LERP, TIMEOUT}
@export var lock_style:LockStyle = LockStyle.STANDARD
var missile_lock:MissileLock

# If this is true, then this missile lock group
# is intended for npc use only. It will not
# use any targeting reticles or audio, and
# it will never depend on the camera.
# Instead, the missile lock will have a timer
# that counts down to lock and the timer
# can go slower or faster depending on the npc's
# angle to target. Lock can still be broken
# by target leaving range missile_range_sqd
# or by angle to target exceeding missile_lock_max_angle
var npc_missile_lock:bool = false # True if for npc use. Eliminates a lot of audio visual stuff that only humans need.
# This bool is used to trigger an alert the first time the NPC's lock countdown begins
var npc_seeking_began:bool = false

@export var lock_timeout:float = 4.0 ## Time in seconds needed to acquire lock
# Used to count down time to lock
var lock_timer:float = 0.0
# angle within which lock is possible at all
var lock_angle:float = 45.0 # degrees
## angle within which lock timer goes twice as fast
#var faster_lock_angle:float = 5.0 # degrees
## angle beyond which which lock timer increases rather than decreases
#var slower_lock_angle:float = 25.0 # degrees

# Gun to fire when launch is triggered
var missile_launcher:Gun

@export var missile_range:float = 4000.0 ## Range within which missile lock can be acquired.
# Calculated from missile_range
var missile_range_sqd:float ## Squared range within which missile lock can be acquired
 # Minimum missile range. This is only used by NPCs.
# I added this so NPCs don't smack the player in the face
# with a missile at the very last moment.
@export var missile_range_min:float = 1000.0
var missile_range_min_sqd:float
# Can achieve and maintain missile lock if target is within plus of minus of this angle from center.
@export_range(0, 90, 0.1, "radians_as_degrees") var missile_lock_max_angle: float = deg_to_rad(35.0)

# Track time since missile lock acquired
var time_since_lock :float = 0.0
# Then if missile is fired within this interval,
# give the missile more damage or better
# tracking or something
@export var quick_launch_interval :float = 0.1 # seconds

# Reference to the target so we can track it
var target:HitBoxComponent
# TextureRect used for the reticle when still
# acquiring target
@onready var acquiring:TextureRect = $AcquiringTargetReticle
# TextureRect used for the reticle when lock is acquired
@onready var lock:TextureRect = $TargetLockReticle
# Half the width of the lock TextureRect to display it centered
var lock_offset:Vector2
# Whether or not we are in the seeking state
var seeking:bool = false
# Whether or not we are in the locked state
var locked:bool = false

# Both missile lock audio clips were created here:
# https://sfxr.me/
# acquiring_lock.wav:
# https://sfxr.me/#3B4oczToDBf1ZudxJw3eXW3pRnb7c5EP2PZ3gcmDCQEa2qwdmPJzCHsycsMbZL7sRheQVGD4easck8q3zUazWYcAxZFmi98xssZFTcX3j3uL35AgMbPvmemQq
# missile_lock.wav:
# https://sfxr.me/#34T6PkicSdTU6KhbhjVmvuFsFxX1veMozKSTNVivzWmspYaK5BW7Ud7jbTsau4Nwj1emeASrXWm3dCnqDHPsJqr6JLfZGAxofPYWSH2WeidNBm2X6UKEoYLeT
# launch.wav:
# https://sfxr.me/#7BMHBGRSn16EV8KpNM4j9ES6TKTjQK7e2qFNdTg4UbAVtywt4433xC2Upgro2nAYUC1d2NSxYWqrKfPTd9gkSWYf2KK8jSYkyxvZp4qpu3zkt5NzQVfRzDo83
# quick_launch.wav:
# https://sfxr.me/#8ch7UZPD3piysvVk2KvB9bUgyCwkoLH4BhzF2oNUGJN39wwnhbWxZiKETKMD7sFvh3GCSRKHDpnh4p2DHn7Ug9DfVNm3k7pBFCRZYG1r7NtXbzr1HCpudsSG6
@onready var seeking_audio: AudioStreamPlayer = $SeekingAudio
@onready var locked_audio: AudioStreamPlayer = $LockedAudio
@onready var launch_audio: AudioStreamPlayer = $LaunchAudio
@onready var quick_launch_audio: AudioStreamPlayer = $QuickLaunchAudio
@onready var quick_launch_audio_alt: AudioStreamPlayer = $QuickLaunchAudioAlt

# There's got to be a better way to repeat the seeking tone
var repeat_tone_max_time:float = 0.5 # seconds
var repeat_tone_min_time:float = 0.05 # seconds
@onready var audio_timer: Timer = $AudioTimer

# The following two variables get set by team_setup.gd
var team:String
var enemy_team:String

# I wish there was a way to decouple the missile lock group
# from its parent ship, but for now this reference is the
# simplest solution
var my_parent:Ship


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	missile_range_sqd = missile_range * missile_range
	missile_range_min_sqd = missile_range_min * missile_range_min
	acquiring.hide()
	lock_offset = lock.size/2.0
	lock.hide()
	# Set up the style of missile lock
	match lock_style:
		LockStyle.STANDARD:
			missile_lock = MissileLock.new()
		LockStyle.LERP:
			missile_lock = MissileLockLerp.new()
		LockStyle.TIMEOUT:
			missile_lock = MissileLockTimeout.new()
	missile_lock.lock_acquired.connect(acquire_lock)
	missile_lock.acquiring_offset = acquiring.size/2.0


func setup_missile_lock_group(parent_ship:Ship, gun_res:GunStats) -> void:
	# Get the parent reference
	my_parent = parent_ship
	# Connect to controller signals
	var control:CharacterBodyControlParent = my_parent.get_controller()
	control.line_of_sight_lost.connect(stop_seeking)
	control.target_updated.connect(attempt_to_start_seeking)
	control.attempt_to_fire_missile.connect(attempt_to_fire_missile)
	# Set up the missile launched from resource
	if gun_res:
		missile_launcher = GunSpawner.new_gun_from_resource(gun_res, self)


func set_as_NPC() -> void:
	npc_missile_lock = true


# The Ship that this scene is a child of ought to be the
# targeter. This function will be called from
# physics_process with delta as elapsed time.
func update(delta:float) -> void:
	# Choose between npc and player update
	if npc_missile_lock:
		npc_update(delta)
	else:
		player_update(delta)


func npc_update(delta:float) -> void:
	# NPCs attempt to start seeking at all times
	if !seeking:
		attempt_to_start_seeking()
	# If the target is invalid, stop seeking
	# and do nothing further in this function
	if !is_instance_valid(target):
		stop_seeking()
		return
	# Also stop seeking if target is out of range or offscreen
	var dist_to_target_sqd:float = my_parent.global_position.distance_squared_to(target.global_position)
	if missile_range_sqd < dist_to_target_sqd \
	or dist_to_target_sqd < missile_range_min_sqd \
	or Global.get_angle_to_target(my_parent.global_position, target.global_position, -my_parent.global_basis.z) > missile_lock_max_angle:
		stop_seeking()
		return
	# Otherwise target is valid and we're either seeking
	# or locked.
	if seeking:
		npc_seeking_update(delta)
	if locked:
		attempt_to_fire_missile()


func player_update(delta:float) -> void:
	# If the target is invalid, stop seeking (if we were
	# seeking) and do nothing further
	if !is_instance_valid(target):
		if seeking:
			stop_seeking()
		return
	# Also stop seeking if target is out of range or offscreen
	elif seeking and \
	(my_parent.global_position.distance_squared_to(target.global_position) > missile_range_sqd \
	or Global.get_angle_to_target(my_parent.global_position, target.global_position, -my_parent.global_basis.z) > missile_lock_max_angle):
		stop_seeking()
	# Otherwise target is valid and we're either seeking
	# or locked.
	else:
		# Get onscreen position of target
		var target_onscreen:Vector2 = get_viewport().get_camera_3d().unproject_position(target.global_position)
		if seeking:
			# Move reticle into position and, if it's
			# close enough, acquire lock
			missile_lock.continue_seeking(delta, target_onscreen, acquiring)
		# It seems like this should be an elif,
		# but there's a messy little one frame
		# flicker between the reticles if you
		# make it an elif, so don't!
		if locked:
			time_since_lock += delta
			lock.set_global_position(target_onscreen - lock_offset)


# An alternative implementation of this method is found below.
func npc_seeking_update(delta:float) -> void:
	var angle_to:float = rad_to_deg(Global.get_angle_to_target(my_parent.global_position, target.global_position, -my_parent.global_basis.z))
	# Target is at a bad angle
	if angle_to < lock_angle:
		# If seeking had not already begun, alert target
		if !npc_seeking_began:
			target.seeking_lock(my_parent)
			npc_seeking_began = true
		# Decrease lock timer countdown
		lock_timer -= delta
	# Check for lock on
	if lock_timer < 0.0:
		acquire_lock()
# I have decided that this is too complex. I'm keeping it
# in a comment, but for now let's just have a fixed lock
# on time.
#func npc_seeking_update(delta:float) -> void:
	#var angle_to:float = rad_to_deg(Global.get_angle_to_target(my_parent.global_position, target.global_position, -my_parent.global_basis.z))
	## Target is at a bad angle
	#if slower_lock_angle < angle_to:
		## lock timer increases rather than decreases
		## up to the lock_timeout amount
		#lock_timer = min(lock_timer+delta, lock_timeout)
	#else:
		## If seeking had not already begun, alert target
		#if !npc_seeking_began:
			#target.seeking_lock(my_parent)
			#npc_seeking_began = true
		## Target is at an okay angle
		#if faster_lock_angle < angle_to:
			## Normal amount of time passes
			#lock_timer -= delta
		## Target is at a great angle
		#else:
			## lock timer goes twice as fast
			#lock_timer -= 2.0*delta
	## Check for lock on
	#if lock_timer < 0.0:
		#acquire_lock()


# Try to begin seeking target as long as
# there exists a valid target and the
# missile launcher is cooled down and ready.
# If no target currently exists, the centermost
# from targeter's perspective will be sought.
func attempt_to_start_seeking(new_target:HitBoxComponent = null) -> void:
	# Summary:
	# "target" is the instance variable for this missile lock group
	# If target and new_target match and are not null
	#     do nothing
	# else if target is not null
	#     unset target because we are swapping to a different target
	# If new_target is not null
	#     set target to be new_target
	# else (new_target is null)
	#     get a new target from center of the ship's view.
	
	# If target and maybe_target match and are not null
	# and another missile is ready to go, start seeking
	if target == new_target and new_target != null and missile_launcher.ready_to_fire():
		# Start seeking and return
		start_seeking()
		return
	
	# Tell the current target that we lost lock because we're
	# about to reset our target anyway. It's possible
	# we reset to the same target, but cross that bridge
	# when you come to it.
	if is_instance_valid(target):
		target.lost_lock(my_parent)
	
	# If maybe_target is not null then set our new target
	# to be maybe_target.
	if new_target:
		target = new_target
	else: #(maybe_target is null)
		# Target most central enemy team member
		target = Global.get_center_most_from_group(enemy_team,my_parent)
		# If this fails for any reason (like when no enemies
		# are available) then return early
		if !is_instance_valid(target):
			return
	# Create missile reticle and put it on the screen
	# only if another missile is ready to fire
	if !missile_launcher.ready_to_fire():
		return
	start_seeking()
	# NPC's call target.seeking_lock(targeter) in 
	# npc_seeking_update, so don't do it here.
	if !npc_missile_lock:
		target.seeking_lock(my_parent)


# Fire missile if lock is acquired and target is valid
func attempt_to_fire_missile() -> void:
	if locked and is_instance_valid(target):
		launch()
		# Tell the target that it's got a missile inbound
		target.missile_inbound(my_parent)
	stop_seeking()


func start_seeking() -> void:
	seeking = true
	lock_timer = lock_timeout # Reset
	if npc_missile_lock:
		return
	# Otherwise run the code for a player,
	# which includes audio and visuals.
	var target_onscreen:Vector2 = get_viewport().get_camera_3d().unproject_position(target.global_position)
	# Position reticle
	missile_lock.start_seeking(target_onscreen)
	# Don't beep immediately. Don't show immediately and
	# give max delay audio delay.
	# The beep and flicker of the reticle are annoying when
	# you're just retargeting. I moved acquiring.show() to
	# the timeout of the audio timer.
	audio_timer.start(repeat_tone_max_time)


func stop_seeking() -> void:
	if is_instance_valid(target):
		target.lost_lock(my_parent)
	seeking = false
	locked = false
	npc_seeking_began = false # Reset
	time_since_lock = 0.0
	missile_lock.stop_seeking()
	if !npc_missile_lock:
		acquiring.hide()
		lock.hide()
		seeking_audio.stop()
		locked_audio.stop()


# Fire the missiles!
func launch() -> void:
	if !is_instance_valid(target):
		return
	# Fire zee missile!
	var sd:ShootData = my_parent.get_new_shootdata()
	# Determine if this is a quick launch
	var is_quick_launch:bool = time_since_lock <= quick_launch_interval
	# If the is not an npc missile lock then play audio
	if !npc_missile_lock:
		if is_quick_launch:
			quick_launch_audio_alt.play()
			#quick_launch_audio.play()
			# Don't let NPCs use quick launch since it's supposed to be skill-based
			sd.super_powered = true
		else:
			quick_launch_audio.play()
			#launch_audio.play()
	# Replace the default weapon handler gun with the
	# missile launcher.
	sd.set_gun(missile_launcher)
	sd.target = target
	sd.shoot()


func acquire_lock() -> void:
	locked = true
	seeking = false
	target.lock_acquired(my_parent)
	npc_seeking_began = false # Reset
	if !npc_missile_lock:
		acquiring.hide()
		lock.show()
		locked_audio.play()


# Replay the seeking audio
func _on_audio_timer_timeout() -> void:
	if seeking and !locked:
		acquiring.show()
		seeking_audio.play()
		audio_timer.start(missile_lock.get_audio_delay(repeat_tone_min_time, repeat_tone_max_time))


func set_team(t:String) -> void:
	team = t
	if team == "red team":
		enemy_team = "blue team"
	else:
		enemy_team = "red team"
