class_name CombatChecks
extends SceneTree
## Проверка боёвки и режимов на реальных физических кадрах при --fixed-fps 60.

var _game: Node
var _player: Node2D
var _errors: int = 0
var _count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	_count += 1
	if ok:
		print("OK ", message)
	else:
		push_error(message)
		_errors += 1


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame


func _menu(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(2)


func _level() -> void:
	seed(43)
	change_scene_to_file("res://scenes/level/level.tscn")
	await scene_changed
	_player = current_scene.get_node("Street/World/Player")
	await _wait(3)


func _foe(kind: String, offset: Vector2) -> Node2D:
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as Node2D
	enemy.set("data", load("res://data/enemies/%s.tres" % kind))
	enemy.set("facing", -1)
	current_scene.get_node("Street").call("spawn_actor", enemy, _player.position + offset)
	# Откладываем решение ИИ. Хитбоксы, реакции и отбрасывание остаются включены.
	enemy.set("_decision_timer", 10.0)
	return enemy


func _series(kind: String, offset: Vector2, damage: int) -> void:
	await _level()
	var enemy := _foe(kind, offset)
	var hp: int = enemy.get("health")
	var start: Vector2 = _player.position
	var advance: float = 0.0
	for i in 66:
		var before: float = _player.position.x
		if i % 6 == 0:
			Input.action_press("attack")
		else:
			Input.action_release("attack")
		await process_frame
		# Отталкивание щитом может полностью компенсировать шаг в итоговой позиции.
		advance += maxf(0, _player.position.x - before)
	Input.action_release("attack")
	_expect(hp - enemy.get("health") == damage, "%s %s, урон серии %d" % [kind, offset, damage])
	if damage == 0:
		_expect(start == _player.position, "Промах не двигает героиню")
	elif offset.x > 80:
		var budget: float = 0.0
		for attack: Resource in _player.get("combo"):
			budget += attack.get("combo_step")
		_expect(advance > 0 and advance <= budget + 0.01 and _player.position.y == start.y, "Шаг в пределах серии без смены линии")


func _cancel_windows() -> void:
	await _level()
	_foe("patrol", Vector2(95, 0))
	var origin := _player.position
	await _tap(&"attack")
	await _wait(4)
	Input.action_press("move_left")
	await _tap(&"attack")
	await _wait(5)
	Input.action_release("move_left")
	_expect(_player.call("get_state_name").begins_with("ATTACK cross"), "Буфер сохраняет нажатие во время хитстопа")
	_expect(_player.position == origin and _player.get("facing") == -1, "При развороте нет шага к цели за спиной")
	await _wait(5)
	await _tap(&"special")
	_expect(_player.call("get_state_name").begins_with("ATTACK"), "Промах требует восстановления")
	await _level()
	_foe("patrol", Vector2(95, 0))
	await _tap(&"attack")
	await _wait(11)
	await _tap(&"special")
	_expect(_player.call("get_state_name") == "DODGE", "После попадания можно уйти во время восстановления")


func _pickup() -> void:
	await _level()
	var pickup := (load("res://scenes/props/pickup.tscn") as PackedScene).instantiate() as Node2D
	pickup.set("data", load("res://data/pickups/cash.tres"))
	pickup.position = _player.position
	_player.get_parent().add_child(pickup)
	var enemy := _foe("patrol", Vector2(74, 0))
	var score: int = _game.get("score")
	await _tap(&"attack")
	_expect(_player.call("get_state_name").begins_with("ATTACK") and pickup.call("is_available"), "Удар имеет приоритет над деньгами")
	enemy.queue_free()
	await _wait(45)
	await _tap(&"attack")
	_expect(_game.get("score") == score + 500, "После боя можно забрать деньги")
	await _wait(30)
	Input.action_press("jump")
	await _tap(&"attack")
	Input.action_release("jump")
	await _wait(3)
	_expect(_player.call("get_state_name").begins_with("JUMP_ATTACK"), "Одновременное нажатие прыжка и атаки")


func _dodge() -> void:
	await _level()
	var origin: Vector2 = _player.position
	var hit := load("res://data/attacks/bike/jab_1.tres")
	await _tap(&"special")
	_player.call("take_stage_hit", hit, origin.x + 10)
	_expect(_player.get("health") == 100 and not _player.call("can_be_hit"), "Уход с линии защищает от урона")
	await _wait(12)
	_expect(_player.call("can_be_hit"), "Конец уклонения уязвим")
	await _wait(6)
	var end: Vector2 = _player.position
	_expect(absf(end.y - origin.y) > 80 and end.x == origin.x, "Уход без направления меняет линию")
	await _tap(&"special")
	_expect(_player.position == end and _player.call("get_state_name") == "IDLE", "Повтор ограничен откатом")
	await _menu(&"pause")
	var timer: float = _player.get("_dodge_left")
	await _wait(35)
	_expect(paused and is_equal_approx(timer, _player.get("_dodge_left")), "Пауза останавливает откат")
	await _menu(&"pause")
	await _wait(140)
	_player.call("take_stage_hit", hit, origin.x)
	_player.call("take_stage_hit", hit, origin.x)
	_expect(_player.get("health") == 95, "Два удара в одном такте не суммируются")
	Input.action_press("move_right")
	await _tap(&"special")
	Input.action_release("move_right")
	await _wait(5)
	_expect(_player.call("get_state_name") == "DODGE" and _player.position.x > origin.x, "Выход из лёгкого оглушения после хитстопа")
	await _wait(145)
	_player.call("take_stage_hit", load("res://data/attacks/hazards/cargo.tres"), origin.x)
	await _tap(&"special")
	await _wait(8)
	_expect(_player.call("get_display_state") == "KNOCKDOWN", "Уклонение не отменяет падение")
	await _level()
	_player.position.x = 52
	Input.action_press("move_left")
	await _tap(&"special")
	Input.action_release("move_left")
	await _wait(20)
	_expect(is_equal_approx(_player.position.x, _player.get("walk_bounds").position.x), "Уклонение не выводит за границу экрана")


func _difficulty() -> void:
	for index in [0, 2, 1]:
		_game.call("show_title")
		await scene_changed
		for i in 3:
			await _menu(&"move_down")
		await _menu(&"ui_accept")
		var current: int = current_scene.get("_chosen")
		for i in absi(index - current):
			await _menu(&"move_down" if index > current else &"move_up")
		await _menu(&"ui_accept")
		for i in 3:
			await _menu(&"move_up")
		await _menu(&"ui_accept")
		await _wait(5)
		_player = current_scene.get_node("Street/World/Player")
		var title: String = ["STORY", "ARCADE", "EXPERT"][index]
		var director := current_scene.get_node("AttackDirector")
		_expect(_game.get("difficulty").get("title") == title and _game.get("lives") == [4, 3, 2][index], title + " — выбор и жизни")
		_expect(director.get("max_attackers") == [1, 2, 2][index], title + " — лимит атакующих")
		_expect(director.call("try_start_strike") and not director.call("try_start_strike"), title + " — интервал между замахами")
		_player.call("take_stage_hit", load("res://data/attacks/hazards/cargo.tres"), 0.0)
		_expect(_player.get("health") == [89, 84, 81][index], title + " — урон окружения")
		_game.call("start_run")
		await scene_changed
		_player = current_scene.get_node("Street/World/Player")
		var enemy := _foe("bike", Vector2(80, 0))
		_player.call("take_hit", load("res://data/attacks/bike/jab_1.tres"), enemy)
		_expect(_player.get("health") == [96, 95, 94][index] and _game.get("lives") == [4, 3, 2][index], title + " — повтор и урон врага")


func _run() -> void:
	_game = root.get_node("Game")
	for kind: String in ["patrol", "bike", "riot"]:
		for x: int in [70, 90, 105]:
			await _series(kind, Vector2(x, 0), 16 if kind == "riot" else 40)
	await _series("patrol", Vector2(85, 33), 0)
	await _series("patrol", Vector2(150, 0), 0)
	await _cancel_windows()
	await _pickup()
	await _dodge()
	await _difficulty()
	print("Проверок: ", _count, ". Ошибок: ", _errors)
	quit(1 if _errors else 0)
