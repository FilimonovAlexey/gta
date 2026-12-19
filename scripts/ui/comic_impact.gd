class_name ComicImpact
extends Node2D
## Выноска в экранных координатах. Размер подбирается по длине слова.

const INK := FightPanel.INK
const PINK := FightPanel.PINK
const GOLD := FightPanel.GOLD
const PAPER := FightPanel.PAPER
const FONT := FightPanel.TITLE
const RAYS := [1.15, 0.87, 1.18, 0.98, 1.12, 0.89, 1.19, 0.99, 1.25, 0.88, 1.09, 1.25, 0.93, 1.21, 1.02]
var _text: String
var _accent: Color
var _angle: float
var _life: float
var _age: float
var _start: Vector2
var _size: float


func pop(word: String, at: Vector2, accent: Color, life: float, size_factor: float, side: int) -> void:
	_text = word
	_accent = accent
	_life = life
	_size = size_factor
	_angle = -0.15 * side
	_start = at
	_animate(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	_animate(_age / _life)


func _animate(t: float) -> void:
	var fade: float = smoothstep(0.69, 1, t)
	var pop_scale: float = 0.29 + 0.84 * smoothstep(0, 0.14, t) - 0.13 * smoothstep(0.14, 0.31, t)
	scale = Vector2.ONE * _size * pop_scale
	position = _start + Vector2(0, -32 * t)
	modulate.a = 1.0 - fade
	rotation = _angle * (1 + 0.7 * (1.0 - smoothstep(0, 0.23, t)))


func _draw() -> void:
	var word := tr(_text)
	var size: int = FightPanel.fit(FONT, word, 61, 170)
	var width: float = FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var radii := Vector2(width * 0.63 + 19, 55)
	var center := Vector2(-width * 0.5, size * 0.36)
	var points := PackedVector2Array()
	for i in RAYS.size() * 2:
		var angle: float = i * PI / RAYS.size()
		var extent: float = RAYS[i >> 1] if i % 2 == 0 else 0.69
		points.append(Vector2.from_angle(angle) * radii * extent)
	for n in 3:
		var shift := Vector2(4, 9) if n == 0 else Vector2.ZERO
		var k: float = [1.15, 1.07, 0.96][n]
		draw_set_transform(shift, 0, Vector2.ONE * k)
		draw_colored_polygon(points, [INK, PINK, _accent][n])
	draw_set_transform(Vector2.ZERO)
	for j in 4:
		for i in range(-7, 8):
			var at := Vector2((i + 0.5 * (j % 2)) * radii.x / 11, j * 7 + 9)
			draw_circle(at, 1.0 + j * 0.38, Color(INK, 0.40))
	draw_string_outline(FONT, center + Vector2(3, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, INK)
	draw_string_outline(FONT, center, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, INK)
	draw_string(FONT, center + Vector2(2, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PINK)
	draw_string(FONT, center, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PAPER)
