class_name CombatEffects
extends Node2D
## Эффекты живут в мировых координатах и исчезают независимо от цели.
## У каждой вспышки свой холст. Когда попаданий нет, рисовать нечего.

const GUARD := Color("#4db4ff")
const INK := FightPanel.INK
const PAPER := FightPanel.PAPER
const SPARK := [1.25, 0.6, 0.92, 0.45, 0.8, 1.06, 0.48, 0.78, 1.14, 0.61, 0.89]


func _ready() -> void:
	Events.hit_landed.connect(_on_hit)
	Events.pickup_collected.connect(_on_pickup)


func _on_hit(attacker: Actor, target: Actor, attack: AttackData, blocked: bool) -> void:
	var body: Rect2 = target.hurtbox.get_global_rect()
	var strike: Rect2 = attacker.hitbox.get_global_rect()
	var contact: Vector2 = strike.get_center().clamp(body.position, body.end)
	# Для удара по низкому ящику привязываемся к рисунку, а не к хёртбоксу в рост человека.
	if target is Breakable:
		contact.y = maxf(contact.y, target.global_position.y - (target as Breakable).data.body_size.y * 0.8)
	var burst := Node2D.new()
	add_child(burst)
	burst.global_position = contact
	burst.scale = Vector2(attacker.facing, 1.0) * (1.26 if attack.knockdown else 1.0)
	burst.rotation = -0.24 * attacker.facing
	burst.draw.connect(_draw_burst.bind(burst, blocked))
	var tween := burst.create_tween()
	tween.tween_method(_paint_burst.bind(burst), 0.0, 1.0, 0.24 if attack.knockdown else 0.18)
	tween.tween_callback(burst.queue_free)


## Первые кадры — вспышка, затем расходящиеся узкие осколки.
func _paint_burst(t: float, burst: Node2D) -> void:
	burst.modulate.a = 1.0 - t
	burst.queue_redraw()


func _draw_burst(burst: Node2D, blocked: bool) -> void:
	var t: float = 1.0 - burst.modulate.a
	if t >= 0.98:
		return
	var accent: Color = GUARD if blocked else FightPanel.GOLD
	var rim: Color = Color("#2852c8") if blocked else Color("#f04524")
	var progress: float = 1.0 - (1.0 - t) * (1.0 - t)
	if blocked:
		burst.draw_arc(Vector2.ZERO, 10.0 + progress * 38.0, 0, TAU, 32, Color(GUARD, 1.0 - t), 4.0, true)
	for i in SPARK.size():
		var direction := Vector2.from_angle(TAU * i / SPARK.size() + sin(i * 5.0) * 0.11)
		var normal := direction.orthogonal()
		var reach: float = 74.0 * SPARK[i]
		var tail: Vector2 = direction * reach * t
		var tip: Vector2 = direction * reach * (0.42 + 0.58 * progress)
		var side: Vector2 = normal * (1.0 - t) * (9.0 if i % 2 == 0 else 5.0)
		burst.draw_colored_polygon(PackedVector2Array([tail - side, tip, tail + side]), rim)
		burst.draw_colored_polygon(PackedVector2Array([tail - side * 0.55, tip, tail + side * 0.55]), accent)
	if t < 0.56:
		burst.draw_set_transform(Vector2.ZERO, t * 0.7, Vector2.ONE * (1.0 - t))
		burst.draw_colored_polygon(PackedVector2Array([Vector2(29, 0), Vector2(7, 6),
				Vector2(5, 18), Vector2(-5, 8), Vector2(-21, 13), Vector2(-10, -2),
				Vector2(-14, -16), Vector2(0, -9), Vector2(13, -25), Vector2(9, -6)]), PAPER)


func _on_pickup(data: PickupData, collector: Node2D) -> void:
	var cash: bool = data.kind == PickupData.Kind.SCORE
	var reward := Label.new()
	reward.text = "+%d" % data.amount
	if not cash and collector is Actor:
		var fighter := collector as Actor
		reward.text = "FULL HP" if fighter.health == fighter.stats.max_health else "+%d HP" % data.amount
	reward.add_theme_font_override("font", FightPanel.TITLE)
	reward.add_theme_font_size_override("font_size", 32)
	reward.add_theme_color_override("font_color", FightPanel.GOLD if cash else FightPanel.MINT)
	reward.add_theme_color_override("font_outline_color", INK)
	reward.add_theme_constant_override("outline_size", 8)
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reward)
	reward.global_position = collector.global_position - Vector2(reward.get_combined_minimum_size().x * 0.5, 208)
	var tween := reward.create_tween()
	tween.tween_property(reward, "position:y", reward.position.y - 45.0, 0.67).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(reward, "modulate:a", 0.0, 0.22).set_delay(0.45)
	tween.tween_callback(reward.queue_free)
