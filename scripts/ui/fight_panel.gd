class_name FightPanel
extends Node2D
## Постоянная часть интерфейса. Значения берём у бойца и из событий уровня.

const TITLE: Font = preload("res://assets/fonts/title.tres")
const LABEL: Font = preload("res://assets/fonts/label.tres")
const PORTRAIT: Texture2D = preload("res://assets/ui/heroine.png")
const INK := Color("#100e20")
const PAPER := Color("#fff7df")
const MINT := Color("#43f6cd")
const GOLD := Color("#ffcf45")
const PINK := Color("#ff3566")

var _data: LevelData
var _health: int
var _maximum: int
var _trail: float
var _score: int
var _cleared: int = 0
var _wave: Vector2i
var _damage_tween: Tween
var _intro: bool = false
var _hits: int = 0
var _chain_timer := Timer.new()
var _shield_timer := Timer.new()
var _dodge: float = 1.0
var _gear: String
var _uses: int
var _player: Player
var _ring_timer := Timer.new()


## Вместить перевод в отведённую плашку без растяжения букв.
static func fit(font: Font, text: String, size: int, width: float) -> int:
	var needed: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if needed <= width:
		return size
	return maxi(1, floori(size * width / needed))


func setup(data: LevelData, player: Player) -> void:
	_data = data
	_player = player
	player.technique_changed.connect(queue_redraw)
	add_child(_ring_timer)
	_ring_timer.one_shot = true
	_ring_timer.timeout.connect(queue_redraw)
	Events.ring_out.connect(_on_ring_out)
	_score = Game.score
	_maximum = player.stats.max_health
	_health = player.health
	_trail = float(_health) / _maximum
	player.health_changed.connect(_on_health_changed)
	player.dodge_changed.connect(_on_dodge_changed)
	player.weapon_changed.connect(_on_weapon)
	add_child(_shield_timer)
	_shield_timer.one_shot = true
	_shield_timer.timeout.connect(queue_redraw)
	add_child(_chain_timer)
	_chain_timer.one_shot = true
	_chain_timer.timeout.connect(_reset_chain)
	Events.hit_landed.connect(_on_hit)
	Game.score_changed.connect(_on_score_changed)
	Game.lives_changed.connect(_on_lives_changed)
	Events.wave_started.connect(_on_wave)
	Events.segment_cleared.connect(_on_clear)
	Events.duel_started.connect(_on_duel)
	if not data.display_name.is_empty():
		_intro = true
		get_tree().create_timer(LevelDirector.TITLE_TIME, false).timeout.connect(_on_intro_ended)
	queue_redraw()


func _on_intro_ended() -> void:
	_intro = false
	queue_redraw()


## Считаем только попадания по бойцам. Блок позволяет продолжить серию,
## но сам по себе счётчик не увеличивает.
func _on_hit(attacker: Actor, target: Actor, attack: AttackData, blocked: bool) -> void:
	if target is Player and not blocked:
		_reset_chain()
	elif attacker is Player and target is Enemy:
		if blocked:
			_shield_timer.start(1.45)
			queue_redraw()
		else:
			if attack.guard_break:
				_shield_timer.stop()
			_hits += 1
			queue_redraw()
		_chain_timer.start(target.stats.hit_chain_window)


func _on_weapon(item: PickupData, uses: int) -> void:
	_gear = item.display_name if item != null else ""
	_uses = uses
	queue_redraw()


func _on_dodge_changed(fraction: float) -> void:
	_dodge = fraction
	queue_redraw()


func _reset_chain() -> void:
	_hits = 0
	queue_redraw()


func _on_health_changed(value: int, maximum: int) -> void:
	_health = value
	_maximum = maximum
	var ratio: float = float(value) / maximum
	if _damage_tween != null:
		_damage_tween.kill()
	if ratio < _trail:
		_damage_tween = create_tween()
		_damage_tween.tween_method(_set_trail, _trail, ratio, 0.32).set_delay(0.18)
	else:
		_trail = ratio
	queue_redraw()


func _set_trail(value: float) -> void:
	_trail = value
	queue_redraw()


func _on_score_changed(value: int) -> void:
	_score = value
	queue_redraw()


func _on_lives_changed(_value: int) -> void:
	_reset_chain()
	queue_redraw()


func _on_wave(segment: int, wave: int) -> void:
	_wave = Vector2i(wave + 1, _data.segments[segment].waves.size())
	queue_redraw()


func _on_duel(_segment: int) -> void:
	_wave = Vector2i.ZERO
	queue_redraw()


func _on_clear(segment: int) -> void:
	_wave = Vector2i.ZERO
	_cleared = segment + 1
	queue_redraw()


func _draw() -> void:
	if _data == null:
		return
	_draw_player()
	_draw_energy()
	if not _gear.is_empty():
		_slant(212, 151, 158, 29, INK)
		draw_string(TITLE, Vector2(221, 173), "%s    x%d" % [tr(_gear), _uses], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MINT)
	if not _shield_timer.is_stopped():
		var keys: String = "K + J" if Input.get_connected_joypads().is_empty() else "A + X"
		_slant(211, 118, 164, 29, INK)
		draw_string(LABEL, Vector2(222, 140), tr("SHIELD") + "    /    " + keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GOLD)
	if _hits >= 2:
		draw_set_transform(Vector2(32, 166), -0.08)
		var combo: String = tr("%d HITS") % _hits
		var size: int = fit(TITLE, combo, 50, 163)
		draw_string_outline(TITLE, Vector2.ZERO, combo, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, INK)
		draw_string(TITLE, Vector2(2, 3), combo, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PINK)
		draw_string(TITLE, Vector2.ZERO, combo, HORIZONTAL_ALIGNMENT_LEFT, -1, size, GOLD)
		draw_set_transform(Vector2.ZERO)
	if not _intro:
		_draw_stage()


func _on_ring_out() -> void:
	_ring_timer.start(1.1)
	Sound.effect(&"finish", -5)
	queue_redraw()


func _draw_energy() -> void:
	var pad: bool = not Input.get_connected_joypads().is_empty()
	var percent: float = float(Game.energy) / maxf(1, _player.stats.max_energy)
	var tint: Color = GOLD if percent >= 1.0 else MINT
	_slant(26, 661, 246, 39, INK)
	_slant(31, 665, 79, 31, tint)
	draw_string(TITLE, Vector2(37, 688), ("RB   " if pad else "O   ") + tr("NOVA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
	_slant(117, 673, 142, 15, Color("#493247"))
	if percent > 0:
		_slant(117, 673, 142 * percent, 15, tint)
	for i in range(1, 5):
		_slant(117 + 28.4 * i, 673, 3, 15, INK)
	var hint := ""
	if _player.state == Player.State.GRIP:
		hint = tr("%s   KNEE    /    RELEASE %s   THROW") % ["X" if pad else "J", "B" if pad else "U"]
	elif _player.counter_left > 0:
		hint = ("X" if pad else "J") + "   " + tr("COUNTER!")
	elif not _ring_timer.is_stopped():
		hint = tr("RING OUT!")
	if not hint.is_empty():
		_slant(34, 626, TITLE.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 24, 33, INK)
		draw_string(TITLE, Vector2(48, 650), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, GOLD)


func _draw_player() -> void:
	# Портрет перекрывает левые края скошенных плашек.
	_slant(63, 27, 320, 57, PINK)
	_slant(63, 22, 320, 57, INK)
	_slant(65, 79, 196, 26, INK)
	draw_string(TITLE, Vector2(133, 47), tr("HP"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, MINT)
	draw_string(LABEL, Vector2(170, 46), "%d / %d" % [_health, _maximum], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, PAPER)
	draw_string(LABEL, Vector2(125, 98), tr("SCORE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	draw_string(TITLE, Vector2(180, 100), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GOLD)
	_slant(261, 79, 108, 26, INK)
	_slant(264, 101, 92, 4, Color("#493247"))
	if _dodge > 0.0:
		_slant(264, 101, 92 * _dodge, 4, MINT)
	var key: String = "L" if Input.get_connected_joypads().is_empty() else "Y"
	draw_string(LABEL, Vector2(276, 97), key + "   " + tr("DODGE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MINT if _dodge >= 1.0 else Color("#998da3"))
	var ratio: float = float(_health) / _maximum
	var fill: Color = MINT if ratio > 0.25 else PINK
	_slant(126, 53, 234, 18, Color("#493247"))
	if _trail > 0.0:
		_slant(126, 53, 234 * _trail, 18, GOLD)
	if ratio > 0.0:
		_slant(126, 53, 234 * ratio, 18, fill)
		_slant(129.5, 53, 234 * ratio, 4, fill.lightened(0.5))
	for i in range(1, 10):
		_slant(126 + 23.4 * i, 53, 2, 18, INK)
	draw_string(LABEL, Vector2(251, 45), tr("LIVES"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPER)
	for i in Game.difficulty.lives:
		var w: float = 49.0 / Game.difficulty.lives
		_slant(312 + w * i, 30, w - 3.0, 15, PINK if i < Game.lives else Color("#493247"))
	_slant(22, 16, 92, 92, INK, 15)
	_slant(26, 20, 84, 84, PAPER, 14)
	# Вырезаем портрет по наклонной рамке, сохраняя пропорции лица.
	draw_colored_polygon(PackedVector2Array([Vector2(42, 23), Vector2(120, 23),
			Vector2(107, 101), Vector2(29, 101)]), Color.WHITE, PackedVector2Array([
			Vector2(0.14, 0.04), Vector2(1, 0.04), Vector2(0.86, 0.9), Vector2(0, 0.9)]), PORTRAIT)


func _draw_stage() -> void:
	var title: String = tr(_data.display_name)
	var w: float = ceilf(TITLE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x)
	var x: float = 1236.0 - w
	_slant(x - 95, 26, w + 102, 43, PINK)
	_slant(x - 90, 21, w + 102, 43, INK)
	_slant(x - 85, 25, 71, 35, GOLD)
	draw_string(LABEL, Vector2(x - 76, 49), tr("STAGE %02d") % (Game.level_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	draw_string(TITLE, Vector2(x, 54), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAPER)
	# Пять делений соответствуют замкам камеры, у пройденных меняется цвет.
	var count: int = _data.segments.size()
	for i in count:
		var color: Color = MINT if i < _cleared else Color("#594667")
		if i == _cleared:
			color = GOLD
		var left: float = 1243 - 23 * (count - i)
		_slant(left - 2, 71, 23, 10, INK)
		_slant(left, 73, 19, 6, color)
	if _wave.x > 0:
		_slant(1094, 84, 143, 28, INK)
		draw_string(TITLE, Vector2(1098, 106), tr("WAVE  %d / %d") % [_wave.x, _wave.y], HORIZONTAL_ALIGNMENT_CENTER, 135, 22, GOLD)


## x — нижний левый угол по горизонтали, y — верх плашки.
func _slant(x: float, y: float, w: float, h: float, color: Color, skew_x: float = -1.0) -> void:
	var offset: float = h * 0.25 if skew_x < 0.0 else skew_x
	draw_colored_polygon(PackedVector2Array([Vector2(x + offset, y), Vector2(x + w + offset, y),
			Vector2(x + w, y + h), Vector2(x, y + h)]), color)
