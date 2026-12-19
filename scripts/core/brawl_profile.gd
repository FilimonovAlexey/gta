class_name BrawlProfile
extends RefCounted
## В файле только известные ключи. Очки каждого режима живут отдельно.
## Активным может быть только забег, начатый из меню с первого уровня.

signal earned(index: int)

const FILE := "user://miami_brawl.cfg"
const ACHIEVEMENTS := [
	["FOUR BEAT", "Land a combo uppercut."],
	["DOMINO", "Throw an enemy into another."],
	["WINDOW SHOPPER", "Break a shop window."],
	["BREAKOUT", "Defeat Warden Flint."],
	["NEON LIGHTS", "Defeat Agent Vega."],
	["FREE AT LAST", "Defeat Commander Rook."],
]
const SUITS := ["COUNTY ORANGE", "TIDAL RUN", "PINK CIRCUIT", "GOLD RUSH"]
const REQUIREMENTS := [-1, 3, 4, 5]
const MODES := ["STORY", "ARCADE", "EXPERT"]

var best: Dictionary[String, int] = {}
var badges: Array[int] = []
var suit: int
var language: String = "ru"
var active: bool
var writable: bool
var new_record: bool
var _file: String


func setup(path: String, allow_disk: bool) -> void:
	_file = path
	writable = allow_disk
	if not writable or not FileAccess.file_exists(_file):
		return
	var config := ConfigFile.new()
	if config.load(_file) != OK:
		push_warning("Не удалось прочитать профиль Miami Brawl")
		return
	for mode: String in MODES:
		var value: Variant = config.get_value("scores", mode, 0)
		if value is int and value > 0:
			best[mode] = value
	for i in ACHIEVEMENTS.size():
		if is_same(config.get_value("badges", ACHIEVEMENTS[i][0], false), true):
			badges.append(i)
	if is_same(config.get_value("player", "language", "ru"), "en"):
		language = "en"
	var saved: Variant = config.get_value("player", "suit", 0)
	if saved is int and unlocked(saved):
		suit = saved


func start(eligible: bool) -> void:
	active = eligible and writable
	new_record = false


func unlocked(index: int) -> bool:
	return index >= 0 and index < SUITS.size() and (index == 0 or badges.has(REQUIREMENTS[index]))


func change_language(locale: String) -> void:
	if locale in ["ru", "en"] and locale != language:
		language = locale
		_store()


func select(index: int) -> bool:
	if not unlocked(index):
		return false
	suit = index
	_store()
	return true


func record(mode: String, points: int) -> void:
	if not active or not MODES.has(mode) or points <= best.get(mode, 0):
		return
	best[mode] = points
	new_record = true
	_store()


func award(index: int) -> void:
	if not active or badges.has(index):
		return
	badges.append(index)
	_store()
	earned.emit(index)


func _store() -> void:
	if not writable:
		return
	var config := ConfigFile.new()
	config.set_value("player", "suit", suit)
	config.set_value("player", "language", language)
	for mode in best:
		config.set_value("scores", mode, best[mode])
	for i in badges:
		config.set_value("badges", ACHIEVEMENTS[i][0], true)
	if config.save(_file) != OK:
		push_warning("Не удалось записать профиль Miami Brawl")
