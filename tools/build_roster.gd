class_name BuildRoster
extends SceneTree
## Сборка атласов из исходных листов с альфа-каналом.
## Из корня выполнить --headless --script res://tools/build_roster.gd -- --pack,
## затем --headless --import и повторить первую команду без --pack.

const ROOT := "res://assets/sprites/roster/"
const TILE := Vector2i(512, 384)
const BOXES := {
	"warden": [
		Rect2i(28, 43, 187, 304),
		Rect2i(303, 38, 190, 306),
		Rect2i(554, 48, 210, 296),
		Rect2i(840, 45, 220, 300),
		Rect2i(27, 404, 188, 304),
		Rect2i(281, 417, 213, 290),
		Rect2i(528, 425, 300, 282),
		Rect2i(815, 433, 240, 273),
		Rect2i(23, 830, 214, 243),
		Rect2i(283, 778, 226, 295),
		Rect2i(559, 737, 229, 336),
		Rect2i(826, 860, 246, 213),
		Rect2i(8, 1140, 211, 273),
		Rect2i(240, 1206, 276, 205),
		Rect2i(519, 1332, 302, 85),
		Rect2i(845, 1215, 208, 197)
	],
	"bolt": [
		Rect2i(19, 38, 207, 317),
		Rect2i(311, 36, 184, 317),
		Rect2i(584, 40, 167, 315),
		Rect2i(875, 40, 195, 315),
		Rect2i(19, 414, 205, 302),
		Rect2i(278, 441, 212, 275),
		Rect2i(516, 457, 295, 259),
		Rect2i(838, 441, 229, 274),
		Rect2i(16, 854, 200, 198),
		Rect2i(228, 813, 252, 237),
		Rect2i(462, 844, 347, 207),
		Rect2i(829, 844, 230, 208),
		Rect2i(16, 1127, 208, 286),
		Rect2i(237, 1138, 284, 243),
		Rect2i(491, 1285, 342, 107),
		Rect2i(857, 1196, 212, 202)
	],
	"marsh": [
		Rect2i(40, 32, 177, 316),
		Rect2i(306, 34, 188, 313),
		Rect2i(594, 35, 158, 311),
		Rect2i(849, 35, 201, 312),
		Rect2i(18, 405, 184, 286),
		Rect2i(233, 415, 208, 275),
		Rect2i(455, 434, 343, 255),
		Rect2i(736, 442, 344, 248),
		Rect2i(22, 867, 184, 230),
		Rect2i(252, 795, 199, 302),
		Rect2i(525, 720, 193, 314),
		Rect2i(777, 891, 250, 206),
		Rect2i(15, 1158, 188, 271),
		Rect2i(236, 1180, 262, 249),
		Rect2i(502, 1342, 312, 87),
		Rect2i(857, 1226, 195, 202)
	],
	"vega": [
		Rect2i(32, 43, 191, 309),
		Rect2i(308, 41, 188, 313),
		Rect2i(578, 47, 187, 305),
		Rect2i(869, 48, 204, 304),
		Rect2i(32, 406, 194, 306),
		Rect2i(282, 409, 211, 302),
		Rect2i(533, 422, 268, 288),
		Rect2i(832, 421, 238, 288),
		Rect2i(34, 822, 164, 243),
		Rect2i(292, 754, 164, 311),
		Rect2i(516, 750, 291, 315),
		Rect2i(829, 792, 234, 271),
		Rect2i(15, 1121, 215, 291),
		Rect2i(262, 1163, 250, 243),
		Rect2i(509, 1309, 304, 94),
		Rect2i(854, 1196, 211, 214)
	],
	"hound": [
		Rect2i(25, 9, 431, 321),
		Rect2i(518, 54, 501, 260),
		Rect2i(1069, 43, 446, 281),
		Rect2i(16, 456, 439, 204),
		Rect2i(512, 377, 509, 245),
		Rect2i(1057, 433, 452, 228),
		Rect2i(21, 719, 447, 275),
		Rect2i(536, 751, 449, 237),
		Rect2i(1057, 756, 460, 235)
	],
	"squad": [
		Rect2i(96, 13, 123, 296),
		Rect2i(387, 22, 187, 285),
		Rect2i(686, 10, 192, 298),
		Rect2i(1003, 44, 292, 262),
		Rect2i(1376, 28, 168, 279),
		Rect2i(89, 335, 150, 298),
		Rect2i(379, 339, 209, 293),
		Rect2i(667, 343, 248, 290),
		Rect2i(974, 354, 303, 279),
		Rect2i(1354, 341, 202, 291),
		Rect2i(88, 657, 178, 304),
		Rect2i(371, 665, 209, 294),
		Rect2i(659, 671, 277, 287),
		Rect2i(985, 677, 309, 281),
		Rect2i(1363, 681, 228, 279)
	],
	"streetkit": [
		Rect2i(17, 66, 847, 262),
		Rect2i(910, 68, 847, 262),
		Rect2i(302, 446, 280, 421),
		Rect2i(950, 476, 761, 366)
	],
}
# Опора под корпусом, включая длинные выпады. Значения в пикселях от левой границы фигуры.
const PIVOTS := {
	"warden": [92, 98, 102, 113, 90, 109, 113, 95, 107, 117, 112, 104, 96, 123, 151, 99],
	"bolt": [102, 92, 94, 100, 104, 103, 152, 116, 92, 131, 174, 96, 102, 126, 171, 95],
	"marsh": [84, 86, 85, 93, 90, 124, 138, 139, 96, 107, 90, 82, 96, 127, 155, 95],
	"vega": [90, 91, 88, 101, 91, 92, 117, 110, 81, 82, 100, 99, 100, 128, 152, 105],
	"hound": [251, 268, 253, 249, 275, 251, 239, 244, 241],
	"squad": [62, 85, 99, 101, 89, 76, 99, 102, 115, 101, 65, 85, 89, 88, 97],
}
const HEIGHT := {"warden": 215, "bolt": 208, "marsh": 205, "vega": 194,
	"hound": 105, "stunner": 186, "grenadier": 190, "marksman": 178}
const CHIEF := {"idle": [0, 4], "walk": [1, 2, 3, 2], "attack": [4, 5, 6, 7, 4],
	"finish": [8, 9, 10, 11, 8, 4], "hurt": [12, 4], "knockdown": [12, 13, 14],
	"getup": [14, 15, 4], "defeat": [12, 13, 14]}
const UNIT := {"idle": [0], "walk": [0, 1, 0, 1], "attack": [0, 2, 3, 3, 0],
	"hurt": [4], "knockdown": [4], "getup": [4, 0]}
const DOG := {"idle": [0, 6], "walk": [1, 2, 5, 6], "attack": [3, 3, 4, 5, 6],
	"hurt": [6, 7], "knockdown": [6, 7, 8], "getup": [8, 7, 0]}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	var pack: bool = OS.get_cmdline_user_args().has("--pack")
	for id: String in BOXES:
		if pack:
			_pack(id)
		elif id == "squad":
			for i in 3:
				_frames(["stunner", "grenadier", "marksman"][i], id, UNIT, 5 * i)
		elif id != "streetkit":
			var poses: Dictionary = DOG if id == "hound" else CHIEF.duplicate()
			if id in ["bolt", "vega"]:
				poses["finish"] = [8, 9, 10, 11, 4]
			_frames(id, id, poses, 0)
	quit()


func _pack(id: String) -> void:
	var source := Image.load_from_file("res://docs/roster/" + id + ".png")
	var cells: Array = BOXES[id]
	var sheet := Image.create(TILE.x * 4, TILE.y * ceili(cells.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in cells.size():
		var box: Rect2i = cells[i]
		var pose := source.get_region(box)
		if id == "streetkit":
			var part: String = ["coupe", "wreck", "barrel", "fence"][i]
			_matte(pose, true)
			_save(pose, part)
			continue
		# На листе соседние позы порой занимают один и тот же столбец.
		var overlap: bool = false
		for other: Rect2i in cells:
			if box != other and box.intersects(other):
				overlap = true
		if overlap:
			_matte(pose, false)
		var base := Vector2i((i % 4) * TILE.x + TILE.x / 2, (floori(i / 4.0) + 1) * TILE.y - 3)
		var corner := base - Vector2i(PIVOTS[id][i], box.size.y)
		# Длинный хвост и нос собаки должны целиком оставаться внутри ячейки.
		corner.x = clampi(corner.x, (i % 4) * TILE.x, (i % 4 + 1) * TILE.x - box.size.x)
		sheet.blit_rect(pose, Rect2i(Vector2i.ZERO, box.size), corner)
	if id != "streetkit":
		_save(sheet, id)


func _save(pic: Image, id: String) -> void:
	pic.fix_alpha_edges()
	var err := pic.save_webp(ROOT + id + ".webp", true, 0.945)
	if err != OK:
		push_error(error_string(err))
		quit(1)
	print("Атлас ", id, " ", pic.get_size())


func _matte(pic: Image, prop: bool) -> void:
	# При перекрытии ячеек оставляем наибольший связный силуэт.
	var w := pic.get_width()
	var pixels := pic.get_data()
	var labels := PackedInt32Array()
	labels.resize(w * pic.get_height())
	var largest := 0
	var count := 0
	for p in labels.size():
		if prop:
			pixels[4 * p + 3] = roundi(255 * smoothstep(125.0, 224.0, pixels[4 * p + 3]))
			continue
		if labels[p] > 0 or pixels[4 * p + 3] < 101:
			continue
		var queue := PackedInt32Array([p])
		var cursor := 0
		labels[p] = p + 1
		while cursor < queue.size():
			var at := queue[cursor]
			cursor += 1
			for offset: int in [-w, w, -1, 1]:
				var j := at + offset
				if j < 0 or j >= labels.size() or abs(j % w - at % w) > 1:
					continue
				if labels[j] == 0 and pixels[j * 4 + 3] > 100:
					labels[j] = p + 1
					queue.append(j)
		if queue.size() > count:
			count = queue.size()
			largest = p + 1
	if not prop:
		for p in labels.size():
			if labels[p] != largest:
				pixels[p * 4 + 3] = 0
	pic.set_data(w, pic.get_height(), false, Image.FORMAT_RGBA8, pixels)


func _frames(id: String, source: String, clips: Dictionary, first: int) -> void:
	var atlas := load(ROOT + source + ".webp") as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var textures: Dictionary[int, AtlasTexture] = {}
	for clip: String in clips:
		frames.add_animation(clip)
		frames.set_animation_speed(clip, 2.2 if clip == "idle" else 7.0)
		frames.set_animation_loop(clip, clip in ["walk", "idle"])
		for cell: int in clips[clip]:
			var i: int = first + cell
			if not textures.has(i):
				var tex := AtlasTexture.new()
				tex.atlas = atlas
				tex.region = Rect2(Vector2(i % 4, floori(i / 4.0)) * Vector2(TILE), Vector2(TILE))
				tex.filter_clip = true
				textures[i] = tex
			frames.add_frame(clip, textures[i])
	var stand: Rect2i = BOXES[source][first]
	frames.set_meta("display_scale", float(HEIGHT[id]) / stand.size.y)
	frames.set_meta("sprite_offset", Vector2(0, 3.0 - TILE.y * 0.5))
	if ResourceSaver.save(frames, ROOT + id + ".tres") != OK:
		push_error("Не собраны кадры " + id)
		quit(1)
	print("Анимации ", id)
