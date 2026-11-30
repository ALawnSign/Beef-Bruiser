extends Node2D

@export var spawn_interval: float = 0.25
@export var enemy_scale: float = 0.15
@export var level_spawn_multiplier: float = 0.85
@export var minimum_spawn_interval: float = 0.25

const NORMAL_COW: PackedScene = preload("res://enemy.tscn")
const MINOTAUR: PackedScene = preload("res://minotaur.tscn")
const MOUND_COW: PackedScene = preload("res://mound_cow.tscn")

const SHOOTER_COW: PackedScene = preload("res://shooter_cow.tscn")

var spawn_timer: Timer
var spawned_count: int = 0

# Cells inside the starting arena.
var spawn_cells: Array[Vector2i] = [
	Vector2i(30, 27),
	Vector2i(45, 15),
	Vector2i(45, 40),
]


func _ready() -> void:
	spawn_timer = Timer.new()
	spawn_timer.wait_time = maxf(spawn_interval, 0.1)
	spawn_timer.timeout.connect(spawn_enemy)
	add_child(spawn_timer)
	spawn_timer.start()

func increase_spawn_rate() -> void:
	spawn_interval = maxf(spawn_interval * level_spawn_multiplier, minimum_spawn_interval)
	spawn_timer.wait_time = spawn_interval
	if not spawn_timer.is_stopped() and spawn_timer.time_left > spawn_interval:
		spawn_timer.start()


func spawn_enemy() -> void:
	var map = get_parent()
	var player := get_tree().get_first_node_in_group("player")
	
	if not is_instance_valid(player) or player.is_dead or map.game_over:
		spawn_timer.stop()
		return
	
	var cell: Vector2i = spawn_cells.pick_random()

	var spawn_position := Vector2(
		map.map_x + (cell.x + 0.5) * map.CELL_W * map.tile_scale,
		map.map_y + (cell.y + 0.5) * map.CELL_H * map.tile_scale
	)
	
	var selected_scene: PackedScene = NORMAL_COW
	var roll := randf()

	if roll < 0.1:	
		selected_scene = MOUND_COW
	elif roll < 0.3:
		selected_scene = MINOTAUR
	elif roll < 0.5:
		selected_scene = SHOOTER_COW

	var enemy := selected_scene.instantiate() as CharacterBody2D
	
	enemy.position = spawn_position
	var size_multiplier := 1.0
	if selected_scene == MOUND_COW:
		size_multiplier = 1.25
	elif selected_scene == NORMAL_COW:
		size_multiplier = 0.75
	enemy.scale = Vector2.ONE * enemy_scale * size_multiplier
	map.add_child(enemy)

	spawned_count += 1
	print("Spawned cow ", spawned_count)
