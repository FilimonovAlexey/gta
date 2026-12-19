class_name MeasureRun
extends SceneTree
## Автопрохождение с заданным начальным состоянием генератора. Цифры по участкам
## включают урон от окружения. Лечение учитывается без избытка сверх максимума.

var _game: Node
var _player: Node
var _level: int
var _segment: int
var _damage: int
var _healed: int
var _ko: int
var _last_hp: int
var _last_frame: int
var _seed: int = 43
var _won: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
	_run.call_deferred()


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--autoplay"):
		push_error("Добавьте аргументы -- --autoplay --seed=43")
		quit(1)
		return
	_game = root.get_node("Game")
	var events := root.get_node("Events")
	events.connect("segment_started", _start)
	events.connect("boss_arena_reached", _start.bind(-1))
	events.connect("segment_cleared", _report)
	events.connect("campaign_cleared", _win)
	scene_changed.connect(_level_ready)
	seed(_seed)
	change_scene_to_file("res://scenes/level/level.tscn")
	for i in 90000:
		await process_frame
		if paused:
			if not _won:
				_report(-1)
			print("RESULT ", _seed, " ", "WIN" if _won else "KO", " ", _level, " ", _game.get("lives"))
			quit()
			return
	push_error("Превышен лимит кадров на автопрохождение")
	quit(1)


func _level_ready() -> void:
	_level = _game.get("level_index") + 1
	_player = current_scene.get_node("Street/World/Player")
	_last_hp = _player.get("health")
	_player.connect("health_changed", _record)
	_clear()


func _start(index: int) -> void:
	_segment = index + 1


func _win() -> void:
	_won = true


func _record(hp: int, _maximum: int) -> void:
	if hp < _last_hp:
		_damage += _last_hp - hp
		if hp == 0:
			_ko += 1
	elif _last_hp > 0:
		_healed += hp - _last_hp
	_last_hp = hp


func _report(_index: int) -> void:
	print("BATTLE %d %d %d %d %d %d %d %d" % [_seed, _level, _segment,
			_damage, _healed, _ko, _last_hp, Engine.get_physics_frames() - _last_frame])
	_clear()


func _clear() -> void:
	_damage = 0
	_healed = 0
	_ko = 0
	_last_frame = Engine.get_physics_frames()
