extends Node

# This was all based on this tutorial:
# https://www.youtube.com/watch?v=a0UQ-t-vuzY
# This is a location for anything we want to be globally accessible.

# Collision layers
const BODY_COLL_LAYER:int = 1
const BULLET_COLL_LAYER:int = 2
const NEARMISS_COLL_LAYER:int = 4
const SHIELD_COLL_LAYER:int = 8
const HITBOX_COLL_LAYER:int = 16
const EVERYTHING_COLL_LAYER:int = 1+2+4+8+16

# For now I'm globally turning off the hud when in
# camera views other than first person.
var targeting_hud_on : bool = true

# Until I find a better home for these functions, I'm
# putting them here
# Control-Shift-f to search for anywhere text is found.


# Get the member of the given groups who is nearest to
# the center of the looker's view.
# This is initially used by seeking missiles and
# NPCs.
# If there are no members of all the requested groups,
# then fewer groups will be required until a member
# is found or we run out of groups.
func get_center_most_from_groups(group_array:Array[String], looker:Node3D) -> HitBoxComponent:
	# Get a list of members of the groups
	var targets :Array[HitBoxComponent] = []
	# The following is the closest gdscript has to dowhile
	while true:
		targets = get_targetable_hitboxes_in_group(group_array[0])
		# If there are one or zero, quit now
		if targets.size() == 0:
			return null
		elif targets.size() == 1:
			return targets[0]
		# Loop over the remaining groups
		for i:int in range(1,group_array.size()):
			# Loop over the targets in reverse order,
			# removing targets that aren't in the group.
			for j:int in range(targets.size()-1, -1, -1):
				if !targets[j].is_in_group(group_array[i]):
					targets.remove_at(j)
		# If no targets remain, remove a group and try again
		if targets.size() == 0:
			if group_array.size()>1:
				group_array.pop_back()
			else:
				return null
		else:
			break
	# Identify target with smallest angle to
	return get_center_most(looker, targets)


# Get the member of the given group who is nearest to
# the center of the looker's view.
# This is initially used by seeking missiles and
# NPCs.
func get_center_most_from_group(group:String, looker:Node3D) -> HitBoxComponent:
	# Identify target from group with smallest angle to
	var targets:Array[HitBoxComponent] = get_targetable_hitboxes_in_group(group)
	return get_center_most(looker, targets)


# Get the member of the given group who has lowest
# angle from source and direction.
# This is used for selecting targets with the mouse.
func get_lowest_angleto_from_group(group:String, source:Vector3, direction:Vector3) -> HitBoxComponent:
	# Identify target from group with smallest angle to
	var targets:Array[HitBoxComponent] = get_targetable_hitboxes_in_group(group)
	return get_center_most_from_angle(targets, source, direction)


func get_targetable_hitboxes_in_group(group:String) -> Array[HitBoxComponent]:
	var targets:Array[HitBoxComponent]
	# Assign is good for converting one array to another type.
	# get_tree().get_nodes_in_group(group) returns Array[Node]
	# But I want to be good about types, so I assign those
	# values into a typed array named targets.
	# https://docs.godotengine.org/en/stable/classes/class_array.html#class-array-method-assign
	targets.assign(get_tree().get_nodes_in_group(group))
	# Remove all untargetable elements
	var i:int = targets.size()-1
	while 0 <= i:
		if !targets[i].can_be_targeted:
			targets.remove_at(i)
		i -= 1
	return targets


# Get item from array targets that is most centered
# from looker's perspective.
func get_center_most(looker:Node3D, targets:Array[HitBoxComponent]) -> HitBoxComponent:
	var most_centered:HitBoxComponent # This is a target-type variable
	var smallest_angle_to :float = 7.0 # Start off with any upper limit over 2pi
	var temp_angle_to : float
	for target:HitBoxComponent in targets:
		temp_angle_to = Global.get_angle_to_target(looker.global_position, target.global_position, -looker.global_transform.basis.z)
		if temp_angle_to < smallest_angle_to:
			smallest_angle_to = temp_angle_to
			most_centered = target
	return most_centered


# Get item from array targets that is lowest angle from
# source and direction.
func get_center_most_from_angle(targets:Array[HitBoxComponent], source:Vector3, direction:Vector3) -> HitBoxComponent:
	var most_centered:HitBoxComponent # This is a target-type variable
	var smallest_angle_to :float = 7.0 # Start off with any upper limit over 2pi
	var temp_angle_to : float
	for target:HitBoxComponent in targets:
		temp_angle_to = Global.get_angle_to_target(source, target.global_position, direction)
		if temp_angle_to < smallest_angle_to:
			smallest_angle_to = temp_angle_to
			most_centered = target
	return most_centered


# I'm pretty sure this is just used in
# Ship, Turret, and aim assist, and now in MassiveExplosion.
func get_angle_to_target(seeker_pos:Vector3, target_pos:Vector3, facing_dir:Vector3) -> float:
	# Pre: target_pos is a Vector3 representing x,y,z
	# coordinates in space.
	# seeker_pos is a Vector3 representing x,y,z
	# coordinates in space.
	# facing_dir is a Vector3 representing the direction
	# we want to find the angle with respect to.
	# Post: Uses Law of Cosines to calculate and
	# return the difference between heading angle
	# (facing_dir) and global angle to target
	# (dir_to) in radians.
	# Typically, facing_dir will be -seeker.global_transform.basis.z
	# but it can be useful to ask about 
	# seeker.global_transform.basis.y to see if target
	# is above or below, or use seeker.global_transform.basis.x
	# to see if target is to the left or right.
	# Return value guaranteed to be between 0 and pi
	var dir_to:Vector3 = seeker_pos.direction_to(target_pos)
	# Normalizing IS necessary under certain circumstances,
	# which do occur. Having the next two lines commented
	# was what was making the turret fire even when it
	# wasn't facing the player.
	facing_dir = facing_dir.normalized()
	dir_to = dir_to.normalized()
	return acos(facing_dir.dot(dir_to))


# This is just a helper function to organize interpolated
# turning toward target.
# If percent is 0 then no change will be made.
# If percent is 1 then seeker will snap to face target.
# If percent is 0.5 the seeker will cover half the angle
# to the target. You've got to be careful with how you
# use this otherwise you'll end up with a Xeno's
# paradox of forever covering half the distance and
# never reaching the target.
# The fixed rotation seek controller uses this well.
# To learn more, see 9 min into this video:
# https://www.udemy.com/course/complete-godot-3d/learn/lecture/40979546
func interp_face_target(seeker:Node3D, target_pos:Vector3, percent:float) -> Transform3D:
	# https://kidscancode.org/godot_recipes/4.x/3d/rotate_interpolate/index.html
	# I use transform.basis.y as relative "up" rather than Vector3.UP
	# So the object doesn't roll over when the target crosses past high noon
	var new_transform:Transform3D = seeker.transform.looking_at(target_pos, seeker.global_transform.basis.y)
	return seeker.transform.interpolate_with(new_transform, percent)


# Original source/inspiration:
# https://www.gamedev.net/forums/topic.asp?topic_id=401165
# (which has at least one typo, no negative in front of b
# in the quadratic equation)
# Positions and vectors are all either a tuple (x,y)
# in 2-dimensions or a triple (x,y,z) in 3-dimensions.
# Positions and vectors will be represented with
# capital letters.
# There's no difference between a position and a vector
# when it comes down to the calculation, I'm just
# distinguishing them to be pedantic.
# dot(A,B) represents the dot product of A and B.
# Let
# P1 = shooter position
# P2 = target position
# speed = projectile speed, a scalar
# V = target velocity
# then coefficients of a quadratic with time as the variable are:
# a = speed^2 - dot(V,V)
# b = -2*dot(V,P2-P1)
# c = -dot(P2-P1,P2-P1)
# and the position in space where the projectile can hit the
# target, if fired toward the position at t=0 is
# intercept = P2 + ((-b+sqrt(b^2-4*a*c))/(2*a)) * V
# but why?
# Instead of ((b+sqrt(b^2-4*a*c))/(2*a)), let's write t:
# intercept = P2 + t*V
# t is a scalar representing time. Therefore P2 + t*V is
# the position of the target at time t. The current
# position is P2 and it moves at velocity V so it will be
# at P2+t*V after t seconds.
# We want to find the value of t that makes the distance
# between the shooter P1 and where the target will be
# P2+t*V equal t*speed which is how far our projectile
# can travel in t seconds.
# So we set the magnitude of the vector P2+t*V - P1
# equal to t*speed:
# sqrt(dot(P2+t*V - P1, P2+t*V - P1)) = t*speed
# And then we solve for t. Step 1: square both sides.
# dot(P2+t*V-P1, P2+t*V-P1) = t^2*speed^2
# To pull t out of that dot product we need to apply the
# Bilinear property of the dot product three times over:
# https://en.wikipedia.org/wiki/Dot_product#Properties
# The property states:
# dot(A,rB+C) = r*dot(A,B)+dot(A,C)
# where A,B,C are vectors and r is a scalar.
# Before we apply the bilinear property it might help to
# rearrange our dot product to better match the form
# dot(P2+t*V-P1,P2+t*V-P1) =>
# dot(P2+t*V-P1,t*V+P2-P1)
# dot(     A   ,r*B+  C  )
# First application:
# dot(P2+t*V-P1,t*V+P2-P1) =>
# t*dot(P2+t*V-P1,V) + dot(P2+t*V-P1,P2-P1)
# We need to again apply the property on both sides, but
# let's rearrange first to better match the form of the property
# t*dot(P2+t*V-P1,V) + dot(P2+t*V-P1,P2-P1) =>
# t*dot(V,t*V+P2-P1) + dot(P2-P1,t*V+P2-P1)
#   dot(A,r*B+  C  ) + dot(  A  ,r*B+  C  )
# second and third application of the property yields:
# t*dot(V,t*V+P2-P1) + dot(P2-P1,t*V+P2-P1) =>
# t^2*dot(V,V)+t*dot(V,P2-P1) + t*dot(V,P2-P1)+dot(P2-P1,P2-P1) =>
# combining like terms
# t^2*dot(V,V) +2*t*dot(V,P2-P1)+ dot(P2-P1,P2-P1)
# Whew!
# Now remember this was all equal to t^2*speed^2 and our
# goal was to solve for t.
# t^2*dot(V,V) +2*t*dot(V,P2-P1)+ dot(P2-P1,P2-P1) = t^2*speed^2
# Subtract all the left side terms from both sides
# to get the following:
# t^2*(speed^2-dot(V,V)) -2*t*dot(V,P2-P1)- dot(P2-P1,P2-P1) = 0
# (You might reasonably ask, why not just subtract t^2*speed^2
# from both sides, wouldn't that be easier? Yes, it would, but
# we get nicer canceling of negative signs when we plug into
# the quadratic formula if we do it this way. )
# This is a quadratic!
# a*t^2 + b*t + c = 0
# with
# a = speed^2-dot(V,V)
# b = -2*dot(V,P2-P1)
# c = -dot(P2-P1,P2-P1)
# We can use the quadratic formula to solve for t
# t = ((-b+-sqrt(b^2-4*a*c))/(2*a))
# And that concludes our explanation of why our intercept point is
# intercept = P2 + t*V
# written as
# intercept = P2 + ((-b+sqrt(b^2-4*a*c))/(2*a)) * V
# (Note, -b was just b in the webpage above, which
# is a mistake.)
# When can it go wrong and what to do about it?
# What about when a = 0 ? (aka speed^2-dot(V,V)=0 )
# Or when b^2-4*a*c is negative?
# This can occur when speed of the target equals or
# surpasses speed of the projectile, in which case
# the projectile never reaches the target. No solution.
# I check for this explicitly in my code and simply
# use t=0 when that is the case. It's no use shooting
# the target anyway, so what's the point of leading it?
	#if bullet_speed <= target_velocity.length():
		#return target_pos
	#else:
		#return target_pos+largest_root_of_quadratic(a,b,c)*target_velocity
# Another problem: The quadratic formula has a +/-
# and we're only calculating the +
# What about (-b-sqrt(b^2-4*a*c))/(2*a) ?
# Our explainer (from website above) claims that this is
# never the desired value of t, and now our negative signs
# come in handy to see why! Dot producting a vector with
# itself always yields a positive number (just try it)
# and therefore c is always negative and a is positive
# so long as projectile speed is greater than target speed.
# ...actually I lost track of the rest of the explanation
# but it's certainly easy to see how the minus calculation
# will be less than the plus calculation, or even negative,
# which is not desirable unless we can travel backward in time!
# Further concerns:
# What if my shooter is also moving and the bullets inherit
# the shooter's velocity (which is reasonable because that's
# how actual physics work)?
# You should be able to simply use V = V_target - V_shooter
# instead of the V_target used above and it should work fine.
# What if it still doesn't work and I can't figure out why?
# 1. Check for typos, copy-paste errors, missing negative
# signs, mismatched parentheses.
# 2. Make sure you're calculating based on positions and
# vectors that you're actually using. I calculated position
# of shooter based on the center of the model, but then I
# spawned the bullets from the tip of the gun barrel which
# was not the same location at all.
# Here's my Godot script solution:
# You WILL notice missing negative signs because I
# cancelled them. For instance:
# b = -2*dot(V,P2-P1)
# c = -dot(P2-P1,P2-P1)
# t = ((-b+sqrt(b^2-4*a*c))/(2*a))
# becomes
# b = 2*dot(V,P2-P1)
# c = dot(P2-P1,P2-P1)
# t = ((b+sqrt(b^2+4*a*c))/(2*a))
func get_intercept(shooter_pos:Vector3,
					bullet_speed:float,
					target:HitBoxComponent) -> Vector3:
	# Determine target velocity
	var target_velocity:Vector3 = Vector3.ZERO
	target_velocity = target.get_velocity()
	# Begin calculating intercept
	var target_position:Vector3 = target.global_position
	# It's really easy if the target is not moving, but
	# we also need to protect against divide by zero and/or
	# imaginary results which occur when bullet speed is
	# slower than target speed
	var target_speed:float = target_velocity.length()
	if target_speed == 0.0 or bullet_speed <= target_speed:
		return target_position
	# For real, calculate intercept now
	var a:float = bullet_speed*bullet_speed - target_velocity.dot(target_velocity)
	var b:float = 2*target_velocity.dot(target_position-shooter_pos)
	var c:float = (target_position-shooter_pos).dot(target_position-shooter_pos)
	var time :float = (b+sqrt(b*b+4*a*c)) / (2*a)
	return target_position+time*target_velocity


# Get all children of a given node recursively.
# Source:
# https://www.reddit.com/r/godot/comments/40cm3w/looping_through_all_children_and_subchildren_of_a/
# https://www.reddit.com/r/godot/comments/40cm3w/comment/idf9vth/?utm_source=share&utm_medium=web2x&context=3
# Modified by Neal Holtschulte in 2024
func get_all_children(node:Node) -> Array[Node]:
	var nodes:Array[Node] = []
	for N:Node in node.get_children():
		nodes.append(N)
		if N.get_child_count() > 0:
			nodes.append_array(get_all_children(N))
	return nodes


# Get all the nodes belonging to the given
# group on the given branch / subtree
# source:
# https://www.reddit.com/r/godot/comments/o90vpv/comment/h38fvzg/
# Fixed and modified by Neal Holtschulte
func get_group_nodes_on_branch(group: String, branch: Node) -> Array:
	var group_nodes_on_branch :Array = []
	for child:Node in branch.get_children():
		if child.is_in_group(group):
			group_nodes_on_branch.append(child)
		if child.get_child_count() > 0:
			group_nodes_on_branch.append_array(get_group_nodes_on_branch(group,child))
	return group_nodes_on_branch


# Add the given node to the given team this is
# important for spawning in new units (and missiles)
# into the team group that they belong to
func add_to_team_group(to_add:Node, team:String) -> void:
	if team == "red team":
		TeamSetup.red_team.add_child(to_add)
		TeamSetup.red_team.set_team_properties(to_add)
	elif team == "blue team":
		TeamSetup.blue_team.add_child(to_add)
		TeamSetup.blue_team.set_team_properties(to_add)
	elif team == "":
		# This will occur for some testing scenes
		if MainScene.main_scene:
			MainScene.main_scene.add_to_scene(to_add)
		else:
			print('No team given when trying to add ', to_add, ' no main scene either. This might be okay in some testing scenarios')
	else:
		printerr('Unrecognized team %s in Global.gd load_level' % team)


# Returns true if the reticle was drawn on screen.
# Returns false if the reticle was not drawn.
# This function is called by gun.gd and camera_player_group.gd.
# This function is used for the player ship's lead or "look"
# indicator. It's also used for gun reticles. That's why
# target_reticles.gd uses a ray cast, but this does not.
# Gun and heading reticles should always be shown. Targeting
# reticles should not be shown if there is no line of sight.
# A significant chunk of the following is redundant with
# code in the target_reticles.gd's _process function.
func set_reticle(reticle:TextureRect, position:Vector3) -> bool:
	if !targeting_hud_on:
		reticle.hide()
		return false
	var current_camera:Camera3D = get_viewport().get_camera_3d()
	# If the camera can see the target reticle Node3D...
	if current_camera.is_position_in_frustum(position):
		# Get position to put the reticle
		var reticle_position:Vector2 = current_camera.unproject_position(position)
		# Show the reticle
		reticle.visible = true
		# Subtract half width and height to center the reticle.
		# The following does do elementwise multiplication.
		var half_size : Vector2 = (reticle.size * reticle.scale) /2.0
		reticle.set_global_position(reticle_position - half_size)
		return true
	else:
		reticle.hide()
		return false


func player_feedback(collider:Node3D, shoot_data:ShootData) -> void:
	if !shoot_data or !shoot_data.shooter or shoot_data.shooter != Ship.player:
		return
	if collider.is_in_group("damageable"):
		var parent:Node3D = collider.get_parent()
		if parent is Weakpoint:
			#print('damage to weakpoint') # strong_hit.wav
			AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.HIT_ON_WEAKPOINT)
			CameraGroup.cg.visualize_hit(CameraGroup.HIT_TYPE.STRONG)
		elif collider.is_in_group("shield"):
			#print('damage to shield') # shield_hit.wav
			# I commented this out because now there is a
			# sufficiently loud shield hit sound that can
			# be heard at a distance, associated with the
			# shield hit visual effect.
			#AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.HIT_ON_SHIELD)
			CameraGroup.cg.visualize_hit(CameraGroup.HIT_TYPE.SHIELD)
		else:
			#print('damage') # standard_hit.wav
			# I commented this out because now there is a
			# sufficiently loud hit sound that can
			# be heard at a distance, associated with the
			# hit visual effect.
			#AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.HIT_STANDARD)
			CameraGroup.cg.visualize_hit(CameraGroup.HIT_TYPE.STANDARD)
	else:
		#print('hit but no damage') # bad_hit.wav
		AudioManager.play(SoundEffectSetting.SOUND_EFFECT_TYPE.HIT_NO_DAMAGE)


# Efficiently remove invalid references from an array
func remove_invalid_references(array:Array) -> void:
	# Loop backwards to safely modify the array while
	# iterating through it.
	for i:int in range(array.size()-1, -1, -1):
		if !is_instance_valid(array[i]):
			array.remove_at(i)
