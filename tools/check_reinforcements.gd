class_name ReinforcementChecks
extends ExpansionChecks
## Тот же стенд с реальными Input и Area2D, что и в check_expansion.gd.
## --headless --fixed-fps 60 --script res://tools/check_reinforcements.gd

var _outs: int


func _run() -> void:
	if OS.get_cmdline_user_args().has("--autoplay"):
		push_error("Запускайте тест ввода без --autoplay")
		quit(1)
		return
	seed(43)
	_game = root.get_node("Game")
	root.get_node("Events").connect("hit_landed", _hit)
	root.get_node("Events").connect("ring_out", _on_out)
	await _techniques()
	await _grip()
	await _arena()
	await _scenery()
	await _specialists()
	await _signatures()
	print("Проверок: %d. Ошибок: %d" % [_count, _errors])
	quit(1 if _errors else 0)


func _on_out() -> void:
	_outs += 1


func _techniques() -> void:
	await _level()
	var unit := _foe(84)
	unit.call("_set_state", 3)
	await _wait(17)
	await _press(&"parry", 9)
	_expect(_player.get("health") == 100 and _player.get("counter_left") > 0, "Лобовой удар парирован в активном окне")
	_expect(_game.get("energy") == 24, "Парирование даёт 24 единицы энергии")
	await _press(&"attack", 21)
	_expect(_hits == ["riposte"] and unit.get("health") == 42, "Ответный удар после парирования")
	_expect(_game.get("energy") == 30 and _player.get("counter_left") == 0, "Окно контратаки потрачено один раз")
	await _level()
	unit = _foe(-75)
	unit.set("facing", 1)
	unit.call("_set_state", 3)
	await _wait(17)
	await _press(&"parry", 10)
	_expect(_player.get("health") < 100 and _game.get("energy") == 30, "Удар со спины не парируется")
	await _level()
	unit = _foe(75)
	unit.call("_set_state", 3)
	await _press(&"parry", 29)
	_expect(_player.get("health") < 100, "Слишком ранняя защита оставляет открытой")
	await _level()
	_foe(75)
	await _press(&"jump", 3)
	await _press(&"power", 9)
	await _press(&"attack", 22)
	_expect(_hits == ["rising", "jump_kick"], "Два последовательных удара K U J за прыжок")
	await _level()
	_foe(75)
	_foe(-88)
	await _press(&"jump", 3)
	await _press(&"power", 9)
	await _press(&"power", 31)
	_expect(_hits == ["rising", "drop", "drop"] and _player.get("height") == 0, "K U U заканчивается ударом о землю с поражением двух целей")
	await _level()
	await _press(&"jump", 2)
	await _press(&"power", 11)
	_foe(75)
	await _press(&"attack", 26)
	_expect(_hits.is_empty(), "Промах в воздухе прерывает комбинацию")
	await _level()
	_game.set("energy", 99)
	await _press(&"super_move")
	_expect(_game.get("energy") == 99 and _player.get("current_attack") == null, "Неполная шкала не расходуется")
	_foe(75)
	await _press(&"attack", 28)
	_expect(_game.get("energy") == 100, "Заряд ограничен полной шкалой")
	await _level()
	var front := _foe(117, 0, "riot")
	var back := _foe(-109, 0)
	var far := _foe(210, 99)
	await _press(&"super_move", 22)
	_expect(_game.get("energy") == 0 and _hits.count("nova") == 2, "Энергия сохраняется между главами, Nova тратит её целиком")
	_expect(front.get("health") == front.get("stats").get("max_health") - 55 and back.get("health") == 15,
			"Nova достаёт за щитом и за спиной")
	_expect(far.get("health") == 70, "За границей эллипса Nova урона нет")


func _grip() -> void:
	await _level()
	var unit := _foe(51)
	Input.action_press("power")
	await _wait(15)
	_expect(unit.get("_held") and not unit.call("can_be_hit") and not unit.call("has_attack_token"), "Удержание U обездвиживает и снимает очередь атак")
	Input.action_press("move_left")
	await _wait(3)
	Input.action_release("move_left")
	_expect(unit.position.x < _player.position.x, "Разворот в захвате")
	Input.action_release("power")
	await _wait(21)
	_expect(_hits == ["throw"] and unit.position.x < _player.position.x - 78, "Бросок в выбранную сторону")
	await _level()
	unit = _foe(51)
	Input.action_press("power")
	await _wait(14)
	await _press(&"attack", 22)
	Input.action_release("power")
	_expect(_hits == ["knee"] and unit.get("health") == 40, "Вместо броска можно ударить коленом")
	await _level()
	unit = _foe(49)
	Input.action_press("power")
	await _wait(14)
	_player.call("take_stage_hit", load("res://data/attacks/patrol/baton.tres"), _player.position.x - 10)
	Input.action_release("power")
	_expect(unit.call("can_be_hit") and _player.get("_held") == null, "Полученный удар прерывает захват")
	await _level()
	unit = _foe(49)
	Input.action_press("power")
	await _wait(111)
	Input.action_release("power")
	_expect(unit.call("can_be_hit") and _hits.is_empty(), "Из долгого захвата враг вырывается")


func _arena() -> void:
	for locked in [false, true]:
		await _level()
		var cam := current_scene.get_node("Camera") as Camera2D
		cam.set_physics_process(false)
		cam.set("locked", locked)
		_player.position.x = cam.position.x + 492
		var unit := _foe(52)
		var score: int = _game.get("score")
		await _press(&"power", 56)
		if locked:
			_expect(_outs == 1 and not is_instance_valid(unit) and _game.get("score") == score + 100, "Выброс за край закрытой арены даёт очки ровно один раз")
		else:
			_expect(_outs == 0 and is_instance_valid(unit) and unit.call("is_alive"), "При свободной камере бросок не убивает за экраном")


func _prop(kind: String, offset: Vector2) -> Node2D:
	var prop := (load("res://scenes/props/breakable.tscn") as PackedScene).instantiate() as Node2D
	prop.set("data", load("res://data/props/%s.tres" % kind))
	current_scene.get_node("Street").call("spawn_actor", prop, _player.position + offset)
	return prop


func _scenery() -> void:
	await _level()
	var barrel := _prop("barrel", Vector2(82, 0))
	var linked := _prop("barrel", Vector2(239, 0))
	var unit := _foe(145)
	unit.set_physics_process(false)
	var jab := load("res://data/attacks/player/jab.tres")
	barrel.call("take_hit", jab, _player)
	_expect(barrel.get("durability") == 1, "Бочка выдерживает первый удар")
	barrel.call("take_hit", jab, _player)
	await _wait(33)
	_expect(_player.get("health") == 100 and unit.get("health") == 70, "Запал оставляет время на отход")
	paused = true
	await _wait(33)
	_expect(linked.call("is_alive"), "Пауза замораживает запал")
	paused = false
	await _wait(26)
	_expect(_player.get("health") == 68 and unit.get("health") == 38, "Взрыв бьёт обе стороны один раз")
	_expect(not linked.call("is_alive"), "Близкая бочка поджигается от взрыва")
	await _wait(63)
	_expect(not is_instance_valid(linked) and _player.get("health") == 68, "За пределами второго взрыва безопасно")
	await _level()
	var car := _prop("car", Vector2(145, 0))
	var energy: int = _game.get("energy")
	for i in 8:
		await _press(&"attack", 7)
	_expect(car.get("health") == 0 and car.get("_sprite").texture.resource_path.ends_with("wreck.webp"), "Четыре удара превращают купе в разбитый кузов")
	_expect(car.get_node("Hurtbox").collision_layer == 0 and not get_nodes_in_group("pickups").is_empty(), "Кузов пропускает удары и оставляет деньги")
	_expect(_game.get("energy") == energy, "Предметы не заряжают суперудар")
	await _level()
	var fence := _prop("fence", Vector2.ZERO)
	unit = _foe(63)
	unit.set_physics_process(false)
	await _wait(35)
	_expect(_player.get("health") == 100, "Перед разрядом есть предупреждение")
	await _wait(46)
	_expect(_player.get("health") == 89 and unit.get("health") == 59, "Разряд ограды задевает каждого один раз за цикл")
	fence.call("take_hit", load("res://data/attacks/player/collision.tres"), _player)
	await _wait(2)
	_expect(not is_instance_valid(fence), "Брошенный враг ломает ограду")


func _unit(kind: String, x: float) -> Node2D:
	var spawner := current_scene.get_node("EnemySpawner")
	var unit: Node2D = spawner.call("spawn", load("res://data/enemies/%s.tres" % kind), 1, 0.5)
	if kind != "marksman":
		unit.position = _player.position + Vector2(x, 0)
		unit.set("facing", -1)
		unit.set("_target", _player)
		unit.call("_set_state", 3)
	return unit


func _specialists() -> void:
	await _level()
	var unit := _unit("hound", 154)
	await _wait(30)
	_expect(unit.get("height") > 0 and unit.position.x < _player.position.x + 136, "Собака прыгает вперёд на активных кадрах")
	await _wait(20)
	_expect(_player.get("health") == 93 and unit.get("height") == 0, "Укус и приземление")
	await _level()
	_unit("stunner", 116)
	await _wait(60)
	_expect(_player.get("health") == 91 and _player.get("reaction") == 1, "Шокер оглушает дольше обычного удара")
	await _press(&"special", 4)
	_expect(_player.get("reaction") == 0 and _player.get("state") == 8, "Рывок прерывает оглушение")
	for evade in [false, true]:
		await _level()
		unit = _unit("grenadier", 364)
		await _wait(43)
		_expect(_player.get("health") == 100 and get_nodes_in_group("blast_zones").size() == 1, "Граната летит к отмеченной точке")
		unit.queue_free()
		if evade:
			_player.position.y += 87
		await _wait(64)
		_expect(_player.get("health") == (100 if evade else 87), "После броска движение меняет исход, граната не следует за героиней")
	await _level()
	unit = _unit("marksman", 0)
	await _wait(18)
	_expect(not unit.call("can_be_hit") and unit.get("height") > 100, "Снайпер занимает крышу")
	_player.position.y += 78
	await _wait(68)
	_expect(_player.get("health") == 100, "Можно уйти с линии прицела")
	await _wait(98)
	_expect(_player.get("health") == 88, "Второй выстрел достаёт неподвижную цель")
	await _wait(70)
	_expect(unit.get("height") == 0 and unit.call("can_be_hit"), "Снайпер спускается и доступен для ближнего боя")
	await _level()
	var director := current_scene.get_node("AttackDirector")
	director.set("max_attackers", 1)
	var busy := _foe(200)
	busy.set_physics_process(false)
	director.call("request_token", busy)
	await _wait(2)
	unit = _unit("marksman", 0)
	await _wait(17)
	_expect(unit.get("current_attack") == null and unit.call("is_requesting_token"), "Стрелок на крыше соблюдает лимит атакующих в Story")
	director.call("release_token", busy)
	await _wait(4)
	_expect(unit.call("has_attack_token") and unit.get("current_attack") != null, "Прицел включается, когда подошла очередь стрелка")


func _signatures() -> void:
	for i in 4:
		await _level(i)
		var data: Resource = current_scene.get("level_data")
		var rules: Resource = data.get("miniboss")
		var id: String = rules.get("enemy_type")
		var frames := load(rules.get("sprite_frames_path")) as SpriteFrames
		_expect(frames.resource_path.ends_with("/roster/" + id + ".tres") and frames.has_animation(&"defeat"),
				"Отдельный комплект кадров " + id)
		var signature: Resource
		for move: Resource in rules.get("attacks"):
			if move.get("animation") == &"finish":
				signature = move
		var impact: int = signature.get("active_frames")[0]
		_expect(frames.get_frame_count(&"finish") == signature.call("get_frame_count") and
				frames.get_frame_texture(&"finish", impact) != frames.get_frame_texture(&"attack", 2),
				"Свой кадр контакта добивания " + id)
		var director := current_scene.get_node("LevelDirector")
		director.set("segment_index", data.get("segments").size() - 1)
		director.call("_start_duel", data.get("segments")[-1], rules)
		var chief: Node2D = director.get("boss")
		chief.position = _player.position + Vector2(74, 0)
		_player.set("health", 1)
		chief.set("_wait", 0.0)
		await _wait(3)
		var move: Resource = chief.get("current_attack")
		_expect(move != null and move.get("animation") == &"finish", "Попытка добивания при низком здоровье " + id)
