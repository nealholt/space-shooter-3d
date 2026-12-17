class_name MainScene extends Node

# Static self reference.
# Now any script can reference the main_scene like so:
# MainScene.main_scene
# BE WARNED: This will not work correctly if there is more
# than one MainScene in a scene.
static var main_scene:MainScene = null

# The following is based on this tutorial:
# https://www.youtube.com/watch?v=a0UQ-t-vuzY

@onready var hud: Control = $HUD
@onready var menu: Control = $Menu
@onready var background_image: TextureRect = $Menu/BackgroundImage
@onready var main_3d: Node3D = $Main3D
@onready var pause_canvas_layer: CanvasLayer = $PauseCanvasLayer
@onready var loading_screen: LoadingScreen = $LoadingScreen

# Currently loaded level
var level_instance: Node
var fullscreen:bool = true
var level_string:String ## String used to load current level


func _ready() -> void:
	# Make this scene statically accessible
	if main_scene:
		push_error('ERROR: Unique static MainScene reference has already been set. This should only ever get set once.')
	main_scene = self
	# Start with load level 1 button focused. This lets you
	# use arrow keys and enter to nabigate the menus.
	# After completing a level, you might want to default
	# the next level to be in focus.
	$Menu/HBoxContainer/SceneOptions/LoadBalloons.grab_focus()
	# Set display to fullscreen. When I tried to set
	# fullscreen as the default in project settings,
	# the toggle button was broken, but this way it works.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# Make sure the interface is synced with the default
	# input manager settings.
	_on_toggle_inverted_toggled(InputManager.im.use_inverted)
	_on_toggle_controls_toggled(InputManager.im.use_mouse_and_keyboard)
	
	cache_vfx()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta:float) -> void:
	# Display player velocity
	if Ship.player and is_instance_valid(Ship.player):
		$HUD/Demo.text = "Velocity: %.0f" % Ship.player.velocity.length()
		if Ship.player.health_component:
			$HUD/Demo.text += "\nHealth: %.d" % Ship.player.health_component.health
		$HUD/Demo.text += "\nFPS: %d" % Engine.get_frames_per_second()


func _input(_event: InputEvent) -> void:
	# Exit to main menu on exit, or if we're already
	# on the main menu, exit game
	if Input.is_action_just_released('exit'):
		if menu.visible:
			#print('quitting')
			get_tree().quit()
		else:
			#print('to main menu')
			to_main_menu()
	# "p" to pause the game, but not from the main menu
	elif Input.is_action_just_pressed('pause') and !menu.visible:
		pause_game()


func pause_game() -> void:
	pause_canvas_layer.visible = true
	get_tree().paused = true


func to_main_menu() -> void:
	unload_level()
	menu.visible = true
	background_image.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Reset focus to load level 1 button. This lets you
	# use arrow keys and enter to navigate the menus.
	# After completing a level, you might want to default
	# the next level to be in focus.
	$Menu/HBoxContainer/SceneOptions/LoadBalloons.grab_focus()


func retry_current_level() -> void:
	load_level(level_string)


func set_hud_label(text:String) -> void:
	$HUD/Demo.text = text


func unload_level() -> void:
	# Shut off all audio and visual effects
	AudioManager.stop_everything()
	VfxManager.stop_everything()
	# Free reference to the level after printing damage
	# data
	if(is_instance_valid(level_instance)):
		# Uncomment this to display damage data
		#level_instance.print_damage_data()
		level_instance.queue_free()
	level_instance = null
	# Queue free every child of main_3d
	for c:Node in main_3d.get_children():
		c.queue_free()


func load_level(level_name:String) -> void:
	unload_level()
	level_string = level_name # Used for retrying current level
	var level_path :String = "res://Levels/%s.tscn" % level_name
	
	# OLD WAY
	#var level_resource := load(level_path)
	# NEW WAY
	SceneLoader.load_scene(level_path)
	await SceneLoader.load_finished
	var level_resource :PackedScene = SceneLoader.get_loaded_scene()
	# Instantiate loaded level
	level_instance = level_resource.instantiate()
	# Display out level instructions on the loading screen.
	# This feels like spahgetti code.
	var load_screen:LoadingScreen = SceneLoader.get_load_screen()
	load_screen.level_description_label.text = level_instance.get_level_description()
	pause_game() # Pause to read level description
	# Attach level as child of main
	main_3d.add_child(level_instance)
	menu.visible = false
	hud.visible = true
	InputManager.im.refresh()


# Under Project Settings -> Display -> Window
# Set Mode to "Exclusive Fullscreen"
# Set Borderless on
func _on_toggle_fullscreen_pressed() -> void:
	fullscreen = !fullscreen
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_toggle_inverted_toggled(toggled_on: bool) -> void:
	InputManager.im.toggle_inverted(toggled_on)


func _on_toggle_controls_toggled(toggled_on: bool) -> void:
	InputManager.im.toggle_mouse_and_keyboard(toggled_on)
	if toggled_on:
		$Menu/HBoxContainer/MouseKeyboardControls.visible = true
		$Menu/HBoxContainer/ControllerControls.visible = false
	else:
		$Menu/HBoxContainer/MouseKeyboardControls.visible = false
		$Menu/HBoxContainer/ControllerControls.visible = true


func add_to_scene(n:Node) -> void:
	main_3d.add_child(n)


func cache_vfx() -> void:
	# Mute so the visual effects don't make noise
	mute_master()
	
	# Create the vfx caching scene
	var level_path :String = 'res://vfx/vfx_cacher/vfx_cacher.tscn'
	var skip_loading_screen:bool = true
	SceneLoader.load_scene(level_path, skip_loading_screen)
	await SceneLoader.load_finished
	var level_resource :PackedScene = SceneLoader.get_loaded_scene()
	level_instance = level_resource.instantiate()
	main_3d.add_child(level_instance)
	hud.visible = false
	# Display progress on loading screen
	level_instance.caching_progress.connect(loading_screen._on_progress_changed)
	# Wait on caching to complete
	await level_instance.caching_completed
	
	# Restore audio
	restore_master()
	
	unload_level()
	# Load in a new, for-fun, background level behind
	# the main menu
	level_path = 'res://Levels/Level04CapitalShipBattle/level04.tscn'
	SceneLoader.load_scene(level_path, skip_loading_screen)
	await SceneLoader.load_finished
	level_resource = SceneLoader.get_loaded_scene()
	level_instance = level_resource.instantiate()
	# This level has two modes: playable and not
	# "playable" is for when there is a player-controlled ship
	# in the scene and not playable is for this background.
	# This needs set before adding scene to the tree so that
	# _ready sets up the scene properly.
	level_instance.playable = false
	
	main_3d.add_child(level_instance)
	hud.visible = false
	background_image.visible = false
	
	menu.visible = true
	loading_screen.queue_free()


# Mute the master bus. -80 db is effectively silence
func mute_master() -> void:
	AudioServer.set_bus_volume_db(
		AudioServer.get_bus_index("Master"),
		-80.0
	)


# Gradually restore master volume.
# -80 db is effectively silence.
# This assumes that 0.0 is the master bus's default volume.
func restore_master(duration:float=1.0) -> void:
	var master_index:int = AudioServer.get_bus_index("Master")
	var tween:Tween = create_tween()
	tween.tween_method(
		func(volume:float) -> void:
			AudioServer.set_bus_volume_db(master_index, volume),
		-80.0,
		0.0,
		duration
	)
