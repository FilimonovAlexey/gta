class_name CampaignChecks
extends SceneTree
## Автопроверка без бессмертия. Запускать с --fixed-fps 60 --script res://tools/check_campaign.gd.
## Для проверки опасностей фиксируем бойцов на заданных местах. Таймеры и урон настоящие.

var _game: Node
var _player: Node2D
var _challenge: Node2D
var _director: Node
var _center: Vector2
var _errors: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, note: String) -> void:
	if ok:
		print("OK ", note)
	else:
		_errors += 1
		push_error(note)


func _wait(count: int) -> void:
	for i in count:
		await process_frame


func _load_fight(level: int, index: int = 0) -> void:
	_game.set("level_index", level)
	change_scene_to_file("res://scenes/level/level.tscn")
	await scene_changed
	_player = current_scene.get_node("Street/World/Player")
	_director = current_scene.get_node("LevelDirector")
	_challenge = current_scene.get_node("Background/Challenge")
	var camera := current_scene.get_node("Camera") as Camera2D
	var data: Resource = current_scene.get("level_data")
	var segment: Resource = data.get("segments")[index]
	_center = Vector2(segment.get("lock_x"), data.call("depth_to_y", 0.5))
	_director.set("segment_index", index)
	camera.call("release", _center.x)
	camera.position.x = _center.x
	camera.force_update_scroll()
	_player.position = _center
	await _wait(3)
	if not segment.get("is_boss_arena"):
		_director.set_physics_process(false)
		for enemy in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)


func _alarm() -> void:
	await _load_fight(0, 1)
	var device: Node = _challenge.get("_alarm")
	var score: int = _game.get("score")
	var jab := load("res://data/attacks/player/jab.tres")
	for i in 2:
		device.call("take_hit", jab, _player)
		await _wait(8)
	_expect(_challenge.get("resolved") and _game.get("score") == score + 250, "Два удара отключают сигнализацию")
	await _wait(425)
	_expect(_director.call("count_alive_enemies") == 1, "После отключения нет подкрепления")
	await _load_fight(0, 1)
	await _wait(425)
	_expect(_challenge.get("resolved") and _director.call("count_alive_enemies") == 2, "Таймер вызывает патрульного")


func _light() -> void:
	await _load_fight(1)
	for i in 75:
		_player.position = _challenge.get("target")
		await process_frame
	_expect(_challenge.get("resolved") and _director.call("count_alive_enemies") == 2, "Прожектор вызывает велопатруль")
	await _load_fight(1)
	var score: int = _game.get("score")
	_player.position.x = _center.x + 590
	await _wait(425)
	_challenge.call("finish", 0)
	_expect(_game.get("score") == score + 300, "Награда за обход луча")


func _mud() -> void:
	await _load_fight(2)
	var ranger := get_first_node_in_group("enemies") as Node2D
	_director.set_physics_process(true)
	var spot: Vector2 = _challenge.call("_bog", 1)
	_player.position = spot
	ranger.position = spot
	await _wait(3)
	_expect(_player.get("terrain_speed") < 0.5 and ranger.get("terrain_speed") == 1.0, "Грязь замедляет героиню, рейнджер сохраняет скорость")
	_expect(_director.get("wave_index") == 0, "Второй рейнджер ждёт конца первой дуэли")
	_challenge.call("finish", 0)
	_expect(_player.get("terrain_speed") == 1.0, "После боя скорость восстановлена")


func _hazard(level: int) -> void:
	var title: String = "Машина" if level == 3 else "Кран"
	await _load_fight(level)
	var enemy := get_first_node_in_group("enemies") as Node2D
	enemy.position = _center
	var hp: int = enemy.get("health")
	var damage: int = _challenge.get("rules").get("attack").get("damage")
	await _wait(300)
	_expect(_player.get("health") == 100 - damage and enemy.get("health") == hp - damage, title + " наносит один удар обеим сторонам")
	await _load_fight(level)
	await _wait(126)
	_player.position.y += 89
	await _wait(174)
	_expect(_player.get("health") == 100, title + " промахивается после ухода с отметки")


func _arena_edge() -> void:
	await _load_fight(0, 4)
	var enemy := get_first_node_in_group("enemies") as Node2D
	_expect(enemy.position.x > _center.x + 640, "Правый вход за краем финальной арены")
	enemy.set_physics_process(true)
	await _wait(72)
	_expect(enemy.position.x < _center.x + 640 and not enemy.get("_entry_bounds").has_area(), "Возвращение в границы улицы")


func _double_ko() -> void:
	await _load_fight(4)
	_director.set_physics_process(true)
	await _wait(45)
	_player.set("health", 1)
	for enemy: Node2D in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.position = _center
		enemy.set("health", 1)
	await _wait(150)
	_expect(not _player.call("is_alive") and _director.call("count_alive_enemies") == 0 and
			_director.get("segment_index") == 0, "При обоюдном нокауте волна ждёт возрождения")
	await _wait(180)
	_expect(_player.call("is_alive") and _director.get("segment_index") == 1, "После возрождения путь открыт")
	_game.set("lives", 3)


func _press_accept() -> void:
	for down in [true, false]:
		var input := InputEventAction.new()
		input.action = &"ui_accept"
		input.pressed = down
		Input.parse_input_event(input)
		await _wait(3)


func _finale() -> void:
	await _load_fight(4, 4)
	var boss: Node2D = _director.get("boss")
	_expect(not _challenge.get("active") and _director.call("count_alive_enemies") == 1, "Дуэль без крана и подкреплений")
	await _wait(115)
	var attack: Resource = boss.get("current_attack")
	_expect(not paused and attack != null and attack.get("name") == "rush", "Дуэль начинается с рывка")
	_player.call("kill")
	await _wait(180)
	_expect(_player.call("is_alive") and _game.get("lives") == 2 and _director.get("boss") == boss, "Возрождение в том же бою")
	for airborne in [true, false]:
		await _load_fight(4, 4)
		boss = _director.get("boss")
		boss.set("health", 190)
		boss.position = _center + Vector2(100, 0)
		_player.set_physics_process(false)
		_player.set("height", 68.0 if airborne else 0.0)
		await _wait(114)
		_expect(boss.get("stage") == 2 and _player.get("health") == (100 if airborne else 79),
				"Ударная волна проходит под прыжком" if airborne else "Ударная волна сбивает на земле")
	boss.set("health", 90)
	# Смена фазы ждёт конца уже начатой атаки, включая хитстоп и восстановление.
	for frame in 90:
		if boss.get("stage") == 3:
			break
		await process_frame
	_expect(boss.get("stage") == 3, "Последняя фаза")
	var score: int = _game.get("score")
	boss.call("kill")
	await _wait(160)
	_expect(paused and current_scene.get_node("Menu").get("page") == 6 and _game.get("score") == score + 2500, "Победа, награда и концовка")
	await _press_accept()
	_expect(paused, "Защита от случайного пропуска концовки")
	await _wait(102)
	await _press_accept()
	_expect(not paused and _game.get("level_index") == 0 and _game.get("score") == 0 and _game.get("lives") == 3, "Повтор после победы с первого уровня")


func _run() -> void:
	_game = root.get_node("Game")
	await _alarm()
	await _light()
	await _mud()
	await _hazard(3)
	await _hazard(4)
	await _arena_edge()
	await _double_ko()
	await _finale()
	print("Ошибок: ", _errors)
	quit(1 if _errors else 0)
