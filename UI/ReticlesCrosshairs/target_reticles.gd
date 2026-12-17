class_name TargetReticles extends Node3D
# This uses images from the kenney crosshair pack
# https://kenney.nl/assets/crosshair-pack

# Original Source:
# https://www.youtube.com/watch?v=EKVYfF8oG0s&ab_channel=LegionGames
# I (Neal) contributed to the patreon to save myself time
# and grab the script. I have made small changes such as:
#   -adding comments
#   -adding types to the variables
#   -replaced Vector2(32,32) with $TargetReticle.size/2.0 in case I want to make the reticles bigger
#   -added set_color function
#   -changed size/scale of reticles under Control->Layout->Transform
#   -added third reticle at a distance and export variable for the distance limit
#   -Added code to set reticle based on distance to camera
#   -(Did I ever get this working?) Attempted to dynamically size and transparency the reticles
#   -Added code and image for a special reticle when targeted
#   -Added enum for different sets of reticles
#   -Added an animation when target is selected
#   -Added a line to a label on selected target which includes distance to target
# see "Scale reticle size and transparency with distance" below, but
# couldn't get it working.
#   -I've added even more and have not kept up with noting all my changes

# Copyright (c) 2023 Legion Games Inc.
#Permission is hereby granted, free of charge, to any person obtaining a copy
#of this software and associated documentation files (the "Software"), to deal
#in the Software without restriction, including without limitation the rights
#to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
#copies of the Software, and to permit persons to whom the Software is
#furnished to do so, subject to the following conditions:
#The above copyright notice and this permission notice shall be included in all
#copies or substantial portions of the Software.
#THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
#IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
#FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
#AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
#LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
#OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
#SOFTWARE.

const RETICLE_FOLDER:String = 'res://UI/ReticlesCrosshairs/Images/'

@onready var animation_player :AnimationPlayer = $AnimationPlayer
@onready var dynamic_panel :DynamicPanel = $DynamicPanel

@export var target_text : String = '' ## Text label for this target when it is directly targeted by the player

# Which set of reticle images to use
enum ReticleSet {FIGHTER, TURRET, WEAKPOINT, REACTOR, MISSILE, NONE}
@export var reticle_set:ReticleSet

# Squared distance at which to use smaller reticle
@export var distance_cutoff :float = 250.0
var distance_cutoff_sqd : float

# Squared distance to camera
var cam_distance:float

# Node2Ds containing TextureRects for the reticles
@onready var target_reticle :Node2D = $TargetNode2D
@onready var offscreen_reticle :Node2D = $OffscreenNode2D
@onready var distant_reticle :Node2D = $DistantNode2D
@onready var targeted_reticle :Node2D = $TargetedNode2D

# reticle_offset is half the reticle width and height so
# they can more easily be displayed centered.
var offscreen_reticle_offset:Vector2
var viewport_center:Vector2
var max_reticle_position:Vector2

# If true, reticle will be shown whether or not it's targeted.
# This is used for missiles that are targeting the player.
var always_show:bool = false

@export var hitbox:HitBoxComponent

var is_targeted_by_player:bool = false


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_reticle_textures(reticle_set)
	distance_cutoff_sqd = distance_cutoff * distance_cutoff
	is_targeted_by_player = false
	hide_all()
	#camera = get_viewport().get_camera_3d()
	offscreen_reticle_offset = $OffscreenNode2D/OffscreenReticle.size/2.0
	# Get the center of the screen so we can calculate where
	# to put offscreen indicator reticle by drawing a line
	# from the offscreen position to the center:
	viewport_center = Vector2(get_viewport().size) / 2.0
	# Get the max distance along x and y axes that
	# the reticle can go so that it's still visible,
	# but then bring it in a little with the 0.95
	max_reticle_position = (viewport_center-offscreen_reticle_offset) * 0.95
	set_target_text.call_deferred(target_text)
	# Connect to hitbox signal:
	if hitbox:
		hitbox.is_targeted.connect(set_targeted)


func _process(_delta:float) -> void:
	hide_all() # Reset all to hidden
	# A significant chunk of the following is redundant with
	# code in the Global.set_reticle function.
	
	var current_camera:Camera3D = get_viewport().get_camera_3d()
	
	# If the hud is off, hide the panel and return
	if !Global.targeting_hud_on:
		dynamic_panel.visible = false
		return
	# Try to put reticle on screen
	if current_camera.is_position_in_frustum(global_position):
		# If camera does not have line of sight on the object
		# with the reticle, then abort.
		# Without the is_instance_valid check there can be an error
		# when the player dies.
		if !is_instance_valid(Ship.player):
			return
		var obscured:bool = !RayOnDemand.me.line_is_clear_plus(global_position, current_camera.global_position, Ship.player)
		if obscured:
			return
		# Get position to put the reticle
		var reticle_position:Vector2 = current_camera.unproject_position(global_position)
		var reticle_to_use:Node2D
		# If targeted and the player is valid
		# then show target reticle and label.
		# Otherwise choose between near and far reticles.
		if (is_targeted_by_player or always_show) and is_instance_valid(Ship.player):
			# Get distance to target
			var dist:float = global_position.distance_to(Ship.player.global_position)
			# Set reticle
			reticle_to_use = targeted_reticle
			# Position dynamic panel
			dynamic_panel.visible = true
			dynamic_panel.set_start_position(reticle_position, str(int(dist))+' m')
		# If distance to camera is greater than the cutoff,
		# swap to the distant reticle variant
		elif distance_cutoff_sqd < global_position.distance_squared_to(current_camera.global_position):
			reticle_to_use = distant_reticle
		else:
			reticle_to_use = target_reticle
		reticle_to_use.visible = true # Show the reticle
		reticle_to_use.set_global_position(reticle_position)
	# Reticle is off screen
	elif is_targeted_by_player or always_show:
		display_offscreen_reticle(current_camera)
		dynamic_panel.visible = false
	#else:
	# Otherwise reticle is neither on screen nor targeted.
	# Don't display it.


func set_reticle_textures(rs:ReticleSet) -> void:
	if rs == ReticleSet.FIGHTER:
		pass # Use all defaults
	elif rs == ReticleSet.TURRET:
		$TargetNode2D/TargetReticle.texture = preload(RETICLE_FOLDER+'crosshair121.png')
		#$OffscreenNode2D/OffscreenReticle.texture = preload() # use default
		$DistantNode2D/DistantReticle.texture = preload(RETICLE_FOLDER+'crosshair120.png')
		$TargetedNode2D/TargetedReticle.texture = preload(RETICLE_FOLDER+'crosshair134.png')
	elif rs == ReticleSet.WEAKPOINT:
		$TargetNode2D/TargetReticle.texture = preload(RETICLE_FOLDER+'crosshair044.png')
		#$OffscreenNode2D/OffscreenReticle.texture = preload() # use default
		$DistantNode2D/DistantReticle.texture = preload(RETICLE_FOLDER+'crosshair043.png')
		$TargetedNode2D/TargetedReticle.texture = preload(RETICLE_FOLDER+'crosshair050.png')
	elif rs == ReticleSet.REACTOR:
		$TargetNode2D/TargetReticle.texture = preload(RETICLE_FOLDER+'crosshair056.png')
		#$OffscreenNode2D/OffscreenReticle.texture = preload() # use default
		$DistantNode2D/DistantReticle.texture = preload(RETICLE_FOLDER+'crosshair057.png')
		$TargetedNode2D/TargetedReticle.texture = preload(RETICLE_FOLDER+'crosshair058.png')
	elif rs == ReticleSet.MISSILE:
		$TargetNode2D/TargetReticle.texture = preload(RETICLE_FOLDER+'crosshair085.png')
		#$OffscreenNode2D/OffscreenReticle.texture = preload() # use default
		$DistantNode2D/DistantReticle.texture = preload(RETICLE_FOLDER+'crosshair086.png')
		$TargetedNode2D/TargetedReticle.texture = preload(RETICLE_FOLDER+'crosshair101.png')
	else: #if rs == ReticleSet.NONE:
		# Not only should there be no reticle, but delete self.
		# Last I checked, only shields do this. No independent
		# reticle for shields.
		Callable(queue_free).call_deferred()


# This was moved into a function for organizational purposes
func display_offscreen_reticle(camera:Camera3D) -> void:
	offscreen_reticle.show()
	# Calculations to keep the off screen reticle on the
	# edge of the screen.
	# https://www.youtube.com/watch?v=EKVYfF8oG0s&t=300s
	var local_to_camera:Vector3 = camera.to_local(global_position)
	var reticle_position:Vector2 = Vector2(local_to_camera.x, -local_to_camera.y)
	if reticle_position.abs().aspect() > max_reticle_position.aspect():
		reticle_position *= max_reticle_position.x / abs(reticle_position.x)
	else:
		reticle_position *= max_reticle_position.y / abs(reticle_position.y)
	offscreen_reticle.set_global_position(viewport_center + reticle_position - offscreen_reticle_offset)
	var angle:float = Vector2.UP.angle_to(reticle_position)
	offscreen_reticle.rotation = angle


func hide_all() -> void:
	target_reticle.visible = false
	distant_reticle.visible = false
	offscreen_reticle.visible = false
	targeted_reticle.visible = false


func set_color(c:Color) -> void:
	# Set amount of transparency
	target_reticle.modulate = Color(c, 0.5)
	offscreen_reticle.modulate = Color(c, 1.0) # No transparency
	distant_reticle.modulate = Color(c, 0.5)
	targeted_reticle.modulate = Color(c, 0.7)


func die() -> void:
	is_targeted_by_player = false
	queue_free()


func setup_from_stats(stats:ShipStats) -> void:
	set_target_text(stats.target_reticle_text)
	set_reticle_textures(stats.reticle_set)


func set_target_text(s:String) -> void:
	target_text = s
	dynamic_panel.set_target_text(s)


func set_reticle_scale(percent:float) -> void:
	var scl :Vector2 = Vector2(percent, percent)
	target_reticle.scale = scl
	offscreen_reticle.scale = scl
	distant_reticle.scale = scl
	targeted_reticle.scale = scl


# b is true if targeted, false otherwise.
# We can't guarantee that targeter is a ship. It could be a
# turret. So we declare it as Node3D
func set_targeted(b:bool, targeter:Node3D) -> void:
	# Currently this function only handles the visuals of targeting
	# that's why we return early if the player isn't the targeter
	if Ship.player != targeter:
		return
	is_targeted_by_player = b and Ship.player == targeter
	# If is targeted by the player,
	# play the animation and show the tag
	if !is_targeted_by_player:
		dynamic_panel.visible = false
		return
	if animation_player.is_playing():
		#print('animation stopped')
		animation_player.stop()
	#print('ZoomOnDistantTarget')
	#print(animation_player.is_playing())
	animation_player.play('ZoomOnTarget')
	# Show or hide dynamic panel
	dynamic_panel.visible = true
