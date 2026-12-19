class_name ExpansionChecks
extends SceneTree
## Новые приёмы проходят через Input, настоящие Area2D и окна атак.
## Запуск из корня с --headless --fixed-fps 60 --script res://tools/check_expansion.gd.

var _game: Node
var _player: Node2D
var _count: int
var _errors: int
var _hits: Array[String] = []
var _profile := BrawlProfile.new()
var _path: String


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, text: String) -> void:
	_count += 1
	if not ok:
		_errors += 1
		push_error(text)
	else:
		print("OK ", text)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _press(action: StringName, frames: int = 6) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await _wait(frames - 1)


func _hit(source: Node, _target: Node, move: Resource, blocked: bool) -> void:
	if source == _player and not blocked:
		_hits.append(move.get("name"))


func _level(index: int = 0) -> void:
	_hits.clear()
	_game.set("level_index", index)
	change_scene_to_file("res://scenes/level/level.tscn")
	await scene_changed
	_player = current_scene.get_node("Street/World/Player")
	await _wait(3)


func _foe(x: float, y: float = 0.0, kind: String = "patrol") -> Node2D:
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as Node2D
	enemy.set("data", load("res://data/enemies/%s.tres" % kind))
	enemy.set("facing", -1)
	current_scene.get_node("Street").call("spawn_actor", enemy, _player.position + Vector2(x, y))
	enemy.set("_decision_timer", 10.0)
	return enemy


func _combos() -> void:
	var u := InputEventKey.new()
	u.physical_keycode = KEY_U
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	_expect(InputMap.event_is_action(u, "power") and InputMap.event_is_action(b, "power"), "U и B вызывают новый приём")
	await _level()
	_foe(73, 0, "bruiser")
	for i in 9:
		await _press(&"attack")
	_expect(_profile.badges.has(0), "Апперкот в серии открывает Four Beat")
	await _level()
	_foe(70)
	_foe(-83)
	_foe(65, 62)
	await _press(&"attack")
	await _press(&"power", 38)
	_expect(_hits == ["jab", "sweep", "sweep"], "Подсечка бьёт по обе стороны и соблюдает глубину")
	await _level()
	_foe(83, 0, "riot")
	await _press(&"attack")
	await _press(&"attack", 12)
	await _press(&"power", 42)
	_expect(_hits == ["breaker"], "Два блока и пробивающий щит сильный удар")
	await _level()
	_foe(145)
	await _press(&"power", 32)
	_expect(_hits == ["drive"], "С разбега удар достаёт за пределами джеба")
	await _level()
	_foe(48, 0, "riot")
	await _press(&"power", 28)
	_expect(not _hits.has("throw"), "Нельзя схватить щит спереди")
	await _level()
	var body := _foe(52)
	var in_lane := _foe(194)
	var other_lane := _foe(190, 60)
	var hp: int = in_lane.get("health")
	await _press(&"power", 39)
	_expect(_hits.count("throw") == 1 and in_lane.get("health") == hp - 12 and other_lane.get("health") == hp,
			"Бросок задевает только соседа на той же линии")
	var crate: Node = get_first_node_in_group("breakables")
	_expect(crate.get("durability") == 1 and _hits.count("collision") == 2, "Брошенное тело повреждает и ящик за врагом")
	_expect(_profile.badges.has(1), "Попадание брошенным бойцом открывает Domino")
	_expect(body.position.x > _player.position.x + 160, "Боец отлетает по дуге")
	await _wait(40)
	_expect(body.get("height") == 0.0, "После броска боец на земле")


func _weapons() -> void:
	await _level()
	var baton := load("res://data/pickups/baton.tres")
	var item := (load("res://scenes/props/pickup.tscn") as PackedScene).instantiate() as Node2D
	item.set("data", baton)
	item.position = _player.position
	_player.get_parent().add_child(item)
	await _press(&"attack", 22)
	_expect(_player.get("uses") == 4, "Подбор дубинки")
	await _press(&"attack", 39)
	_expect(_player.get("uses") == 4, "Промах не тратит прочность")
	for i in 4:
		var a := _foe(126)
		var b := _foe(145)
		await _press(&"attack", 42)
		_expect(_player.get("uses") == 3 - i, "Один расход за взмах по двум целям %d" % i)
		a.queue_free()
		b.queue_free()
		await _wait(2)
	_expect(_hits.count("club") == 8 and _player.get("weapon") == null, "После четвёртого попадания дубинка сломана")
	await _level()
	_foe(135, 54)
	_foe(294)
	_foe(410)
	_player.call("equip", load("res://data/pickups/bottle.tres"))
	await _press(&"attack", 55)
	_expect(_hits == ["bottle"] and _player.get("weapon") == null, "Бутылка летит до первого врага на своей линии")
	await _level(3)
	var window: Node2D
	for node in get_nodes_in_group("breakables"):
		if node.get("data").get("prop_type") == "window":
			window = node
			break
	_expect(window != null, "Витрина на Оушен-драйв")
	if window == null:
		return
	_player.position = window.position - Vector2(121, 0)
	await _press(&"attack", 9)
	_expect(window.get("durability") == 1, "Первый удар оставляет трещины")
	await _press(&"attack", 38)
	_expect(not window.call("is_alive") and window.is_visible_in_tree(), "Рама остаётся после разрушения")
	_player.position = window.position
	await _press(&"attack", 23)
	var weapon: Resource = _player.get("weapon")
	_expect(weapon != null and weapon.get("display_name") == "BOTTLE", "Из витрины выпала бутылка")
	_expect(_profile.badges.has(2), "Разрушение витрины засчитано")


func _finish() -> void:
	await _level()
	var foe := _foe(65)
	foe.set("health", 1)
	await _press(&"attack", 9)
	_expect(Engine.time_scale < 1.0 and not foe.call("is_alive"), "Добивание замедляет время")
	var camera := current_scene.get_node("Camera") as Camera2D
	_expect(not camera.offset.is_zero_approx(), "Камера реагирует на добивание")
	paused = true
	await _wait(35)
	_expect(Engine.time_scale < 1.0, "Пауза сохраняет остаток замедления")
	paused = false
	await _wait(40)
	_expect(Engine.time_scale == 1.0 and camera.offset.is_zero_approx() and camera.zoom == Vector2.ONE, "Камера и скорость восстановлены")
	await _level()
	_foe(70).set("health", 1)
	await _press(&"attack", 9)
	await _level()
	_expect(Engine.time_scale == 1.0, "Выход во время замедления не влияет на следующую сцену")


func _duels() -> void:
	for i in 4:
		await _level(i)
		var director := current_scene.get_node("LevelDirector")
		var camera := current_scene.get_node("Camera") as Camera2D
		var data: Resource = current_scene.get("level_data")
		var last: int = data.get("segments").size() - 1
		var x: float = data.get("segments")[last].get("lock_x")
		director.set("segment_index", last)
		camera.call("release", x)
		camera.position.x = x
		_player.position.x = x
		camera.force_update_scroll()
		for frame in 230:
			if director.get("boss") != null:
				break
			for enemy in get_nodes_in_group("enemies"):
				if enemy.call("is_alive"):
					enemy.call("kill")
			await process_frame
		var boss: Node2D = director.get("boss")
		_expect(boss != null and director.call("count_alive_enemies") == 1, "Дуэль %d после всех волн" % i)
		if boss == null:
			continue
		var names := ["warden", "bolt", "marsh", "vega"]
		_expect(boss.get("data").get("enemy_type") == names[i] and not current_scene.get_node("Background/Challenge").get("active"),
				"Именной соперник без помех от ловушек")
		_expect(_player.call("_can_grab", boss) == false, "Мини-босса нельзя бросить")
		boss.set("health", 32)
		await _wait(4)
		_expect(boss.get("stage") == 2, "Вторая фаза мини-босса")
		var score: int = _game.get("score")
		_game.set("lives", 2)
		boss.call("kill")
		await _wait(3)
		_expect(director.get("segment_index") == last + 1 and _game.get("score") == score + boss.get("data").get("score"),
				"Дуэль завершает уровень и начисляет награду один раз")
		_expect(_game.get("lives") == (3 if i == 3 else 2), "Жизнь возвращается только перед портом")


func _progress() -> void:
	var profile: RefCounted = _game.get("profile")
	_expect(not profile.get("writable"), "Системные проверки не затрагивают профиль игрока")
	var path := "res://tools/preview/expansion-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var sample := BrawlProfile.new()
	sample.setup(path, false)
	sample.start(true)
	sample.record("ARCADE", 4000)
	sample.award(3)
	_expect(not FileAccess.file_exists(path), "В режиме без записи файл не создаётся")
	sample.setup(path, true)
	sample.start(true)
	_expect(not sample.select(2), "Закрытый костюм нельзя надеть")
	sample.record("ARCADE", 1010)
	sample.record("ARCADE", 850)
	sample.record("EXPERT", 250)
	sample.award(4)
	sample.award(4)
	_expect(sample.select(2) and sample.badges.size() == 1, "Награда открывает костюм один раз")
	sample.start(false)
	sample.record("EXPERT", 9000)
	var restored := BrawlProfile.new()
	restored.setup(path, true)
	_expect(restored.best.get("ARCADE") == 1010 and restored.best.get("EXPERT") == 250, "Раздельные рекорды восстановлены с диска")
	_expect(restored.suit == 2 and restored.badges == [4] and restored.unlocked(2), "Восстановлены выбор и достижения")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_path = path
	_profile.setup(_path, true)
	_profile.start(true)
	_game.set("profile", _profile)


func _late_hit() -> void:
	await _level(3)
	var data: Resource = current_scene.get("level_data")
	var director := current_scene.get_node("LevelDirector")
	var last: int = data.get("segments").size() - 1
	director.set("segment_index", last)
	director.call("_start_duel", data.get("segments")[last], data.get("miniboss"))
	_game.set("lives", 2)
	_player.call("kill")
	director.get("boss").call("kill")
	await _wait(30)
	_expect(director.get("segment_index") == last and _game.get("lives") == 2, "Позднее попадание не прерывает нокаут")
	await _wait(149)
	_expect(_player.call("is_alive") and director.get("segment_index") == last + 1 and _game.get("lives") == 2,
			"Возврат жизни происходит после возрождения")


func _reload() -> void:
	_expect(_profile.unlocked(1) and _profile.unlocked(2) and not _profile.unlocked(3), "Награды Флинта и Веги отличаются от награды Рука")
	await _level(4)
	var data: Resource = current_scene.get("level_data")
	var director := current_scene.get_node("LevelDirector")
	var last: int = data.get("segments").size() - 1
	director.set("segment_index", last)
	director.call("_on_stop_reached")
	director.get("boss").call("kill")
	_expect(_profile.select(3), "Победа над Руком открывает Gold Rush")
	var readback := BrawlProfile.new()
	readback.setup(_path, true)
	_expect(readback.suit == 3 and readback.badges.size() == 6 and readback.best.get("ARCADE") == _game.get("score"),
			"На диске есть все достижения, выбранный костюм и рекорд кампании")
	var debug := root.get_node("Debug")
	debug.emit_signal("toggled", true)
	_expect(not _profile.active, "Отладка останавливает начисление наград")
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func _run() -> void:
	if OS.get_cmdline_user_args().has("--autoplay"):
		push_error("Запускайте тест ввода без --autoplay")
		quit(1)
		return
	seed(43)
	_game = root.get_node("Game")
	root.get_node("Events").connect("hit_landed", _hit)
	_progress()
	await _combos()
	await _weapons()
	await _finish()
	await _duels()
	await _late_hit()
	await _reload()
	print("Проверок: %d. Ошибок: %d" % [_count, _errors])
	quit(1 if _errors else 0)
