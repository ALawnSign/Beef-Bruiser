extends Node2D

const MENU_SCRIPT = preload("res://menu.gd")

# Multiplies the size of the whole map (text, walls and spawn point together).
@export var tile_scale: float = 0.75
@export var enemy_spawn_cell: Vector2i = Vector2i(30, 27)

# Spawn point inside the arena, given as a grid cell (column, row)
@export var spawn_cell: Vector2i = Vector2i(10, 27)

const CELL_W = 9
const CELL_H = 26

var arena = []

var arena_rows = 55
var arena_cols = 67
var door_open = false

var maze = []

var maze_rows = 55
var maze_cols = 217
var exit_list = []
var exit_numbers = [1 ,2, 3]
var clue_number = 0

#Game over message
var game_over =  false

#Amp size of one tile
var tile_width = CELL_W * tile_scale
var tile_height = CELL_H * tile_scale

var map_x = 400
var map_y = 250

#map pictures
var wall_image = preload("res://art/Map/wall.png")
var floor_image = preload("res://art/Map/floor.png")
var trap_image = preload("res://art/Map/trap.png")
var chest_image = preload("res://art/Map/chest.png")
var banner_images = [preload("res://art/Map/banner_red.png"), preload("res://art/Map/banner_blue.png"), preload("res://art/Map/banner_green.png")]

#draw each chest and trap
var chest_spots = []
var trap_spots = []
var trap_plates = []

# ============================================================
# MAP 
# ============================================================
#run all fucnctions
func _ready() -> void:
	create_arena()
	create_maze()
	center_map()
	show_map()
	walls()
	spawn_player()
	position_enemy()
	door_timer()
	make_exit()
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.died.connect(_on_player_died)

#makes the arena 
func create_arena():
	for row in range(arena_rows):
		var new_row = []
		
		for col in range(arena_cols):
			#if top or bot row then it is a wall
			if row == 0 or row == arena_rows - 1:
				new_row.append(1)
				
			#if left side, make a wall 
			elif col == 0:
				new_row.append(1)
			
			#if right side, make a wall
			elif col == arena_cols - 1:
				#door
				if row >= 25 and row <= 29:
					new_row.append(2)
				#rest of the right side is the wall
				else:
					new_row.append(1)
			else:
				
				#everything inside is floor 
				new_row.append(0)
				
		arena.append(new_row)

#makes the maze 
func create_maze():
	#fill the whole maze with walls
	for row in range(maze_rows):
		var new_row = []
		
		for col in range(maze_cols):
			new_row.append(1)
			
		maze.append(new_row)

	#entrance that lines up with the arena door
	open_door(0, 25, 10, 5)

	#make even rooms inside the maze (8 across, 6 down)
	for room_row in range(6):
		for room_col in range(8):
			open_door(1 + room_col * 27, 1 + room_row * 9, 26, 8)

	#make random paths between rooms
	make_paths()

	#the 3 exits [col, row, width, height]
	var exits = [
		[216, 2, 1, 5],
		[216, 47, 1, 5],
		[113, 54, 15, 1]
	]
	
	#pick one exit to be the real one
	var real_exit_idx = randi() % exits.size()

	#mark each exit, 3 = real, 4 = fake
	for i in range(exits.size()):
		var value = 4
		
		if i == real_exit_idx:
			value = 3

		var e = exits[i]
		
		#cut the exit into the wall
		for row in range(e[1], e[1] + e[3]):
			for col in range(e[0], e[0] + e[2]):
				maze[row][col] = value

	#mix up 1, 2, 3 so each exit gets a random number
	exit_numbers.shuffle()
	#save the real exit's number for the door
	clue_number = exit_numbers[real_exit_idx]
	#save the exits so show_map can draw them
	exit_list = exits

	#random chests and traps
	place_random(5, 6)
	place_random(6, 20)

#turns sides of ech box into open paths/open doors
func open_door(col: int, row: int, width: int, height: int):
	#go down the rows of the box 
	for current_row in range(row, row + height):
		
		#go across the col of the box
		for current_col in range(col, col + width):
			
			#make it a path
			maze[current_row][current_col] = 0

#goes through every room and makes a path to the right or down
func make_paths():
	#go through all rooms in the map 
	for room_row in range(6):
		for room_col in range(8):
			#find where this room starts on the map 
			var col = 1 + room_col * 27
			var row = 1 + room_row * 9
			
			#bottom right room, nowhere to go, do nothing
			if room_col == 7 and room_row == 5:
				pass
				
			#far right column, can only open a door down
			elif room_col == 7:
				open_door(col + randi() % 12, row + 8, 15, 1)
				
			#bottom row, can only open a door right
			elif room_row == 5:
				open_door(col + 26, row + randi() % 4, 1, 5)
				
			#random goes to the right
			elif randi() % 2 == 0:
				open_door(col + 26, row + randi() % 4, 1, 5)
				
			#random goes down 
			else:
				open_door(col + randi() % 12, row + 8, 15, 1)

#centers the map on the screen
func center_map():
	#takes the size of the game window 
	var screen_size = get_viewport_rect().size

	#hwo wiude the whole map is arena and maze included 
	var map_width = (arena_cols + maze_cols) * CELL_W * tile_scale
	
	#how tall the map is 
	var map_height = max(arena_rows, maze_rows) * CELL_H * tile_scale

	#split the leftover pspace in half so the map is in the middle
	map_x = (screen_size.x - map_width) / 2
	map_y = (screen_size.y - map_height) / 2

#walls you casnt walk through 
func walls():
	#go through the arena
	for row in range(arena_rows):
		#walls, and the door if its closed 
		for col in range(arena_cols):
			if arena[row][col] == 1 or arena[row][col] == 2 and not door_open:
				make_wall(4.5 + col * CELL_W, row)
				
	#go throught the maze 
	for row in range(maze_rows):
		#only the walls 
		for col in range(maze_cols):
			if maze[row][col] == 1:
				#move it past the arena so the wall lands in the maze
				make_wall(4.5 + arena_cols * CELL_W + col * CELL_W, row)

#waits a set time to open door just change the time 
func door_timer():
	await get_tree().create_timer(200, false).timeout

	door_open = true
	
	#delete all walls 
	for child in get_children():
		if child is StaticBody2D:
			child.queue_free()
	
	#put the walls back without the door 
	walls()
	
	#delete all old map pictures 
	$MapLabel.free()
	#draw the map again with the door open and the bannere clue 
	show_map()

#dras the actual map with the images 
func show_map():
	var map_label = Node2D.new()
	map_label.name = "MapLabel"
	add_child(map_label)

	#draw the arena 
	for row in range(arena_rows):
		for col in range(arena_cols):
			
			#walls
			if arena[row][col] == 1:
				make_image(map_label, col, row, wall_image)
			
			#door while it's closed 
			elif arena[row][col] == 2 and not door_open:
				make_image(map_label, col, row, wall_image)
			
			#floor
			else:
				make_image(map_label, col, row, floor_image)

	#when door opens, mark a banner above the door 
	if door_open:
		make_image(map_label, arena_cols - 1, 24, banner_images[clue_number - 1])

	#draw the mze 
	for row in range(maze_rows):
		for col in range(maze_cols):
			
			#walls 
			if maze[row][col] == 1:
				make_image(map_label, arena_cols + col, row, wall_image)
				
			#floor
			else:
				make_image(map_label, arena_cols + col, row, floor_image)
			
	#draw the chest 
	for spot in chest_spots:
		make_big_image(map_label, arena_cols + spot[0], spot[1], chest_image, 6, 2)
		
	#draw the traps 
	for spot in trap_spots:
		make_big_image(map_label, arena_cols + spot[0], spot[1], trap_image, 6, 2)

	#put a banner to each exit 
	for i in range(exit_list.size()):
		#get the currect exit 
		var e = exit_list[i]
		#get the banner color for this exits number 
		var banner = banner_images[exit_numbers[i] - 1]

		#right wall exit, banner on the wall above it
		if e[2] == 1:
			make_image(map_label, arena_cols + e[0], e[1] - 1, banner)

		#bottom wall exit, banner on the wall to its left
		else:
			make_image(map_label, arena_cols + e[0] - 1, e[1], banner)

#draws one picture on one tile
func make_image(holder, col, row, image):
	var sprite = Sprite2D.new()
	sprite.texture = image
	
	#keep the pixel art sharp 
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	#place it from its top-left corner, same as the other tiles
	sprite.centered = false

	#stretch the 16x16 picture to fit one tile
	sprite.scale = Vector2(tile_width / 16, tile_height / 16)

	#put it on the right tile
	sprite.position = Vector2(map_x + col * tile_width, map_y + row * tile_height)

	#put it in the box with the rest of the map pictures
	holder.add_child(sprite)

#draws one picture stretched over a block of tiles
func make_big_image(holder, col, row, image, tiles_wide, tiles_tall):
	var sprite = Sprite2D.new()
	sprite.texture = image
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	
	#stretch it over more tiles(6 wide and 2 tall for chest and traps)
	sprite.scale = Vector2(tile_width * tiles_wide / 16, tile_height * tiles_tall / 16)
	sprite.position = Vector2(map_x + col * tile_width, map_y + row * tile_height)
	holder.add_child(sprite)
	
#puts chests or traps in random spots inside the rooms
func place_random(value, amount):
	for i in range(amount):
		#pick a random room
		var room_col = randi() % 8
		var room_row = randi() % 6

		#pick a random spot inside that room 
		var col = 1 + room_col * 27 + randi() % 21
		var row = 1 + room_row * 9 + randi() % 7

		#mark all the tiles so the plates cover the whole thing
		for r in range(row, row + 2):
			for c in range(col, col + 6):
				maze[r][c] = value

		#remember where to draw the picture
		if value == 5:
			chest_spots.append([col, row])
			
		if value == 6:
			trap_spots.append([col, row])

#share the restart/exit menu across death, traps, and maze outcomes.
func show_message(text: String) -> void:
	#put a layer that stays on top of the screen
	var layer := CanvasLayer.new()
	layer.layer = 100
	
	#keep layer even when game is paused 
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	
	#make the menu 
	var menu = MENU_SCRIPT.new()
	menu.start_menu = false
	menu.heading = text
	layer.add_child(menu)
	
	#freeze the game
	get_tree().paused = true

#when player dies
func _on_player_died() -> void:
	#if game already ended do noithing
	if game_over:
		return
		
	#end the game
	game_over = true
	show_message("You Died")

#when the player walks into the real exit
func real_exit(body):
	#only the player and only if the game is not over 
	if body.is_in_group("player") and game_over == false:
		game_over = true
		show_message("Congratulations You Have Survived")

#when the player walks into ta fake exit
func fake_exit(body):
	#only the player and only if the game is not over 
	if body.is_in_group("player") and game_over == false:
		game_over = true
		show_message("You have been Cowed!!")

#runs every frame and checks traps 
func _physics_process(_delta: float) -> void:
	if game_over:
		return
		
	#go through every trap
	for plate in trap_plates:
		#check if anything is standing over it 
		for body in plate.get_overlapping_bodies():
			trap_hit(body)

#when something is on a trap 
func trap_hit(body):
	#if its not the player or the game is over do nothing
	if not body.is_in_group("player") or game_over == true:
		return
		
	#if the player is dashiong they are also safe 
	if body.get("is_dashing") == true:
		return
		
	#end the game 
	game_over = true
	show_message("You have stepped in cow min")

#makes the invisinble plates for the exit and traps
func make_exit(): 
	for row in range(maze_rows):
		for col in range(maze_cols):
			
			#onlyo real exits, fake exits and traps
			if maze[row][col] == 3 or maze[row][col] == 4 or maze[row][col] == 6:
				
				#make thbe plate and its shape 
				var plate = Area2D.new()
				var shape = CollisionShape2D.new()
				var box = RectangleShape2D.new()
				
				#make it one tile big 
				box.size = Vector2(tile_width, tile_height)
				shape.shape = box
				plate.add_child(shape)
				
				#find where the tile is on the screen
				var x = map_x + (arena_cols + col) * tile_width
				var y = map_y + row * tile_height
				
				#move it to the middle fo the tile
				x = x + tile_width / 2
				y = y + tile_height / 2 
				
				plate.position = Vector2(x, y)
				
				#real exit 
				if maze[row][col] == 3: 
					plate.body_entered.connect(real_exit)
				
				#fake exit
				if maze[row][col] == 4:
					plate.body_entered.connect(fake_exit)
				
				#trap
				if maze[row][col] == 6:
					trap_plates.append(plate)
				
				add_child(plate)
				
# ============================================================
# CHARACTER
# ============================================================

func get_spawn_position() -> Vector2:
	return Vector2(
		map_x + (spawn_cell.x + 0.5) * CELL_W * tile_scale,
		map_y + (spawn_cell.y + 0.5) * CELL_H * tile_scale
	)

# Moves the Player to the spawn point.
# Works whether Player is a child of Map or next to Map in the same scene.
func spawn_player():
	var player = get_node_or_null("Player")

	if player == null and get_parent() != null:
		player = get_parent().get_node_or_null("Player")

	if player != null:
		player.global_position = to_global(get_spawn_position())

func make_wall(x_offset: float, row: int):
	var wall = StaticBody2D.new()
	var collision = CollisionShape2D.new()
	var box = RectangleShape2D.new()

	box.size = Vector2(CELL_W, CELL_H) * tile_scale
	collision.shape = box

	wall.position = Vector2(
		map_x + x_offset * tile_scale,
		map_y + (row * CELL_H + CELL_H / 2.0) * tile_scale
	)

	wall.add_child(collision)
	add_child(wall)
	
	


# ============================================================
# ENEMY
# ============================================================

func position_enemy() -> void:
	var enemy := get_node_or_null("Enemy") as Node2D

	if enemy == null:
		return

	var spawn_position := Vector2(
		map_x + (enemy_spawn_cell.x + 0.5) * CELL_W * tile_scale,
		map_y + (enemy_spawn_cell.y + 0.5) * CELL_H * tile_scale
	)

	enemy.global_position = to_global(spawn_position)
