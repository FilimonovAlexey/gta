class_name GameMenu
extends CanvasLayer
## Общая навигация для заставки, паузы и результата забега.
## Сама игра при открытом меню остаётся в дереве и полностью останавливается.

enum Page { CLOSED, TITLE, PAUSE, CONTROLS, AUDIO, LOST, FINISHED, RESTART, DIFFICULTY, LOCKER }

const POSTER: Texture2D = preload("res://assets/ui/title.png")
const ENDING: Texture2D = preload("res://assets/ui/ending.png")
const INK := FightPanel.INK
const GOLD := FightPanel.GOLD
const PAPER := FightPanel.PAPER
const PINK := FightPanel.PINK
const MINT := FightPanel.MINT
const TITLE := FightPanel.TITLE
const LABEL := FightPanel.LABEL
const WIDTH := 344.0

@export var title_screen: bool = false

var page: Page = Page.CLOSED
var _canvas := Node2D.new()
var _items: Array[String] = []
var _chosen: int = 0
var _from: int = 0
var _time: float = 0
var _start: Vector2
var _row_height: float
var _axis: int = 0
var _leaving: bool = false
var _pad: bool = false
var _preview: AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_canvas)
	_canvas.draw.connect(_draw_menu)
	_pad = not Input.get_connected_joypads().is_empty()
	if title_screen:
		if Game.direct_start:
			Game.load_level(Game.level_index)
			return
		Sound.enter("title")
		_open(Page.TITLE)
	else:
		_canvas.hide()
		set_process(false)


func finish_run(won: bool) -> void:
	_open(Page.FINISHED if won else Page.LOST)


func _process(delta: float) -> void:
	_time += delta
	_canvas.queue_redraw()


func _open(next: Page, initial: int = 0) -> void:
	page = next
	if _preview != null:
		_preview.visible = next == Page.LOCKER
	_chosen = initial
	_time = 0.0
	_canvas.visible = page != Page.CLOSED
	set_process(_canvas.visible)
	if not title_screen:
		get_tree().paused = _canvas.visible
		if not _canvas.visible:
			Game.menu_closed_frame = Engine.get_physics_frames()
			_axis = 0
		# Подсказки первого уровня и стрелка направления не дублируют навигацию в паузе.
		var hud := get_node_or_null("../Hud") as LevelHud
		if hud != null:
			hud.visible = not _canvas.visible and not hud.cinematic
	_start = Vector2(87, 353) if title_screen else Vector2(468, 278)
	_row_height = 57.0
	match page:
		Page.TITLE:
			_start.y = 304
			_row_height = 49.0
			_items = ["START GAME", "HOW TO PLAY", "AUDIO", "DIFFICULTY", "LOCKER", "LANGUAGE"]
			if not OS.has_feature("web"):
				_items.append("QUIT")
		Page.LOCKER:
			_start = Vector2(76, 245)
			_items.assign(BrawlProfile.SUITS)
			_items.append("BACK")
			_chosen = Game.profile.suit
			_update_preview()
		Page.DIFFICULTY:
			_items.clear()
			for mode in Game.RULES.modes:
				_items.append(mode.title)
			_chosen = Game.RULES.modes.find(Game.difficulty)
			_start.y = 273
		Page.PAUSE:
			_start.y = 253
			_items = ["RESUME", "HOW TO PLAY", "AUDIO", "RESTART RUN", "LANGUAGE", "MAIN MENU"]
		Page.CONTROLS:
			_items = ["BACK"]
			_start.y = 569
		Page.AUDIO:
			_items = ["MUSIC", "SOUND FX", "BACK"]
		Page.RESTART:
			_items = ["CANCEL", "RESTART RUN"]
			_start.y = 371
		Page.LOST:
			_items = ["PLAY AGAIN", "MAIN MENU"]
			_start.y = 392
		Page.FINISHED:
			_items = ["PLAY AGAIN", "MAIN MENU"]
			_start = Vector2(78, 502)
		Page.CLOSED:
			_items.clear()
	_canvas.queue_redraw()


func _back() -> void:
	match page:
		Page.CONTROLS, Page.AUDIO, Page.RESTART, Page.DIFFICULTY, Page.LOCKER:
			_open(Page.TITLE if title_screen else Page.PAUSE, _from)
		Page.PAUSE:
			_open(Page.CLOSED)
		Page.LOST, Page.FINISHED:
			_leaving = true
			Game.show_title()


func _activate() -> void:
	var option: String = _items[_chosen]
	Sound.effect(&"accept")
	if page == Page.LOCKER and option != "BACK":
		Game.profile.select(_chosen)
		return
	if page == Page.DIFFICULTY:
		Game.difficulty = Game.RULES.modes[_chosen]
		_back()
		return
	match option:
		"LANGUAGE":
			Game.profile.change_language("en" if Game.profile.language == "ru" else "ru")
			TranslationServer.set_locale(Game.profile.language)
		"LOCKER":
			_from = _chosen
			_open(Page.LOCKER)
		"DIFFICULTY":
			_from = _chosen
			_open(Page.DIFFICULTY)
		"START GAME", "PLAY AGAIN":
			_leaving = true
			Game.start_run(Game.first_level if page == Page.LOST else 0)
		"RESTART RUN":
			if page == Page.RESTART:
				_leaving = true
				Game.start_run(Game.first_level)
			else:
				_from = _chosen
				_open(Page.RESTART)
		"HOW TO PLAY", "AUDIO":
			_from = _chosen
			_open(Page.CONTROLS if option == "HOW TO PLAY" else Page.AUDIO)
		"RESUME", "CANCEL", "BACK":
			_back()
		"MUSIC":
			Sound.toggle_music()
		"SOUND FX":
			Sound.toggle_effects()
		"MAIN MENU":
			_leaving = true
			Game.show_title()
		"QUIT":
			get_tree().quit()


func _select(index: int) -> void:
	var new_choice: int = posmod(index, _items.size())
	if new_choice != _chosen:
		_chosen = new_choice
		if page == Page.LOCKER:
			_update_preview()
		Sound.effect(&"move")


func _input(event: InputEvent) -> void:
	if _leaving or event.is_echo():
		return
	if page == Page.FINISHED and _time < 1.65:
		# Не переносим последние нажатия серии на кнопку нового забега.
		return
	if page == Page.CLOSED:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_pad = event is InputEventJoypadButton
			_open(Page.PAUSE)
			Sound.effect(&"move")
		return
	if event is InputEventJoypadMotion:
		var stick := event as InputEventJoypadMotion
		if stick.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(stick.axis_value) < 0.3:
			_axis = 0
		elif absf(stick.axis_value) > 0.65 and _axis != signi(roundi(stick.axis_value)):
			_axis = signi(roundi(stick.axis_value))
			_pad = true
			_select(_chosen + _axis)
		return
	if event is InputEventMouse:
		var mouse := event as InputEventMouse
		var p: Vector2 = mouse.position - _start
		if p.x >= 0 and p.x < WIDTH and p.y >= 0 and p.y < _row_height * _items.size():
			_pad = false
			_select(floori(p.y / _row_height))
			if event is InputEventMouseButton and event.is_pressed() and mouse.button_mask & MOUSE_BUTTON_MASK_LEFT:
				get_viewport().set_input_as_handled()
				_activate()
		return
	if not event.is_pressed():
		return
	_pad = event is InputEventJoypadButton
	var button: int = (event as InputEventJoypadButton).button_index if _pad else -1
	get_viewport().set_input_as_handled()
	if button == JOY_BUTTON_DPAD_UP or event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		_select(_chosen - 1)
	elif button == JOY_BUTTON_DPAD_DOWN or event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		_select(_chosen + 1)
	elif button == JOY_BUTTON_A or event.is_action_pressed("ui_accept") or event.is_action_pressed("attack") or (
			_pad and event.is_action_pressed("pause") and page == Page.TITLE):
		_activate()
	elif button == JOY_BUTTON_B or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Sound.effect(&"move")
		_back()


func _draw_menu() -> void:
	if page == Page.CLOSED:
		return
	if page == Page.FINISHED:
		_draw_ending()
		return
	if title_screen:
		var zoom: float = 1.0 + 0.012 * (1.0 - cos(_time * 0.33))
		_canvas.draw_texture_rect(POSTER, Rect2(Vector2(900, 310) * (1.0 - zoom), Vector2(1280, 720) * zoom), false)
		if page == Page.TITLE:
			_logo()
		else:
			_canvas.draw_rect(Rect2(0, 0, 498, 720), Color(INK, 0.78))
	else:
		_canvas.draw_rect(Rect2(0, 0, 1280, 720), Color(0.018, 0.019, 0.09, 0.73))
		_stripe(Vector2(411, 111), 454, 516, PINK, 42)
		_stripe(Vector2(421, 101), 454, 520, INK, 42)
	if page == Page.LOCKER:
		_draw_locker()
	elif page != Page.TITLE:
		_heading()
	for i in _items.size():
		_row(i)
	var nav: String = tr("D-PAD    MOVE       A    SELECT" if _pad else "W / S    MOVE       ENTER    SELECT")
	if page != Page.TITLE:
		nav += "       " + tr("B    BACK" if _pad else "ESC    BACK")
	if not title_screen:
		_stripe(Vector2(437, 649), 404, 39, Color(INK, 0.9))
	_canvas.draw_string(LABEL, Vector2(87 if title_screen else 380, 676),
			nav, HORIZONTAL_ALIGNMENT_LEFT if title_screen else HORIZONTAL_ALIGNMENT_CENTER, 520,
			FightPanel.fit(LABEL, nav, 19, 398), PAPER)


func _draw_ending() -> void:
	_canvas.draw_texture_rect(ENDING, Rect2(0, 0, 1280, 720), false)
	var t: float = smoothstep(0.0, 0.7, _time)
	_canvas.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(675, 0), Vector2(567, 720), Vector2(0, 720)]),
			PackedColorArray([Color(INK, 0.98), Color(INK, 0.04), Color(INK, 0.2), Color(INK, 0.99)]))
	_canvas.draw_set_transform(Vector2(-110 * (1 - t), 0))
	_stripe(Vector2(75, 80), 235, 35, GOLD)
	_canvas.draw_string(LABEL, Vector2(94, 105), tr("MIAMI    /    06:14 AM"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, INK)
	_word(tr("FREEDOM"), Vector2(64, 235), FightPanel.fit(TITLE, tr("FREEDOM"), 118, 495), PAPER)
	_canvas.draw_string(LABEL, Vector2(78, 299), tr("The sirens fade behind her."), HORIZONTAL_ALIGNMENT_LEFT, -1, 31, PAPER)
	_canvas.draw_string(LABEL, Vector2(78, 337), tr("For the first time in years, she gets"), HORIZONTAL_ALIGNMENT_LEFT, -1, 29, PAPER)
	_canvas.draw_string(LABEL, Vector2(78, 373), tr("to choose where she goes next."), HORIZONTAL_ALIGNMENT_LEFT, -1, 29, PAPER)
	_canvas.draw_set_transform(Vector2.ZERO)
	if _time > 0.9:
		_draw_record(Vector2(78, 482))
		_canvas.draw_string(TITLE, Vector2(77, 451), tr("SCORE  %06d") % Game.score, HORIZONTAL_ALIGNMENT_LEFT, -1, 39, MINT)
		_canvas.draw_string(LABEL, Vector2(328, 450), tr("LIVES  %d") % Game.lives, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GOLD)
	if _time > 1.65:
		for i in _items.size():
			_row(i)
		_canvas.draw_string(LABEL, Vector2(81, 659), tr("THE END    /    MIAMI BRAWL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPER)
	_canvas.draw_rect(Rect2(0, 0, 1280, 720), Color(INK, 1.0 - t))


func _logo() -> void:
	_canvas.draw_set_transform(Vector2(82, 87 + 2.8 * sin(_time * 1.8)), -0.089)
	_stripe(Vector2(-41, 121), 541, 80, PINK, 61)
	_stripe(Vector2(6, 205), 350, 5, GOLD, 14)
	for i in 3:
		_stripe(Vector2(329 + i * 21, 57), 13, 35, GOLD, 12)
	_word("MIAMI", Vector2(35, 83), 133, MINT)
	_word("BRAWL", Vector2(-4, 208), 166, GOLD)
	_canvas.draw_set_transform(Vector2.ZERO)


func _word(text: String, at: Vector2, size: int, color: Color) -> void:
	_canvas.draw_string_outline(TITLE, at + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 18, INK)
	_canvas.draw_string(TITLE, at + Vector2(1, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PINK)
	_canvas.draw_string(TITLE, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _heading() -> void:
	var x: float = 76 if title_screen else 468
	var text: String
	match page:
		Page.PAUSE:
			text = "PAUSED"
			_canvas.draw_string(LABEL, Vector2(x + 221, 211), tr(Game.difficulty.title), HORIZONTAL_ALIGNMENT_RIGHT, 119, 24, MINT)
		Page.DIFFICULTY:
			text = "DIFFICULTY"
			var mode: DifficultyProfile = Game.RULES.modes[_chosen]
			var detail: String = tr("%d LIVES     /     %d%% DAMAGE TAKEN") % [mode.lives, roundi(mode.damage_scale * 100)]
			_canvas.draw_string(TITLE, Vector2(x, 488), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GOLD)
			var hint: String = "One attacker at a time." if mode.attackers == 1 else "Two attackers can close in at once."
			_canvas.draw_string(LABEL, Vector2(x, 524), tr(hint), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, PAPER)
		Page.AUDIO:
			text = "AUDIO"
		Page.RESTART:
			text = "RESTART?"
			_canvas.draw_string(LABEL, Vector2(x - 10, 309), tr("All progress in this run will be lost."),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 23, PAPER)
		Page.LOST:
			text = "GAME OVER"
			_draw_record(Vector2(x, 379))
			_canvas.draw_string(LABEL, Vector2(x, 303), tr("STAGE  %02d") % (Game.level_index + 1),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 26, MINT)
			_canvas.draw_string(TITLE, Vector2(x, 351), tr("SCORE   %06d") % Game.score,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 41, GOLD)
		Page.CONTROLS:
			text = "HOW TO PLAY"
			var keys: Array[String] = ["WASD", "J", "K", "K  J", "L", "U", "J  U", "J  J  U",
					"HOLD U", "I  J", "K  U  J/U", "O", "ESC"]
			if _pad:
				keys = ["STICK", "X", "A", "A  X", "Y", "B", "X  B", "X  X  B",
						"HOLD B", "LB  X", "A  B  X/B", "RB", "START"]
			var actions: Array[String] = ["MOVE", "HIT / PICK UP / USE", "JUMP", "JUMP KICK", "DODGE / ESCAPE STUN",
					"THROW UP CLOSE / LUNGE", "SWEEP BOTH SIDES", "SHIELD BREAKER",
					"GRAB / TURN / RELEASE TO THROW", "PARRY THEN COUNTER", "AIR COMBO   /   KICK OR SLAM", "NOVA AT FULL ENERGY", "PAUSE"]
			for i in keys.size():
				var at := Vector2(x - 14, 251 + 24 * i)
				var key := tr(keys[i])
				var action := tr(actions[i])
				_canvas.draw_string(TITLE, at, key, HORIZONTAL_ALIGNMENT_LEFT, -1, FightPanel.fit(TITLE, key, 23, 82), MINT)
				_canvas.draw_string(LABEL, at + Vector2(91, 0), action, HORIZONTAL_ALIGNMENT_LEFT, -1, FightPanel.fit(LABEL, action, 21, 302), PAPER)
			_canvas.draw_string(LABEL, Vector2(x - 14, 561), tr("Jump kicks and uppercuts break shields."),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	_word(tr(text), Vector2(x, 216), FightPanel.fit(TITLE, tr(text), 71, 355), PAPER)


func _row(i: int) -> void:
	var selected: bool = i == _chosen
	var origin := _start + Vector2((9.0 if selected else 0.0), i * _row_height)
	var height: float = _row_height - 7 if page == Page.TITLE else 47.0
	var tint: Color = INK if selected else PAPER
	if selected:
		_stripe(origin + Vector2(-4, 4), WIDTH, height, PINK)
	_stripe(origin, WIDTH, height, GOLD if selected else Color("#211d39"))
	origin.y += (height - 47) / 2
	if selected:
		var mark := origin + Vector2(-19 + 4 * sin(6 * _time), 23)
		_canvas.draw_colored_polygon(PackedVector2Array([mark + Vector2(-11, -14), mark + Vector2(6, 0),
				mark + Vector2(-14, 14)]), MINT)
	var item: String = _items[i]
	if page == Page.LOCKER and item != "BACK":
		var status: String = "EQUIPPED" if Game.profile.suit == i else ("USE" if Game.profile.unlocked(i) else "LOCKED")
		_canvas.draw_string(LABEL, origin + Vector2(210, 32), tr(status), HORIZONTAL_ALIGNMENT_RIGHT, 107, 22, tint if selected else MINT)
	var width: float = 188 if page == Page.LOCKER or item == "DIFFICULTY" else WIDTH - 48
	var caption := tr(item)
	_canvas.draw_string(TITLE, origin + Vector2(22, 34), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, FightPanel.fit(TITLE, caption, 31, width), tint)
	if item == "LANGUAGE":
		var language: String = "РУССКИЙ" if Game.profile.language == "ru" else "ENGLISH"
		_canvas.draw_string(LABEL, origin + Vector2(166, 32), language, HORIZONTAL_ALIGNMENT_RIGHT, 152, 24, tint if selected else MINT)
	if item == "DIFFICULTY":
		_canvas.draw_string(LABEL, origin + Vector2(202, 32), tr(Game.difficulty.title), HORIZONTAL_ALIGNMENT_RIGHT, 116, 24, tint if selected else MINT)
	if item in ["MUSIC", "SOUND FX"]:
		var enabled: bool = Sound.music_enabled if item == "MUSIC" else Sound.effects_enabled
		_canvas.draw_string(LABEL, origin + Vector2(WIDTH - 90, 33), tr("ON" if enabled else "OFF"),
				HORIZONTAL_ALIGNMENT_RIGHT, 68, 26, tint)


func _draw_record(at: Vector2) -> void:
	var profile := Game.profile
	if not profile.active:
		return
	var label: String = "NEW BEST" if profile.new_record else "BEST"
	var mode: String = Game.difficulty.title
	_canvas.draw_string(LABEL, at, "%s   /   %s   %06d" % [tr(mode), tr(label), profile.best.get(mode, 0)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MINT)


func _update_preview() -> void:
	if _preview == null:
		_preview = AnimatedSprite2D.new()
		_preview.sprite_frames = load("res://assets/sprites/heroine/heroine.tres") as SpriteFrames
		_preview.position = Vector2(581, 338)
		var mat := ShaderMaterial.new()
		mat.shader = Actor.FLASH_SHADER
		_preview.material = mat
		_canvas.add_child(_preview)
		_preview.play(&"idle")
	var suit: int = _chosen if _chosen < BrawlProfile.SUITS.size() else Game.profile.suit
	(_preview.material as ShaderMaterial).set_shader_parameter("suit", suit)


func _draw_locker() -> void:
	var profile := Game.profile
	_canvas.draw_rect(Rect2(0, 0, 1280, 720), Color(INK, 0.89))
	_stripe(Vector2(482, 141), 211, 416, PINK, 60)
	_stripe(Vector2(472, 130), 210, 416, Color("#303559"), 60)
	_word(tr("LOCKER"), Vector2(71, 139), FightPanel.fit(TITLE, tr("LOCKER"), 96, 370), PAPER)
	_canvas.draw_string(LABEL, Vector2(78, 213), tr("OUTFITS     /     %d OF %d") % [_unlocked_suits(), BrawlProfile.SUITS.size()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MINT)
	if _chosen < BrawlProfile.SUITS.size():
		var caption: String = "Equipped for the next run." if _chosen == profile.suit else "Select to equip."
		if not profile.unlocked(_chosen):
			caption = BrawlProfile.ACHIEVEMENTS[BrawlProfile.REQUIREMENTS[_chosen]][1]
		_canvas.draw_string(LABEL, Vector2(79, 581), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, GOLD)
	_canvas.draw_string(TITLE, Vector2(778, 100), tr("BEST SCORES"), HORIZONTAL_ALIGNMENT_LEFT, -1, 37, GOLD)
	for i in BrawlProfile.MODES.size():
		var mode: String = BrawlProfile.MODES[i]
		var pos := Vector2(781 + i * 146, 142)
		_canvas.draw_string(LABEL, pos, tr(mode), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MINT)
		_canvas.draw_string(TITLE, pos + Vector2(0, 38), "%06d" % profile.best.get(mode, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 35, PAPER)
	_canvas.draw_string(TITLE, Vector2(778, 251), tr("ACHIEVEMENTS    %d / %d") % [profile.badges.size(), BrawlProfile.ACHIEVEMENTS.size()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 37, GOLD)
	for i in BrawlProfile.ACHIEVEMENTS.size():
		var row: Array = BrawlProfile.ACHIEVEMENTS[i]
		var won: bool = profile.badges.has(i)
		var pos := Vector2(814, 303 + i * 60)
		_stripe(pos - Vector2(32, 17), 15, 17, MINT if won else Color("#655978"), 5)
		_canvas.draw_string(TITLE, pos, tr(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, MINT if won else PAPER)
		_canvas.draw_string(LABEL, pos + Vector2(0, 23), tr(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#c3c7da"))


func _unlocked_suits() -> int:
	var count: int = 0
	for i in BrawlProfile.SUITS.size():
		if Game.profile.unlocked(i):
			count += 1
	return count


func _stripe(at: Vector2, w: float, h: float, tint: Color, skew: float = 12) -> void:
	_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(skew, 0), at + Vector2(w + skew, 0),
			at + Vector2(w, h), at + Vector2(0, h)]), tint)
