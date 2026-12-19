class_name CinemaChecks
extends ExpansionChecks
## Проверка анимаций, смены языка и реальных нокаутов через Input и Area2D.
## --headless --fixed-fps 60 --script res://tools/check_cinema.gd

const WINDOWS := {
	"throw": Vector3(0.13, 0.225, 0.565),
	"knee": Vector3(0.09, 0.195, 0.535),
	"riposte": Vector3(0.055, 0.18, 0.45),
	"nova": Vector3(0.22, 0.40, 0.84),
	"breaker": Vector3(0.16, 0.28, 0.625),
	"drop": Vector3(0.047, 0.167, 0.52),
}

var _clears: int


func _run() -> void:
	if OS.get_cmdline_user_args().has("--autoplay"):
		push_error("Запускайте тест ввода без --autoplay")
		quit(1)
		return
	seed(43)
	_game = root.get_node("Game")
	root.get_node("Events").connect("hit_landed", _hit)
	root.get_node("Events").connect("level_cleared", _on_clear)
	await _language()
	await _animation()
	for stage in 5:
		await _duel(stage)
	await _duel(4, true)
	print("Проверок: %d. Ошибок: %d" % [_count, _errors])
	quit(1 if _errors else 0)


func _on_clear() -> void:
	_clears += 1


func _language() -> void:
	_expect(tr("START GAME") == "НАЧАТЬ ИГРУ", "Первый запуск с русским меню")
	var path := "res://tools/preview/language-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var old := ConfigFile.new()
	old.set_value("scores", "ARCADE", 7130)
	old.set_value("badges", "BREAKOUT", true)
	old.set_value("player", "suit", 1)
	old.save(path)
	_profile.setup(path, true)
	_expect(_profile.language == "ru" and _profile.suit == 1, "Загрузка старого профиля без языка")
	_profile.change_language("en")
	var copy := BrawlProfile.new()
	copy.setup(path, true)
	_expect(copy.language == "en" and copy.best.get("ARCADE") == 7130 and copy.suit == 1 and copy.badges == [3],
			"Язык сохраняется вместе с рекордом, костюмом и достижением")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	copy.setup(path, false)
	copy.change_language("ru")
	_expect(not FileAccess.file_exists(path), "Отключённая запись не создаёт файл при смене языка")
	_game.set("direct_start", false)
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	_toggle(current_scene)
	_expect(tr("START GAME") == "START GAME", "Английский язык из главного меню")
	await _level()
	var menu := current_scene.get_node("Menu")
	menu.call("_open", 2)
	_toggle(menu)
	var hud := current_scene.get_node("Hud")
	_expect(paused and hud.call("_caption", "STAGE  %02d") == "ЭТАП  01", "Перевод текущего баннера на паузе")
	menu.call("_back")
	for key: String in BrawlProfile.MODES + BrawlProfile.SUITS:
		_expect(tr(key) != key, "Перевод режима или костюма " + key)
	for row: Array in BrawlProfile.ACHIEVEMENTS:
		_expect(tr(row[0]) != row[0] and tr(row[1]) != row[1], "Перевод достижения " + row[0])
	for i in 5:
		var stage := load(_game.get("LEVELS")[i]) as Resource
		var chief: Resource = stage.get("miniboss") if i < 4 else stage.get("challenge").get("boss")
		var hint: String = stage.get("challenge").get("hint")
		_expect(tr(stage.get("display_name")) != stage.get("display_name") and tr(hint) != hint
				and tr(chief.get("display_name")) != chief.get("display_name"), "Перевод локации, механики и босса %d" % (i + 1))


func _toggle(menu: Node) -> void:
	var index: int = menu.get("_items").find("LANGUAGE")
	_expect(index >= 0, "Пункт выбора языка доступен")
	if index >= 0:
		menu.call("_select", index)
		menu.call("_activate")


func _clip() -> StringName:
	return (_player.get("sprite") as AnimatedSprite2D).animation


func _animation() -> void:
	await _level()
	var frames: SpriteFrames = _player.get("sprite").get("sprite_frames")
	var extra := load("res://assets/sprites/heroine/techniques/techniques.tres") as SpriteFrames
	var textures: Dictionary = {}
	for clip: StringName in extra.get_animation_names():
		for index in frames.get_frame_count(clip):
			textures[frames.get_frame_texture(clip, index).resource_path] = true
	_expect(extra.get_animation_names().size() == 12 and textures.size() == 64, "Все 64 позы входят в 12 анимаций")
	for id: String in WINDOWS:
		var attack := load("res://data/attacks/player/%s.tres" % id) as Resource
		var timing := Vector3(attack.call("get_active_start"), attack.call("get_active_end"), attack.call("get_total_time"))
		_expect(timing.is_equal_approx(WINDOWS[id]) and frames.get_frame_count(attack.get("animation")) == attack.call("get_frame_count"),
				"Кадры и прежние окна попадания " + id)
	_foe(54)
	Input.action_press("power")
	await _wait(15)
	_expect(_clip() == &"grab", "Захват за одежду")
	Input.action_release("power")
	await _wait(4)
	_expect(_clip() == &"heave", "Замах после захвата")
	await _wait(33)
	_expect(_hits.count("throw") == 1, "Бросок наносит урон один раз")
	await _level()
	_foe(52)
	Input.action_press("power")
	await _wait(15)
	await _press(&"attack", 6)
	Input.action_release("power")
	_expect(_clip() == &"knee", "Удар коленом из захвата")
	await _level()
	var opponent := _foe(84)
	opponent.call("_set_state", 3)
	await _wait(17)
	await _press(&"parry", 3)
	_expect(_clip() == &"parry", "Встречное движение рук")
	await _wait(6)
	_expect(_clip() == &"deflect", "Отведение удара")
	await _press(&"attack", 6)
	_expect(_clip() == &"riposte", "Контратака локтем")
	await _level()
	_game.set("energy", 100)
	_foe(110)
	_foe(-110)
	var words := current_scene.find_child("ImpactWords", true, false)
	await _press(&"super_move", 22)
	_expect(_clip() == &"nova" and _hits.count("nova") == 2 and words.get_child_count() == 1,
			"Нова поражает двоих с одной надписью")
	await _wait(53)
	_expect(_hits.count("nova") == 2 and words.get_child_count() == 0, "Надпись исчезает без повторного урона")


func _duel(stage: int, nova: bool = false) -> void:
	await _level(stage)
	var camera := current_scene.get_node("Camera") as Camera2D
	var director := current_scene.get_node("LevelDirector")
	var hud := current_scene.get_node("Hud") as CanvasLayer
	var menu := current_scene.get_node("Menu")
	var data: Resource = current_scene.get("level_data")
	var segment: Resource = data.get("segments")[-1]
	var rules: Resource = data.get("challenge").get("boss") if stage == 4 else data.get("miniboss")
	var x: float = segment.get("lock_x")
	camera.set("locked", true)
	camera.set("stop_x", x)
	camera.position.x = x
	camera.force_update_scroll()
	var side: int = -1 if stage in [1, 2] else 1
	_player.position = Vector2(x + (519 if stage == 3 else -37 * side), data.call("depth_to_y", 0.5))
	_player.set("facing", side)
	director.set("segment_index", data.get("segments").size() - 1)
	director.call("_start_duel", segment, rules)
	var foe: Node2D = director.get("boss")
	foe.set("health", 1)
	foe.set("facing", -side)
	foe.position = _player.position + Vector2((180 if nova else 72) * side, 0)
	await _wait(4)
	var points: int = _game.get("score")
	var clears: int = _clears
	var arena: Rect2 = camera.call("get_view_rect")
	_game.set("energy", 100)
	await _press(&"super_move" if nova else &"attack", 21)
	var shot: Node = director.get("_closeup")
	var name: String = rules.get("display_name")
	_expect(is_instance_valid(shot) and not hud.visible and not _player.call("can_be_hit"), "Добивание " + name)
	if not is_instance_valid(shot):
		return
	if stage == 0:
		menu.call("_open", 2)
		var elapsed: float = shot.get("_elapsed")
		await _wait(12)
		_expect(paused and shot.get("_elapsed") == elapsed, "Пауза останавливает крупный план")
		menu.call("_back")
		_expect(not paused and not hud.visible, "Панель не перекрывает бой после паузы")
	await _wait(17)
	_expect(camera.zoom.x > 1.4 and camera.call("get_view_rect") == arena and _clears == clears,
			"Крупный план сохраняет границы арены и откладывает переход " + name)
	if stage == 1:
		await _press(&"jump", 4)
		_expect(not is_instance_valid(shot) and _player.get("height") == 0, "Пропуск без лишнего прыжка")
	else:
		if stage == 4 and not nova:
			_expect(_clip() == &"last_kick" and shot.get("_first_hit"), "Серия против Рука начинается с удара ногой")
			await _wait(36)
		var expected: StringName = &"nova" if nova else (&"last_kick" if stage == 3 else &"last_fist")
		_expect(_clip() == expected, "Завершающий приём " + name)
		await _wait(84)
	_expect(not is_instance_valid(shot) and camera.zoom == Vector2.ONE and camera.offset == Vector2.ZERO
			and hud.visible and _player.is_physics_processing(), "Восстановление камеры и бойцов " + name)
	_expect(_hits.size() == 1 and _game.get("score") - points == rules.get("score") and _clears == clears + 1
			and director.get("phase") == 3, "Один удар, одна награда и один переход " + name)
