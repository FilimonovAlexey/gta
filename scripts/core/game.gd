extends Node
## Autoload «Game» — состояние текущего забега: очки, жизни, текущий уровень.
##
## Уровни идут по сюжету (LEVELS): тюремный корпус → двор → болота → Ошен-драйв → порт.
## Level берёт свои данные через get_current_level_data(). После зачистки арены
## LevelDirector вызывает next_level(): следующий уровень грузится, очки и жизни сохраняются.
## Пользовательский аргумент --level=N (1..5) — начать с уровня N.
## Debug: F2–F6 (Debug.level_requested) — открыть уровень 1–5.
## В режиме --autoplay сохранения не пишутся.
##
## class_name не задаётся намеренно: он конфликтовал бы с именем autoload.

signal score_changed(value: int)
signal lives_changed(value: int)

const RULES: RunRules = preload("res://data/run_rules.tres")
const TITLE_SCENE := "res://scenes/main/main.tscn"

## Данные уровней по порядку сюжета.
const LEVELS: Array[String] = [
	"res://data/levels/cellblock.tres",
	"res://data/levels/yard.tres",
	"res://data/levels/everglades.tres",
	"res://data/levels/ocean_drive.tres",
	"res://data/levels/port.tres",
]
## Сцена уровня.
const LEVEL_SCENE: String = "res://scenes/level/level.tscn"

## Текущие очки.
var score: int = 0:
	set(value):
		score = value
		score_changed.emit(value)
## Режим выбирают перед началом забега, при перезапуске он сохраняется.
var difficulty: DifficultyProfile = RULES.modes[RULES.default_mode]
## Оставшиеся жизни героини.
var lives: int = difficulty.lives:
	set(value):
		lives = value
		lives_changed.emit(value)
## Индекс текущего уровня в LEVELS.
var level_index: int = 0
var direct_start: bool = false
var first_level: int = 0
## Нажатие A/J в меню не переносится на первый такт боя.
var menu_closed_frame: int = -2


func _init() -> void:
	# В _init, а не в _ready: _ready автозагрузок идёт уже после _enter_tree главной сцены,
	# а Level спрашивает уровень именно там.
	for arg in OS.get_cmdline_user_args():
		if arg in ["--autoplay", "--debug-draw", "--god-mode"]:
			direct_start = true
		if arg.begins_with("--level="):
			direct_start = true
			level_index = clampi(arg.get_slice("=", 1).to_int() - 1, 0, LEVELS.size() - 1)
		if arg.begins_with("--difficulty="):
			for mode in RULES.modes:
				if mode.title == arg.trim_prefix("--difficulty=").to_upper():
					difficulty = mode
					lives = mode.lives
	first_level = level_index


func _ready() -> void:
	Events.enemy_defeated.connect(_on_enemy_defeated)
	Events.pickup_collected.connect(_on_pickup_collected)
	Debug.level_requested.connect(load_level)


func start_run(index: int = 0) -> void:
	menu_closed_frame = Engine.get_physics_frames()
	first_level = index
	score = 0
	lives = difficulty.lives
	load_level(index)


func show_title() -> void:
	get_tree().paused = false
	direct_start = false
	get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)


## Данные текущего уровня (null — если файла нет).
func get_current_level_data() -> LevelData:
	var path: String = LEVELS[level_index]
	return load(path) as LevelData if ResourceLoader.exists(path) else null


## Загрузить уровень index (0..LEVELS.size()-1); очки и жизни сохраняются.
func load_level(index: int) -> void:
	if index < 0 or index >= LEVELS.size():
		return
	get_tree().paused = false
	direct_start = false
	level_index = index
	print("Загрузка уровня %d (очки %d, жизни %d)" % [index + 1, score, lives])
	get_tree().change_scene_to_file.call_deferred(LEVEL_SCENE)


## Следующий уровень по сюжету. Возвращает false, если уровней больше нет.
func next_level() -> bool:
	if level_index + 1 >= LEVELS.size():
		print("Все уровни пройдены")
		return false
	load_level(level_index + 1)
	return true


func _on_enemy_defeated(points: int) -> void:
	score += points


func _on_pickup_collected(data: PickupData, _collector: Node2D) -> void:
	if data.kind == PickupData.Kind.SCORE:
		score += data.amount
		print("Очки: +%d (всего %d)" % [data.amount, score])
