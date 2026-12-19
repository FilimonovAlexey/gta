extends Node
## Отдельные проигрыватели дают паузе останавливать звук улицы и музыки,
## оставляя навигацию по меню слышимой. Настройки живут до закрытия игры.

const POOL_SIZE := 12
const TRACKS := {
	"title": "coast", "cellblock": "escape", "yard": "docks",
	"everglades": "escape", "ocean_drive": "coast", "port": "docks",
}

var music_enabled: bool = true
var effects_enabled: bool = true
var _music := AudioStreamPlayer.new()
var _street := AudioStreamPlayer.new()
var _buttons := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer] = []
var _sounds: Dictionary[StringName, AudioStream] = {}
var _next: int = 0
var _pitch := RandomNumberGenerator.new()
var _stage: String


func _ready() -> void:
	_buttons.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_buttons)
	add_child(_music)
	add_child(_street)
	for i in POOL_SIZE:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_pool.append(voice)
	for id: String in ["hit", "kick", "smash", "land", "step", "shield", "wood", "steel",
			"swing", "gate", "pass", "cash", "health", "move", "accept", "clear", "revive", "ko",
			"alert", "horn", "quake", "glass", "finish", "scope", "shot", "parry", "zap", "blast", "bark"]:
		_sounds[StringName(id)] = load("res://assets/audio/sfx/%s.wav" % id) as AudioStream
	Events.hit_landed.connect(_on_hit)
	Events.pickup_collected.connect(_on_pickup)
	Events.glass_broken.connect(_on_glass)
	Events.level_cleared.connect(effect.bind(&"clear"))
	Events.player_died.connect(effect.bind(&"ko"))


func enter(stage: String) -> void:
	_music.process_mode = Node.PROCESS_MODE_INHERIT
	for voice in _pool:
		voice.stop()
	_stage = stage
	_loop(_music, "music", _track(), -12.0, music_enabled)
	_loop(_street, "ambience", stage, -16.5, effects_enabled and stage != "title")


func _track() -> String:
	return "showdown" if _stage == "boss" else TRACKS.get(_stage, "escape")


func showdown() -> void:
	_stage = "boss"
	_loop(_music, "music", _track(), -12.0, music_enabled)
	effect(&"alert", -7)


func ending() -> void:
	_street.stop()
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	_loop(_music, "music", "freedom", -11.0, music_enabled)


func _loop(player: AudioStreamPlayer, folder: String, id: String, db: float, enabled: bool) -> void:
	if not enabled:
		player.stop()
		return
	var stream := load("res://assets/audio/%s/%s.ogg" % [folder, id]) as AudioStreamOggVorbis
	if stream == null:
		return
	if player.stream == stream and player.playing:
		return
	stream.loop = true
	player.stream = stream
	player.volume_db = db
	player.play()


func toggle_music() -> void:
	music_enabled = not music_enabled
	_loop(_music, "music", _track(), -12.0, music_enabled)


func toggle_effects() -> void:
	effects_enabled = not effects_enabled
	if not effects_enabled:
		for voice in _pool:
			voice.stop()
		_buttons.stop()
	_loop(_street, "ambience", "port" if _stage == "boss" else _stage, -16.5, effects_enabled and _stage != "title")


func effect(id: StringName, gain: float = 0.0) -> void:
	if not effects_enabled:
		return
	var ui: bool = id in [&"move", &"accept"]
	var voice: AudioStreamPlayer = _buttons if ui else _pool[_next]
	if not ui:
		_next = (_next + 1) % _pool.size()
	voice.stream = _sounds[id]
	voice.volume_db = (-17.0 if ui else -9.0) + gain
	voice.pitch_scale = _pitch.randf_range(0.94, 1.065) if id in [&"step", &"swing", &"hit", &"kick", &"smash", &"land"] else 1.0
	voice.play()


func _on_hit(_attacker: Actor, target: Actor, attack: AttackData, blocked: bool) -> void:
	if blocked:
		effect(&"parry" if target is Player else &"shield")
	elif attack.name == "shock":
		effect(&"zap")
	elif target is Breakable:
		effect(&"wood" if (target as Breakable).data.prop_type in ["crate", "supplies"] else &"steel")
	elif attack.knockdown:
		effect(&"smash", 1.0)
	elif attack.name in ["kick", "baton"]:
		effect(&"kick")
	else:
		effect(&"hit")


func _on_glass(_at: Vector2, _width: float) -> void:
	effect(&"glass")


func _on_pickup(data: PickupData, _collector: Node2D) -> void:
	if data.is_weapon():
		effect(&"steel", -6)
	else:
		effect(&"cash" if data.kind == PickupData.Kind.SCORE else &"health", -4.0)
