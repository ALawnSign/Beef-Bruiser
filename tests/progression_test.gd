extends SceneTree

var ui: CanvasLayer

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for i in 4:
		await process_frame

func verify(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		quit(1)
		assert(condition, message)

func run() -> void:
	change_scene_to_file("res://test_map.tscn")
	await settle()
	ui = current_scene.get_node("GameUI")
	ui.set_process(false)
	var player := current_scene.get_node("Player") as Player
	var holder := player.get_node("WeaponHolder")
	var shotgun := holder.get_node("Shotgun") as Weapon
	var sword := holder.get_node("Sword") as Weapon
	var flail := holder.get_node("Flail") as Weapon
	var spawner := current_scene.get_node("EnemySpawner")
	verify(ui.level == 1, "Initial level")
	verify(ui.health_label.text == "Health: 5 / 5", "Initial health HUD")
	verify(ui.weapon_label.text == "Weapon: Sword", "Initial weapon HUD")
	verify(ui.ammo_label.text == "Shotgun: 4 / 4", "Initial ammo HUD")
	holder.equip(1)
	verify(ui.weapon_label.text == "Weapon: Shotgun", "Weapon switch signal")
	shotgun.ammo.use()
	verify(ui.ammo_label.text == "Shotgun: 3 / 4", "Shot ammo signal")
	shotgun.ammo.request_reload()
	verify("reloading" in ui.ammo_label.text, "Reload start HUD")
	shotgun.ammo.stop_reload()
	verify(not "reloading" in ui.ammo_label.text, "Reload stop HUD")
	player.take_damage(1)
	verify(ui.health_label.text == "Health: 4 / 5", "Damage signal")

	for i in 100:
		var rolled: Array = ui.roll_choices()
		var categories: Array = []
		verify(rolled.size() == 3, "Exactly three choices")
		for choice in rolled:
			verify(not choice.category in categories, "Distinct categories")
			categories.append(choice.category)

	ui.elapsed = 0.0
	ui._process(14.0)
	verify(ui.level == 1 and not paused, "No early level")
	ui._process(1.0)
	verify(ui.level == 2 and paused and ui.choosing, "15 seconds opens paused upgrade")
	verify(ui.choice_overlay.find_children("*", "Button", true, false).size() == 3, "Three visible buttons")
	ui._process(100.0)
	verify(ui.level == 2 and ui.elapsed == 0.0, "Choice time does not advance levels")
	var old_interval: float = spawner.spawn_interval
	ui.select_upgrade(0)
	verify(not paused and not ui.choosing, "Choice resumes game")
	verify(is_equal_approx(spawner.spawn_interval, old_interval * 0.85), "Spawn interval scales")
	ui.select_upgrade(0)
	verify(is_equal_approx(spawner.spawn_interval, old_interval * 0.85), "Duplicate selection ignored")

	for weapon in [sword, shotgun, flail]:
		var damage: int = weapon.damage
		var cooldown: float = weapon.cooldown
		ui.apply_upgrade({"category": weapon.weapon_name, "kind": "damage"})
		verify(weapon.damage == damage + 1, "Weapon damage upgrade")
		weapon.cooldown_timer = cooldown
		ui.apply_upgrade({"category": weapon.weapon_name, "kind": "cooldown"})
		verify(is_equal_approx(weapon.cooldown, cooldown * 0.8), "Weapon cooldown upgrade")
		verify(weapon.cooldown_timer <= weapon.cooldown, "Existing cooldown shortened")
	var max_ammo: int = shotgun.ammo.max_ammo
	var ammo: int = shotgun.ammo.ammo
	ui.apply_upgrade({"category": "Shotgun", "kind": "ammo"})
	verify(shotgun.ammo.max_ammo == max_ammo + 2 and shotgun.ammo.ammo == ammo + 2, "Capacity and ammo upgrade")
	var maximum: int = player.max_health
	var health: int = player.health
	ui.apply_upgrade({"category": "Health", "kind": "health"})
	verify(player.max_health == maximum + 2 and player.health == health + 2, "Health upgrade")
	verify(ui.health_label.text == "Health: %d / %d" % [player.health, player.max_health], "Health upgrade updates HUD")
	for i in 100:
		spawner.increase_spawn_rate()
	verify(is_equal_approx(spawner.spawn_interval, 0.25), "Spawn floor")
	current_scene.door_open = true
	var count: int = spawner.spawned_count
	spawner.spawn_enemy()
	verify(spawner.spawned_count == count + 1, "Spawns continue after door opens")

	ui.begin_level_up()
	current_scene.game_over = true
	ui.select_upgrade(0)
	verify(paused, "Upgrade cannot resume a finished game")
	current_scene.game_over = false
	ui.select_upgrade(0)
	player.invincible_timer = 0.0
	player.take_damage(999)
	verify(paused and current_scene.game_over, "Death still pauses")
	var restart: Button = null
	for button in current_scene.find_children("*", "Button", true, false):
		if button.text == "Restart":
			restart = button
	verify(restart != null, "Death restart exists")
	restart.pressed.emit()
	await settle()
	ui = current_scene.get_node("GameUI")
	verify(ui.level == 1 and not paused, "Restart resets level")
	verify(current_scene.get_node("Player").max_health == 5, "Restart resets buffs")
	verify(is_equal_approx(current_scene.get_node("EnemySpawner").spawn_interval, 2.0), "Restart resets difficulty")
	print("PASS: HUD signals, 15s progression, three distinct choices, pause guards, all buffs, spawn scaling/floor, open-door spawning, death and restart reset.")
	quit()
