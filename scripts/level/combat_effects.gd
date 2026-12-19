class_name CombatEffects
extends Node2D
## Эффекты живут в мировых координатах и исчезают независимо от цели.
## У каждой вспышки свой холст. Когда попаданий нет, рисовать нечего.

const GUARD := Color("#4db4ff")
const INK := FightPanel.INK
const PAPER := FightPanel.PAPER
const STYLE: ImpactStyle = preload("res://data/impacts.tres")

var _slow_left: float
var _cooldown: float
var _normal_speed: float
var _words := CanvasLayer.new()
var _word_cooldown: float
const SPARK := [1.25, 0.6, 0.92, 0.45, 0.8, 1.06, 0.48, 0.78, 1.14, 0.61, 0.89]


func _ready() -> void:
	_words.name = "ImpactWords"
	_words.layer = 2
	add_child(_words)
	Events.hit_landed.connect(_on_hit)
	Events.pickup_collected.connect(_on_pickup)
	Events.glass_broken.connect(_on_glass)


func _physics_process(delta: float) -> void:
	var real_delta: float = delta / Engine.time_scale
	_word_cooldown = maxf(0, _word_cooldown - delta)
	_cooldown = maxf(0, _cooldown - real_delta)
	if _slow_left > 0:
		_slow_left -= real_delta
		if _slow_left <= 0:
			Engine.time_scale = _normal_speed


func _exit_tree() -> void:
	if _slow_left > 0:
		Engine.time_scale = _normal_speed


func _heavy(contact: Vector2, knockout: bool) -> void:
	var camera := get_viewport().get_camera_2d() as BeatCamera
	if camera != null:
		camera.shake(STYLE.knockout if knockout else STYLE.impact, STYLE.shake_duration)
	var pulse := Node2D.new()
	add_child(pulse)
	pulse.global_position = contact
	pulse.draw.connect(_draw_pulse.bind(pulse, knockout))
	var tween := pulse.create_tween()
	tween.tween_method(_paint_burst.bind(pulse), 0.0, 1.0, 0.36)
	tween.tween_callback(pulse.queue_free)
	if knockout and _cooldown <= 0.0 and _slow_left <= 0.0:
		_normal_speed = Engine.time_scale
		Engine.time_scale = _normal_speed * STYLE.time_scale
		_slow_left = STYLE.slow_duration
		_cooldown = STYLE.slow_interval
		Sound.effect(&"finish", -3)


func _draw_pulse(pulse: Node2D, knockout: bool) -> void:
	var t: float = 1 - pulse.modulate.a
	if t > 0.98:
		return
	var radius: float = lerpf(22, 151 if knockout else 116, sqrt(t))
	pulse.draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(PAPER, 0.78), 5 * (1 - t) + 1, true)
	for i in 15:
		var d := Vector2.from_angle(TAU * i / 15)
		var a := d * radius
		var end := a + d * (1 - t) * (48 + i * 29 % 70)
		var edge := d.orthogonal() * (4 + i % 3)
		pulse.draw_colored_polygon(PackedVector2Array([a - edge, a + edge, end]), FightPanel.PINK if knockout else FightPanel.MINT)


func _on_glass(at: Vector2, width: float) -> void:
	var glass := Node2D.new()
	add_child(glass)
	glass.global_position = at
	glass.draw.connect(_draw_glass.bind(glass, width))
	var tween := glass.create_tween()
	tween.tween_method(_paint_burst.bind(glass), 0.0, 1.0, STYLE.shard_duration)
	tween.tween_callback(glass.queue_free)


func _draw_glass(glass: Node2D, width: float) -> void:
	var t: float = 1.0 - glass.modulate.a
	for i in (32 if width > 50 else 15):
		var dx: float = sin(i * 14.87)
		var p := Vector2(dx * (width * 0.38 + t * 90), t * (315 * t - 60 - (i * 67) % 201))
		glass.draw_set_transform(p, i + t * dx * TAU)
		glass.draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(4, 2), Vector2(i % 7, -14)]),
				PAPER if i % 3 == 0 else StreetArt.ICE)


func _impact_word(attacker: Actor, target: Actor, attack: AttackData, blocked: bool) -> void:
	if _word_cooldown > 0 or target is Breakable:
		return
	var word := ""
	var color := FightPanel.GOLD
	if blocked and target is Player:
		word = "PARRY!"
		color = FightPanel.MINT
	elif not blocked and attacker is Player:
		match attack.name:
			"riposte", "knee", "club":
				word = "KRAK!"
			"nova":
				word = "BOOM!"
				color = FightPanel.MINT
			"throw", "drop", "collision":
				word = "SLAM!"
			"breaker", "uppercut", "drive":
				word = "POW!"
			"jump_kick", "sweep":
				word = "WHAM!"
	if word.is_empty():
		return
	var at: Vector2 = target.get_global_transform_with_canvas().origin
	at.y += target.stats.hurtbox_rect.position.y - target.height - 49
	at.x += 66 * attacker.facing
	at = at.clamp(Vector2(146, 204), Vector2(1134, 540))
	var bubble := ComicImpact.new()
	_words.add_child(bubble)
	bubble.pop(word, at, color, STYLE.word_duration, 0.72, attacker.facing)
	_word_cooldown = STYLE.word_interval


func _on_hit(attacker: Actor, target: Actor, attack: AttackData, blocked: bool) -> void:
	if target is Commander and not target.is_alive() and attacker is Player and attacker.is_alive():
		# Сценой завершения дуэли управляет LevelDirector.
		for bubble in _words.get_children():
			bubble.queue_free()
		return
	_impact_word(attacker, target, attack, blocked)
	var body: Rect2 = target.hurtbox.get_global_rect()
	var strike: Rect2 = attacker.hitbox.get_global_rect()
	var contact: Vector2 = strike.get_center().clamp(body.position, body.end)
	if attack.name in ["collision", "bottle"]:
		contact = body.get_center()
	if not blocked and not target is Breakable:
		var ko: bool = target is Enemy and not target.is_alive()
		if ko or attack.knockdown or attack.name in ["club", "drive"]:
			_heavy(contact, ko)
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
	if data.is_weapon():
		reward.text = tr(data.display_name)
	elif not cash and collector is Actor:
		var fighter := collector as Actor
		reward.text = tr("FULL HP") if fighter.health == fighter.stats.max_health else tr("+%d HP") % data.amount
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
