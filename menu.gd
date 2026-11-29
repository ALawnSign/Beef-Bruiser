extends Control

const GAME_SCENE := "res://test_map.tscn"

@export var start_menu: bool = true
@export var heading: String = "Beef Bruiser"
var transitioning: bool = false
var play_button: Button


func _ready() -> void:
	# Outcome menus must remain interactive while gameplay is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = Color(0.06, 0.07, 0.09, 1.0 if start_menu else 0.9)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)

	var title := Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	column.add_child(title)

	play_button = Button.new()
	play_button.text = "Start" if start_menu else "Restart"
	play_button.custom_minimum_size = Vector2(320, 64)
	play_button.add_theme_font_size_override("font_size", 28)
	play_button.pressed.connect(_on_play_pressed)
	column.add_child(play_button)

	if not start_menu:
		var exit_button := Button.new()
		exit_button.text = "Exit"
		exit_button.custom_minimum_size = Vector2(320, 64)
		exit_button.add_theme_font_size_override("font_size", 28)
		exit_button.pressed.connect(_on_exit_pressed)
		column.add_child(exit_button)

	play_button.grab_focus()


func _on_play_pressed() -> void:
	if transitioning:
		return
	transitioning = true
	play_button.disabled = true
	# Scene changes can originate from input/physics callbacks; defer the swap.
	_start_game.call_deferred()


func _start_game() -> void:
	var tree := get_tree()
	var was_paused := tree.paused
	tree.paused = false
	var error := tree.change_scene_to_file(GAME_SCENE)
	if error != OK:
		tree.paused = was_paused
		transitioning = false
		play_button.disabled = false
		push_error("Unable to start game: %s" % error_string(error))


func _on_exit_pressed() -> void:
	get_tree().quit()
