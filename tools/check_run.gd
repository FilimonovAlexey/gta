class_name RunChecks
extends SceneTree
## Проверка меню и попыток без сохранений. Для снимков в оконном режиме передать --shots=<папка>.

var _shots: String
var _failures: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	_check.call_deferred()


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var input := InputEventAction.new()
		input.action = action
		input.pressed = down
		Input.parse_input_event(input)
		await _wait_frames(2)


func _button(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var input := InputEventJoypadButton.new()
		input.button_index = button
		input.pressed = down
		Input.parse_input_event(input)
		await _wait_frames(2)


func _expect(value: bool, note: String) -> void:
	if not value:
		_failures += 1
		push_error(note)
	else:
		print("OK ", note)


func _snapshot(label: String) -> void:
	if not _shots.is_empty():
		await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_png(_shots.path_join(label + ".png"))
		_expect(error == OK, "Снимок " + label)


func _check() -> void:
	var game := root.get_node("Game")
	var sound := root.get_node("Sound")
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	await _wait_frames(12)
	await _snapshot("title")
	await _press(&"move_down")
	await _press(&"ui_accept")
	_expect(current_scene.get("page") == 3, "Страница управления")
	await _snapshot("controls")
	await _press(&"ui_cancel")
	await _press(&"move_down")
	await _press(&"ui_accept")
	await _press(&"ui_accept")
	_expect(not sound.get("music_enabled"), "Выключение музыки")
	await _press(&"ui_accept")
	await _press(&"move_down")
	await _press(&"ui_accept")
	_expect(not sound.get("effects_enabled"), "Выключение эффектов")
	await _snapshot("audio")
	await _press(&"ui_accept")
	await _press(&"ui_cancel")
	await _press(&"move_up")
	await _press(&"move_up")
	await _press(&"ui_accept")
	await _wait_frames(18)
	_expect(current_scene is Node2D and game.get("lives") == 3, "Начало забега")
	if not current_scene is Node2D:
		quit(1)
		return
	var player := current_scene.get_node("Street/World/Player") as Node2D
	var director := current_scene.get_node("LevelDirector")
	var camera := current_scene.get_node("Camera") as Camera2D
	await _snapshot("locked")
	await _wait_frames(50)
	await _snapshot("opening")
	await _wait_frames(79)
	await _snapshot("opened")
	var first_stop: float = camera.get("stop_x")
	player.position.x = first_stop - 40
	camera.position.x = first_stop
	await _wait_frames(7)
	var initial_count: int = director.call("count_alive_enemies")
	_expect(initial_count > 0, "Начало первой волны")
	var wave_clock: float = director.get("_wave_time")
	await _press(&"pause")
	await _wait_frames(48)
	_expect(paused and is_equal_approx(wave_clock, director.get("_wave_time")), "Таймер волны во время паузы")
	await _snapshot("paused")
	await _press(&"pause")
	_expect(not paused and director.get("_wave_time") > wave_clock, "Продолжение волны")
	game.set("score", 810)
	for life in [2, 1, 0]:
		player.call("kill")
		await _wait_frames(107)
		if life == 2:
			await _press(&"pause")
			await _wait_frames(85)
			_expect(not player.call("is_alive") and paused, "Пауза останавливает возрождение")
			await _press(&"pause")
		await _wait_frames(64)
		_expect(game.get("lives") == life, "Остаток жизней %s" % life)
		if life > 0:
			_expect(player.call("is_alive") and player.get("health") == 100 and not player.call("can_be_hit"), "Полное здоровье и защита")
			_expect(game.get("score") == 810 and director.get("segment_index") == 0 and director.call("count_alive_enemies") == initial_count, "Счёт и волна сохранены")
	_expect(paused and not player.call("is_alive"), "Конец игры после третьей смерти")
	await _snapshot("lost")
	await _press(&"ui_accept")
	await _wait_frames(8)
	_expect(not paused and game.get("lives") == 3 and game.get("score") == 0, "Повтор с нуля")
	game.set("score", 1250)
	game.set("lives", 2)
	current_scene.get_node("LevelDirector").call("_finish_level")
	await _press(&"pause")
	await _wait_frames(170)
	_expect(game.get("level_index") == 0, "Остановка перехода на паузе")
	await _press(&"pause")
	await _wait_frames(165)
	_expect(game.get("level_index") == 1 and game.get("score") == 1250 and game.get("lives") == 2, "Состояние при смене уровня")
	await _press(&"pause")
	for i in 3:
		await _press(&"move_down")
	await _press(&"ui_accept")
	await _press(&"move_down")
	await _press(&"ui_accept")
	await _wait_frames(5)
	_expect(not paused and game.get("level_index") == 0 and game.get("score") == 0, "Подтверждение перезапуска")
	await _press(&"pause")
	await _press(&"move_up")
	await _press(&"ui_accept")
	await _wait_frames(6)
	_expect(current_scene is CanvasLayer and not paused, "Возврат в главное меню")
	await _button(JOY_BUTTON_DPAD_DOWN)
	await _button(JOY_BUTTON_A)
	_expect(current_scene.get("page") == 3, "Геймпад открывает управление")
	await _button(JOY_BUTTON_B)
	await _button(JOY_BUTTON_DPAD_UP)
	await _button(JOY_BUTTON_A)
	await _wait_frames(5)
	_expect(current_scene is Node2D, "Начало игры с геймпада")
	if current_scene is Node2D:
		await _button(JOY_BUTTON_START)
		_expect(paused, "Пауза по Start")
		await _button(JOY_BUTTON_A)
		player = current_scene.get_node("Street/World/Player") as Node2D
		_expect(not paused and player.call("get_state_name") == "IDLE", "Возобновление кнопкой A без прыжка")
	print("Ошибок: ", _failures)
	quit(1 if _failures else 0)
