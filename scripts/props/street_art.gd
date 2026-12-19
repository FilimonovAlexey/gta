class_name StreetArt
extends RefCounted
## Общий рисунок предметов на земле, в руке и в полёте. Начало координат — хват.

const INK := FightPanel.INK
const ICE := Color("#b7fcff")
const MINT := FightPanel.MINT
const GOLD := FightPanel.GOLD


static func weapon(n: Node2D, kind: PickupData.Kind) -> void:
	if kind == PickupData.Kind.BATON:
		n.draw_line(Vector2(-12, 0), Vector2(73, 0), INK, 14, true)
		n.draw_line(Vector2(-10, 0), Vector2(71, 0), Color("#36526d"), 9, true)
		n.draw_line(Vector2(16, -3), Vector2(71, -3), ICE, 2, true)
		n.draw_rect(Rect2(11, -8, 5, 16), GOLD)
		for x in range(-10, 10, 4):
			n.draw_line(Vector2(x, -5), Vector2(x + 2, 5), INK, 2)
		n.draw_rect(Rect2(65, -5, 4, 10), GOLD)
	else:
		var shape := PackedVector2Array([Vector2(-6, -5), Vector2(12, -5), Vector2(21, -11),
			Vector2(52, -11), Vector2(54, -7), Vector2(54, 7), Vector2(52, 11),
			Vector2(21, 11), Vector2(12, 5), Vector2(-6, 5), Vector2(-6, -5)])
		n.draw_colored_polygon(shape, Color("#0f8e7a"))
		n.draw_polyline(shape, INK, 4, true)
		n.draw_rect(Rect2(26, -9, 17, 18), Color("#ffd964"))
		n.draw_circle(Vector2(34, 0), 6, FightPanel.PINK)
		n.draw_line(Vector2(21, -7), Vector2(49, -7), ICE, 3, true)
		n.draw_rect(Rect2(-6, -6, 5, 12), MINT)


static func display_case(n: Node2D, hits: int) -> void:
	n.draw_rect(Rect2(-86, -207, 172, 207), INK)
	n.draw_rect(Rect2(-82, -202, 164, 196), Color("#254565"))
	n.draw_rect(Rect2(-76, -169, 152, 154), Color("#181737"))
	n.draw_rect(Rect2(-80, -199, 160, 26), Color("#361335"))
	n.draw_string(FightPanel.TITLE, Vector2(-75, -178), "PALM   /   SODA", HORIZONTAL_ALIGNMENT_CENTER, 150, 23, FightPanel.PINK)
	for row in 2:
		var y: int = -90 + 69 * row
		n.draw_rect(Rect2(-75, y, 150, 5), MINT)
		for col in 5:
			if hits == 0 and row == 1 and col == 2:
				continue
			n.draw_set_transform(Vector2(-58 + 29 * col, y - 48), PI * 0.5, Vector2.ONE * 0.84)
			weapon(n, PickupData.Kind.BOTTLE)
	n.draw_set_transform(Vector2.ZERO)
	n.draw_rect(Rect2(-78, -170, 156, 156), ICE, false, 2)
	if hits == 0:
		for x in [-77, 77]:
			for i in 4:
				var p := Vector2(x, -164 + 35 * i)
				n.draw_colored_polygon(PackedVector2Array([p, p + Vector2(-x * 0.24, 7), p + Vector2(0, 24)]), Color(ICE, 0.74))
		return
	n.draw_rect(Rect2(-75, -168, 150, 152), Color(0.13, 0.75, 1.0, 0.32))
	for x in [-68, -52, 6, 19]:
		n.draw_line(Vector2(x, -20), Vector2(x + 49, -164), Color(ICE, 0.52), 6 if x < 0 else 3, true)
	if hits == 1:
		for i in 9:
			var d := Vector2.from_angle(i * TAU / 9)
			var p := Vector2(-5, -105)
			n.draw_polyline(PackedVector2Array([p, p + d * 24, p + d * 37 + d.orthogonal() * 6,
					p + d * (52 + i % 3 * 5)]), ICE, 2, true)
