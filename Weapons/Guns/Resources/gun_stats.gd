class_name GunStats extends Resource

@export_group("Gun Properties")

# name is literally just to help me remember what this
# gun is about in the inspector
@export var name:String = ''

@export var gun_type:GunSpawner.GUN_TYPE
@export var bullet_type:BulletSpawner.BULLET_TYPE
@export var damage:float = 1.0
@export var bullet_speed:float = 1000.0
@export var bullet_timeout:float = 2.0 ## Seconds
@export var timeout_vary_percent:float = 0.05 ## Randomly vary the timeout by this percent
@export var fire_rate:float = 1.0 ## Shots per second
const INFINITE_AMMO:int = 2**30-1
@export var magazine_size:int = INFINITE_AMMO ## Default is infinite ammo, no reload
@export var reload_time:float = 1.0 ## seconds
# Whether gun is automatic or not. If true then
# holding the shoot button will fire this weapon
# as often as possible.
# If false, then this weapon will only fire when
# shoot is first pressed. Shoot must then be
# released and pressed again before firing.
@export var automatic:bool = true
# Later in the code I cut spread in half so
# that the spread total is spread rather
# than plus or minus spread.
@export_range(0, 90, 0.1, "radians_as_degrees") var spread: float = 0.0
# How many bullets to spawn simultaneously.
# Used for shotgun-type weapons
@export var simultaneous_shots:int = 1

@export var fire_sound: SoundEffectSetting.SOUND_EFFECT_TYPE = SoundEffectSetting.SOUND_EFFECT_TYPE.NONE
@export var reload_sound: SoundEffectSetting.SOUND_EFFECT_TYPE = SoundEffectSetting.SOUND_EFFECT_TYPE.NONE

@export var muzzle_flash : PackedScene
@export var reticle:CompressedTexture2D

@export var position:Vector3 =Vector3(0.0, 0.0, 0.0) ## For adjusting the position where the bullets come out

@export var gun_model:PackedScene
@export var model_adjust:Vector3 =Vector3(0.0, 0.0, 0.0) ## For adjusting the position of the gun model


# The following properties only apply to the
# "Burst Gun" gun variant
@export_group("Burst Gun Properties")
@export var burst_total:int = 3 ## Shots per burst
@export var burst_rate:float = 12.0 ## Shots per second (distinct from bursts per second, which is determined by the base gun property fire_rate)


# The following properties only apply to the
# "Laser Gun" gun variant
@export_group("Laser Gun Properties")
@export var damage_max:float = 10.0
@export var ray_length:float = 1000.0 ## Meters
@export var power_on_time:float = 5.0 ## Seconds
@export var power_off_time:float = 5.0 ## Seconds


# Get a deep copy
func create_instance() -> GunStats:
	var instance:GunStats = self.duplicate()
	# Reset any variables that might have been changed...
	# ...but I don't think any would have been changed.
	#instance.health = max_health
	#instance.block = 0
	return instance
