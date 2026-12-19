class_name ActorHealthBar
extends Node2D
## Полоска здоровья над врагом.
##
## Должна быть дочерним узлом Actor; слушает его сигнал health_changed.
## Положение задаётся position узла (над головой).

## Размер полоски, px.
@export var bar_size: Vector2 = Vector2(62.0, 6.0)

## Доля оставшегося здоровья, 0..1.
var _ratio: float = 1.0


func _ready() -> void:
	var actor := get_parent() as Actor
	if actor == null:
		push_error("ActorHealthBar: родитель не Actor")
		return
	actor.health_changed.connect(_on_health_changed)
	actor.died.connect(hide)


func _on_health_changed(current: int, maximum: int) -> void:
	_ratio = clampf(float(current) / float(maxi(maximum, 1)), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var origin := Vector2(-bar_size.x * 0.5, 0.0)
	draw_rect(Rect2(origin - Vector2(2, 2), bar_size + Vector2(4, 4)), FightPanel.INK)
	if _ratio > 0.0:
		var color: Color = FightPanel.PINK.lerp(FightPanel.GOLD, _ratio)
		draw_rect(Rect2(origin, Vector2(bar_size.x * _ratio, bar_size.y)), color)
		draw_line(origin + Vector2.DOWN, origin + Vector2(bar_size.x * _ratio, 1), color.lightened(0.48))
		for i in range(1, 4):
			draw_rect(Rect2(origin + Vector2(bar_size.x * 0.25 * i, 0), Vector2(1, bar_size.y)), FightPanel.INK)
