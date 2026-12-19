class_name CommanderBar
extends Node2D
## Подсказка показывает способ уклониться, после удара — окно для ответа.

var boss: Commander


func _process(_delta: float) -> void:
	if not is_instance_valid(boss) or not boss.is_alive():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(boss):
		return
	var ink := FightPanel.INK
	var gold := FightPanel.GOLD
	var stats := boss.data as CommanderData
	var tint: Color = stats.accent if stats.accent.a > 0 else FightPanel.PINK
	var ratio: float = float(boss.health) / boss.data.max_health
	draw_colored_polygon(PackedVector2Array([Vector2(-208, 0), Vector2(222, 0), Vector2(207, 65), Vector2(-222, 65)]), ink)
	var title := tr(stats.display_name)
	draw_string(FightPanel.TITLE, Vector2(-186, 29), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FightPanel.fit(FightPanel.TITLE, title, 26, 264), FightPanel.PAPER)
	draw_string(FightPanel.LABEL, Vector2(87, 28), tr("PHASE  %d / %d") % [boss.stage, stats.patterns.size()], HORIZONTAL_ALIGNMENT_RIGHT, 100, 22, gold)
	draw_rect(Rect2(-189, 38, 378, 14), Color("#472345"))
	draw_rect(Rect2(-189, 38, 378 * ratio, 14), tint)
	draw_rect(Rect2(-189, 38, 378 * ratio, 3), Color("#ff9993"))
	for threshold: float in [stats.phase_two, stats.phase_three]:
		if threshold <= 0:
			continue
		draw_rect(Rect2(-191 + threshold * 378, 37, 4, 16), ink)
	var hint: String = tr(boss.counter_hint())
	if not hint.is_empty():
		draw_rect(Rect2(-134, 66, 268, 32), ink)
		var color: Color = FightPanel.MINT if boss.get_attack_phase() == Actor.AttackPhase.RECOVERY else gold
		draw_string(FightPanel.TITLE, Vector2(-134, 89), hint, HORIZONTAL_ALIGNMENT_CENTER, 268, FightPanel.fit(FightPanel.TITLE, hint, 22, 254), color)
