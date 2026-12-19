class_name SniperRoof
extends Node2D
## Крыша уличного киоска остаётся на месте после прыжка стрелка.
## Точка опоры на дальней линии улицы, за бойцами.

var size_y: float


func _draw() -> void:
	var steel := Color("#40506c")
	var shade := Color("#20253c")
	var ink := FightPanel.INK
	var glow := Color("#62ebff")
	draw_rect(Rect2(-100, 0, 200, size_y), ink)
	draw_rect(Rect2(-95, 9, 190, size_y - 17), steel)
	draw_rect(Rect2(-87, 27, 174, size_y - 36), ink)
	draw_rect(Rect2(-81, 39, 162, size_y - 51), shade)
	for i in range(47, int(size_y) - 16, 9):
		draw_line(Vector2(-80, i), Vector2(80, i), ink, 4)
		draw_line(Vector2(-80, i + 2), Vector2(80, i + 2), steel, 2)
	for side in [-1, 1]:
		var x: int = 92 * side
		draw_line(Vector2(x, 21), Vector2(x, size_y - 12), Color("#667897"), 3)
		draw_line(Vector2(x, 23), Vector2(x, 72), glow, 3)
		draw_rect(Rect2(x - 8, size_y - 14, 16, 14), ink)
	draw_rect(Rect2(-110, 0, 220, 21), ink)
	draw_rect(Rect2(-108, 2, 216, 4), Color("#889eba"))
	draw_rect(Rect2(-104, 8, 208, 6), shade)
	for i in 11:
		draw_line(Vector2(-96 + i * 18, 16), Vector2(-89 + i * 18, 8), FightPanel.GOLD, 7)
	draw_rect(Rect2(-75, 31, 150, 17), Color(glow, 0.12))
	draw_rect(Rect2(-71, 32, 142, 4), glow)
	draw_rect(Rect2(-106, size_y, 212, 5), Color(ink, 0.52))
