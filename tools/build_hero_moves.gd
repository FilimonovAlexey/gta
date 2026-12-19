class_name BuildHeroMoves
extends SceneTree
## Листы находятся вне импорта в docs/heroine. Порядок сборки указан в README этой папки.
## Размер, опора и масштаб совпадают с основным набором героини, включая UV костюмов.

const ROOT := "res://assets/sprites/heroine/techniques/"
const BOXES := {
	"finish": [
		Rect2i(80, 30, 143, 301), Rect2i(333, 39, 144, 289), Rect2i(596, 67, 165, 263), Rect2i(856, 40, 161, 289),
		Rect2i(54, 393, 182, 328), Rect2i(314, 348, 154, 370), Rect2i(594, 408, 144, 310), Rect2i(848, 415, 175, 304),
		Rect2i(67, 769, 149, 300), Rect2i(304, 779, 218, 289), Rect2i(601, 764, 153, 301), Rect2i(856, 759, 144, 305),
		Rect2i(21, 1118, 250, 299), Rect2i(305, 1115, 240, 302), Rect2i(593, 1112, 139, 305), Rect2i(850, 1123, 164, 294)
	],
	"grip": [
		Rect2i(67, 27, 149, 320), Rect2i(294, 36, 206, 311), Rect2i(540, 46, 262, 301), Rect2i(809, 55, 225, 293),
		Rect2i(39, 390, 198, 313), Rect2i(311, 397, 185, 306), Rect2i(578, 410, 179, 293), Rect2i(836, 457, 190, 246),
		Rect2i(46, 811, 185, 244), Rect2i(299, 774, 172, 281), Rect2i(545, 750, 229, 305), Rect2i(789, 754, 283, 301),
		Rect2i(45, 1106, 199, 319), Rect2i(321, 1103, 163, 322), Rect2i(566, 1096, 175, 327), Rect2i(823, 1113, 184, 311)
	],
	"guard": [
		Rect2i(71, 22, 151, 326), Rect2i(340, 34, 153, 314), Rect2i(610, 34, 154, 314), Rect2i(881, 33, 154, 315),
		Rect2i(68, 389, 175, 321), Rect2i(339, 388, 196, 322), Rect2i(608, 387, 160, 323), Rect2i(881, 384, 154, 326),
		Rect2i(41, 779, 188, 276), Rect2i(306, 766, 188, 289), Rect2i(585, 755, 178, 300), Rect2i(818, 761, 241, 294),
		Rect2i(18, 1127, 234, 305), Rect2i(301, 1136, 207, 296), Rect2i(588, 1120, 185, 312), Rect2i(874, 1109, 167, 323)
	],
	"nova": [
		Rect2i(69, 27, 153, 324), Rect2i(331, 46, 162, 305), Rect2i(595, 75, 167, 274), Rect2i(862, 103, 165, 246),
		Rect2i(59, 430, 169, 282), Rect2i(305, 409, 200, 305), Rect2i(574, 402, 201, 312), Rect2i(845, 374, 201, 340),
		Rect2i(58, 752, 185, 320), Rect2i(309, 805, 189, 263), Rect2i(569, 817, 190, 250), Rect2i(859, 744, 179, 328),
		Rect2i(45, 1114, 181, 309), Rect2i(305, 1165, 194, 258), Rect2i(562, 1200, 198, 220), Rect2i(839, 1172, 176, 251)
	],
}

# Горизонтальные опоры относительно левого края позы. Удары ногой держим над опорной стопой.
const PIVOTS := {
	"finish": [71, 72, 83, 80, 82, 82, 72, 84, 70, 90, 57, 57, 84, 70, 52, 77],
	"grip": [73, 88, 103, 106, 97, 90, 84, 87, 91, 83, 87, 106, 94, 61, 51, 91],
	"guard": [73, 73, 73, 73, 79, 77, 78, 74, 88, 92, 89, 119, 118, 102, 88, 79],
	"nova": [74, 77, 80, 81, 84, 107, 102, 104, 91, 96, 93, 87, 85, 88, 93, 87],
}
const STANDING := {"finish": 301, "grip": 320, "guard": 326, "nova": 324}
const CLIPS := {
	"grip": {
		"grab": [3, 4, 5, 4],
		"throw": [0, 1, 2, 3, 10, 11, 15, 0],
		"heave": [6, 7, 8, 9, 10, 11, 15, 0],
		"knee": [4, 12, 13, 14, 13, 12, 15],
	},
	"guard": {
		"parry": [0, 1, 2, 3, 4],
		"deflect": [4, 5, 6, 7],
		"riposte": [8, 9, 10, 11, 12, 13, 14, 15],
	},
	"nova": {
		"nova": [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 9, 11],
		"dive": [12, 13],
		"drop": [13, 14, 15, 11],
	},
	"finish": {
		"last_fist": [0, 1, 2, 3, 4, 5, 6, 7],
		"last_kick": [8, 9, 10, 11, 12, 13, 14, 15],
	},
}


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--pack"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
		for sheet: String in BOXES:
			if not _pack(sheet):
				quit(1)
				return
		print("Нарезано 64 позы героини")
		quit()
		return
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for sheet: String in CLIPS:
		for clip: String in CLIPS[sheet]:
			frames.add_animation(clip)
			frames.set_animation_loop(clip, clip == "grab")
			frames.set_animation_speed(clip, 5.0 if clip == "grab" else 16.0)
			for index: int in CLIPS[sheet][clip]:
				var tex := load(_path(sheet, index)) as Texture2D
				if tex == null:
					push_error("Отсутствует кадр " + _path(sheet, index))
					quit(1)
					return
				frames.add_frame(clip, tex)
	var result := ResourceSaver.save(frames, ROOT + "techniques.tres")
	print("Анимации героини ", frames.get_animation_names().size(), " / ", error_string(result))
	quit(0 if result == OK else 1)


func _path(sheet: String, i: int) -> String:
	return ROOT + "%s_%02d.webp" % [sheet, i + 1]


func _pack(sheet: String) -> bool:
	var source := Image.load_from_file("res://docs/heroine/" + sheet + ".png")
	if source == null:
		return false
	var ratio: float = 354.0 / STANDING[sheet]
	for i in 16:
		var bounds: Rect2i = BOXES[sheet][i]
		var pose := source.get_region(bounds.grow(2))
		var pixels := pose.get_data()
		# Устраняем остатки почти прозрачного фона, сохраняя сглаживание контура.
		for j in range(3, pixels.size(), 4):
			pixels[j] = roundi(255 * smoothstep(30, 236, pixels[j]))
		pose.set_data(pose.get_width(), pose.get_height(), false, Image.FORMAT_RGBA8, pixels)
		pose.fix_alpha_edges()
		pose.resize(roundi(pose.get_width() * ratio), roundi(pose.get_height() * ratio), Image.INTERPOLATE_LANCZOS)
		var frame := Image.create(640, 448, false, Image.FORMAT_RGBA8)
		var at := Vector2i(320 - roundi((PIVOTS[sheet][i] + 2) * ratio), 442 - pose.get_height())
		if not Rect2i(Vector2i.ZERO, frame.get_size()).encloses(Rect2i(at, pose.get_size())):
			push_error("Поза за краем кадра " + _path(sheet, i))
			return false
		frame.blit_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), at)
		if frame.save_webp(_path(sheet, i), true, 0.96) != OK:
			push_error("Не записан кадр " + _path(sheet, i))
			return false
	return true
