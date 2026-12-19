extends Level

@onready var enemy_team: TeamSetup = $RedTeam

var time_to_3_stars:float = 60.0
var time_to_2_stars:float = 90.0
var time_to_1_star:float = 120.0


# Override parent class function
func check_win_loss(dead_thing:Ship) -> void:
	# If there is no end screen, return.
	# There's nothing to do here.
	if !end_screen: return
	
	# Update elapsed time
	end_screen.time_label.text = 'Elapsed Time '+get_elapsed_time()
	
	# If the player died...
	if Ship.player == dead_thing:
		end_screen.defeat()
		# Prevent reactivation of end_screen.
		EventsBus.ship_died.disconnect(check_win_loss)
		return
	
	# If a friendly died, stop early
	if dead_thing.team != enemy_team.team: return
	# Otherwise an enemy died.
	
	# Stop early if more enemy capital ships remain.
	if enemy_team.any_capital_ships_remain(): return
	# Otherwise victory
	
	# Award stars / ship icons
	var awards:Array[bool] = [
		elapsed_time < time_to_1_star,
		elapsed_time < time_to_2_stars,
		elapsed_time < time_to_3_stars
	]
	end_screen.victory(awards)
	# Prevent reactivation of end_screen.
	EventsBus.ship_died.disconnect(check_win_loss)


# Override parent class function
func get_level_description() -> String:
	return 'Destroy carrier to win.\n'+\
	str(int(time_to_3_stars))+' seconds for 3 ships.\n'+\
	str(int(time_to_2_stars))+' seconds for 2 ships.\n'+\
	str(int(time_to_1_star))+' seconds for 1 ship.'
