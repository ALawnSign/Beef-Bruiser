extends CanvasLayer

@export var level_interval: float = 15.0
var level: int = 1
var elapsed: float = 0.0
var choices: Array[Dictionary] = []
var choosing: bool = false
var player: Player
var holder: Node2D
var shotgun: Weapon
var spawner: Node2D
var health_label: Label
var weapon_label: Label
var ammo_label: Label
var level_label: Label
var choice_overlay: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent().get_node("Player") as Player
	holder = player.get_node("WeaponHolder")
	shotgun = holder.get_node("Shotgun") as Weapon
	spawner = get_parent().get_node("EnemySpawner")
	_build_hud()
	player.health_changed.connect(_on_health_changed)
	holder.weapon_changed.connect(_on_weapon_changed)
	shotgun.ammo.ammo_changed.connect(_on_ammo_changed)
	shotgun.ammo.reload_started.connect(_refresh_ammo)
	shotgun.ammo.reload_finished.connect(_refresh_ammo)
	_on_health_changed(player.health, player.max_health)
	_on_weapon_changed(holder.current)
	_refresh_ammo()
	_update_level_label()


func _process(delta: float) -> void:
	if get_parent().game_over or player.is_dead:
		if is_instance_valid(choice_overlay):
			choice_overlay.hide()
		return
	if get_tree().paused:
		return
	elapsed += delta
	if elapsed >= level_interval:
		begin_level_up()
	_update_level_label()


func _build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	health_label = _hud_label(row)
	weapon_label = _hud_label(row)
	ammo_label = _hud_label(row)
	level_label = _hud_label(row)


func _hud_label(row: HBoxContainer) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 24)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return label


func _on_health_changed(current: int, maximum: int) -> void:
	health_label.text = "Health: %d / %d" % [current, maximum]


func _on_weapon_changed(weapon: Weapon) -> void:
	weapon_label.text = "Weapon: %s" % weapon.weapon_name if weapon != null else "Weapon: None"


func _on_ammo_changed(_current: int, _maximum: int) -> void:
	_refresh_ammo()


func _refresh_ammo() -> void:
	ammo_label.text = "Shotgun: %d / %d%s" % [shotgun.ammo.ammo, shotgun.ammo.max_ammo,
		" (reloading)" if shotgun.ammo.is_reloading else ""]


func _update_level_label() -> void:
	level_label.text = "Level %d | Next: %ds" % [level, ceili(maxf(level_interval - elapsed, 0.0))]


func begin_level_up() -> void:
	if choosing or get_parent().game_over or player.is_dead:
		return
	level += 1
	elapsed = 0.0
	choosing = true
	choices = roll_choices()
	get_tree().paused = true
	_update_level_label()
	_show_choices()


func roll_choices() -> Array[Dictionary]:
	var categories: Array[String] = ["Sword", "Shotgun", "Flail", "Health"]
	categories.shuffle()
	var result: Array[Dictionary] = []
	for category in categories.slice(0, 3):
		var kind := "health"
		var description := "+2 maximum health and heal 2"
		if category != "Health":
			var kinds: Array[String] = ["damage", "cooldown"]
			if category == "Shotgun":
				kinds.append("ammo")
			kind = kinds.pick_random()
			match kind:
				"damage": description = "+1 damage"
				"cooldown": description = "20% shorter attack cooldown"
				"ammo": description = "+2 shell capacity and gain 2 shells"
		result.append({"category": category, "kind": kind, "description": description})
	return result


func _show_choices() -> void:
	choice_overlay = Control.new()
	choice_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(choice_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.07, 0.95)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_overlay.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)
	var title := Label.new()
	title.text = "Level %d — Choose an upgrade" % level
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	column.add_child(title)
	for i in choices.size():
		var button := Button.new()
		button.text = "%s: %s" % [choices[i].category, choices[i].description]
		button.custom_minimum_size = Vector2(680, 72)
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(select_upgrade.bind(i))
		column.add_child(button)
		if i == 0:
			button.grab_focus()


func select_upgrade(index: int) -> void:
	if not choosing or index < 0 or index >= choices.size() or get_parent().game_over or player.is_dead:
		return
	apply_upgrade(choices[index])
	spawner.increase_spawn_rate()
	choosing = false
	choices.clear()
	choice_overlay.hide()
	choice_overlay.queue_free()
	get_tree().paused = false


func apply_upgrade(upgrade: Dictionary) -> void:
	if upgrade.category == "Health":
		player.max_health += 2
		player.heal(2)
		return
	var weapon := holder.get_node(NodePath(upgrade.category)) as Weapon
	match upgrade.kind:
		"damage":
			weapon.damage += 1
		"cooldown":
			weapon.cooldown = maxf(weapon.cooldown * 0.8, 0.1)
			weapon.cooldown_timer = minf(weapon.cooldown_timer, weapon.cooldown)
		"ammo":
			weapon.ammo.max_ammo += 2
			weapon.ammo.add_ammo(2)
