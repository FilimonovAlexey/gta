"""Генератор data/levels/<уровень>.tres для пяти уровней сюжета (этап 6.0).

Запуск: python3 tools/make_levels.py — перезаписывает все пять файлов.
Таблицы ENCOUNTERS и PROP_SPOTS задают ход каждой главы.
walk_top берётся из tools/floor_lines.json (линия пола main_a, пишет process_backgrounds.py) + FLOOR_MARGIN.
"""
import json
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
FLOOR_LINES = os.path.join(ROOT, "tools", "floor_lines.json")

## Насколько ниже линии пола начинается полоса ходьбы, px.
FLOOR_MARGIN = 15.0
DEFAULT_WALK = (430.0, 680.0)

# Стили плейсхолдера (BackgroundLayerData.PlaceholderStyle).
SKY, FAR, MID, STREET, FRONT, NONE, SOLID, PLAIN = range(8)
LEFT, RIGHT = 0, 1

# Позиции остановок и состав групп задаются для каждой улицы отдельно.
# Элемент встречи задаёт врага, сторону, глубину, задержку выхода в секундах.
ENEMIES = {name: f"res://data/enemies/{name}.tres"
           for name in ("patrol", "bike", "riot", "bruiser", "ranger", "vice",
                        "hound", "stunner", "grenadier", "marksman")}
PROPS = {name: f"res://data/props/{name}.tres"
         for name in ("crate", "trash_bin", "newspaper_box", "supplies", "locker", "cooler", "window",
                      "barrel", "fence", "car")}
CHIEFS = {"cellblock": "warden", "yard": "bolt", "everglades": "marsh", "ocean_drive": "vega"}


def left(enemy: str, depth: float, delay: float = 0.0) -> tuple:
    return enemy, LEFT, depth, delay


def right(enemy: str, depth: float, delay: float = 0.0) -> tuple:
    return enemy, RIGHT, depth, delay


# Последний бой в порту задаётся отдельным ресурсом командира.
ENCOUNTERS = {
    "cellblock": [
        (900, [[right("patrol", .5)]]),
        (1980, [[right("patrol", .2), left("patrol", .75, 1.1)]]),
        (3040, [[right("bruiser", .54)], [left("patrol", .3)]]),
        (4070, [[right("stunner", .36), left("patrol", .78, 1.75)]]),
        (5110, [[right("patrol", .8), right("patrol", .28, .6)],
                [left("bruiser", .5)]])
    ],
    "yard": [
        (1240, [[left("bike", .65), right("bike", .24, .85)]]),
        (2720, [[right("riot", .55)]]),
        (3730, [[right("hound", .24), left("patrol", .82, 1.45)], [right("riot", .6)]]),
        (4750, [[left("bruiser", .35), left("stunner", .72, .8), right("hound", .5, 1.75)]]),
        (5880, [[right("riot", .6), left("bike", .22, 1.2)],
                [right("bruiser", .17)]])
    ],
    "everglades": [
        (1010, [[right("ranger", .34)], [left("ranger", .75)]]),
        (2290, [[left("ranger", .18), right("hound", .87, .52)]]),
        (3390, [[right("grenadier", .15), right("ranger", .88, 2.2)], [left("bruiser", .55)]]),
        (4670, [[left("riot", .68), right("ranger", .26, .52), left("grenadier", .15, 1.35)]]),
        (6120, [[left("bike", .34), right("bike", .72, .27)],
                [left("ranger", .2)]])
    ],
    "ocean_drive": [
        (1090, [[left("vice", .7)], [right("bike", .31)]]),
        (2150, [[right("bike", .19), left("vice", .7, .33), right("bike", .6, 1.7)]]),
        (3380, [[right("marksman", .14), left("vice", .85, 1.85)]]),
        (4340, [[right("bruiser", .4), left("stunner", .65, .26)], [left("vice", .14)]]),
        (5460, [[right("riot", .55), right("vice", .18, .85), left("marksman", .76, 1.35)]]),
        (6820, [[left("patrol", .2), right("bruiser", .74, .85)],
                [right("vice", .45)]])
    ],
    "port": [
        (1060, [[right("bruiser", .56), left("ranger", .16, .57)]]),
        (2290, [[left("riot", .74), right("hound", .22, .65)], [right("stunner", .55)]]),
        (3370, [[right("marksman", .19), left("bruiser", .7, .6), right("vice", .88, 1.35)]]),
        (4340, [[right("riot", .3), left("grenadier", .76, .84)],
                [left("vice", .18), right("bruiser", .64, .65)]])
    ],
}
PORT_ARENA = 5260
# Третий параметр указывает на ящик с гарантированным лечением.
PROP_SPOTS = {
    "cellblock": [(554, .48), (1330, .76), (2570, .22, "supplies"), (3610, .79), (4580, .21, "supplies")],
    "yard": [(755, .9), (1725, .18), (2270, .77, "supplies"), (3190, .27), (4170, .85), (5270, .51, "supplies")],
    "everglades": [(570, .13), (1590, .85), (2750, .28, "supplies"), (3990, .8), (5250, .38, "supplies"), (5730, .87)],
    "ocean_drive": [(782, .77), (1610, .23), (2640, .65, "supplies"), (3840, .16), (4820, .85), (5960, .26, "supplies"), (6390, .72)],
    "port": [(663, .8), (1750, .24, "supplies"), (2860, .88), (3800, .29), (4770, .52, "supplies")],
}


# Уровни по сюжету. placeholders: (sky, far, mid, main, front) — (стиль, цвет).
GEAR = {
    "cellblock": [(710, .18, "locker"), (1790, .5, "cooler"), (4310, .65, "locker"),
                  (3230, .10, "fence")],
    "yard": [(537, .52, "cooler"), (1930, .6, "locker"), (5010, .16, "locker"),
             (2550, .2, "fence"), (3910, .12, "fence"), (4510, .56, "barrel")],
    "everglades": [(810, .65, "locker"), (1930, .19, "cooler"), (4340, .32, "cooler"),
                   (2360, .52, "barrel"), (3490, .05, "car"), (4540, .78, "barrel"),
                   (4705, .7, "barrel")],
    "ocean_drive": [(520, .04, "window"), (2040, .55, "locker"), (3030, .04, "window"),
                    (4630, .04, "window"), (5720, .78, "locker"), (2210, .08, "car"),
                    (4050, .62, "barrel"), (5230, .07, "car")],
    "port": [(458, .38, "cooler"), (2070, .58, "locker"), (4030, .86, "locker"),
             (1540, .76, "barrel"), (2490, .08, "car"), (3200, .46, "fence"),
             (4270, .22, "barrel")],
}

LEVELS = [
    {"id": "cellblock", "name": "CELLBLOCK", "boss": False, "props": ("crate", "trash_bin"),
     "main": ["escape_a.png", "escape_b.png", "escape_c.png"],
     "placeholders": [(SOLID, "141c1f"), (NONE, "1b2a2c"), (NONE, "2a3b3d"), (PLAIN, "4f7575"), (NONE, "0b1012")]},
    {"id": "yard", "name": "THE YARD", "boss": False, "props": ("crate", "trash_bin"),
     "placeholders": [(SOLID, "0d1228"), (NONE, "1a2238"), (NONE, "2b3348"), (PLAIN, "5a5f55"), (NONE, "0b0d14")]},
    {"id": "everglades", "name": "EVERGLADES", "boss": False, "props": ("crate", "trash_bin"),
     "placeholders": [(SOLID, "2d4a3e"), (NONE, "23402f"), (NONE, "2f5238"), (PLAIN, "4a4a48"), (NONE, "0f1a12")]},
    {"id": "ocean_drive", "name": "OCEAN DRIVE", "boss": False, "props": ("newspaper_box", "trash_bin"),
     "placeholders": [(SKY, "2a1446"), (FAR, "4a2370"), (MID, "6b338c"), (STREET, "dba8b8"), (NONE, "1f0f2e")]},
    {"id": "port", "name": "THE PORT", "boss": True, "props": ("crate", "trash_bin"),
     "placeholders": [(SOLID, "f2a477"), (NONE, "c98a6a"), (NONE, "8a6a60"), (PLAIN, "7a7a80"), (NONE, "1a1a22")]},
]


def color(hex6: str) -> str:
    r, g, b = (int(hex6[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.3f}, {g:.3f}, {b:.3f}, 1)"


def strings(items: list[str]) -> str:
    return "Array[String]([" + ", ".join(f'"{s}"' for s in items) + "])"


def build(level: dict, floor_lines: dict) -> str:
    lid = level["id"]
    base = f"res://assets/backgrounds/{lid}/"
    line = floor_lines.get(lid)
    walk_top, walk_bottom = (line + FLOOR_MARGIN, 695.0) if line else DEFAULT_WALK
    ext = [("Script", "res://scripts/level/level_data.gd", "1_level"),
           ("Script", "res://scripts/level/level_segment.gd", "2_segment"),
           ("Script", "res://scripts/level/wave_data.gd", "3_wave"),
           ("Script", "res://scripts/level/wave_spawn.gd", "4_spawn"),
           ("Script", "res://scripts/level/background_layer_data.gd", "5_layer"),
           ("Script", "res://scripts/level/prop_placement.gd", "6_placement")]
    segments = ENCOUNTERS[lid]
    arena_x = PORT_ARENA if level["boss"] else segments[-1][0]
    assert all(a[0] < b[0] for a, b in zip(segments, segments[1:]))
    assert not level["boss"] or segments[-1][0] < arena_x
    ext.append(("Resource", f"res://data/challenges/{lid}.tres", "7_rules"))
    ids = {}
    objects = [*level["props"], "supplies", *dict.fromkeys(spot[2] for spot in GEAR[lid])]
    roster = {spawn[0] for _, waves in segments for wave in waves for spawn in wave}
    for name, path in [(e, path) for e, path in ENEMIES.items() if e in roster] + [(p, PROPS[p]) for p in objects]:
        ids[name] = f"{len(ext) + 1}_{name}"
        ext.append(("Resource", path, ids[name]))
    duel = ""
    if lid in CHIEFS:
        ext.append(("Resource", f"res://data/enemies/{CHIEFS[lid]}.tres", "duel"))
        duel = '\nminiboss = ExtResource("duel")'
    subs: list[str] = []

    def sub(rid: str, body: str) -> str:
        subs.append(f'[sub_resource type="Resource" id="{rid}"]\n{body}\n')
        return f'SubResource("{rid}")'

    seg_refs = []
    for si, (lock_x, waves) in enumerate(segments, 1):
        is_final = si == len(segments) and not level["boss"]
        wave_refs = []
        for wi, wave in enumerate(waves, 1):
            spawn_refs = []
            for ki, (enemy, side, depth, delay) in enumerate(wave, 1):
                spawn_refs.append(sub(f"Spawn_s{si}w{wi}_{ki}",
                                      f'script = ExtResource("4_spawn")\nenemy = ExtResource("{ids[enemy]}")\n'
                                      f"side = {side}\ndepth = {depth}\ndelay = {delay}"))
            wave_refs.append(sub(f"Wave_s{si}_{wi}", f'script = ExtResource("3_wave")\nspawns = Array[ExtResource("4_spawn")]([{", ".join(spawn_refs)}])'))
        body = f'script = ExtResource("2_segment")\nlock_x = {lock_x}\nwaves = Array[ExtResource("3_wave")]([{", ".join(wave_refs)}])'
        if is_final:
            body += '\nbanner_text = "FINAL WAVE"'
        seg_refs.append(sub(f"Segment_{si}", body))
    if level["boss"]:
        seg_refs.append(sub("Segment_boss", f'script = ExtResource("2_segment")\nlock_x = {arena_x}\nis_boss_arena = true\nbanner_text = "COMMANDER ROOK"'))

    layer_specs = [("Sky", 0.05, ["sky.png"], False), ("Far", 0.2, ["far.png"], False), ("Mid", 0.5, ["mid.png"], False),
                   ("Main", 1.0, level.get("main", ["main_a.png", "main_b.png", "main_c.png"]), False),
                   ("Props", 1.25, [f"props_{i:02d}.png" for i in range(1, 7)], True)]
    layer_refs = []
    for (name, scroll, files, front), (style, col) in zip(layer_specs, level["placeholders"]):
        body = (f'script = ExtResource("5_layer")\nname = "{name}"\nscroll_scale = {scroll}\n'
                f"texture_paths = {strings([base + f for f in files])}\nin_front = {'true' if front else 'false'}\n"
                f"placeholder_style = {style}\nplaceholder_color = {color(col)}")
        if front:
            body += f"\nscatter = true\nscatter_step_min = 500.0\nscatter_step_max = 900.0\nscatter_baseline = 720.0\nscatter_seed = {len(lid) * 7919}"
        layer_refs.append(sub(f"Layer_{name.lower()}", body))

    prop_refs = []
    for pi, spot in enumerate(PROP_SPOTS[lid] + GEAR[lid], 1):
        x, depth = spot[:2]
        kind = spot[2] if len(spot) == 3 else level["props"][(pi - 1) % 2]
        prop_refs.append(sub(f"Prop_{pi}", f'script = ExtResource("6_placement")\nprop = ExtResource("{ids[kind]}")\nx = {x}\ndepth = {depth}'))

    out = ['[gd_resource type="Resource" script_class="LevelData" format=3]\n']
    out += [f'[ext_resource type="{t}" path="{p}" id="{i}"]' for t, p, i in ext]
    out.append("")
    out += subs
    out.append(f'''[resource]
script = ExtResource("1_level")
level_id = "{lid}"
display_name = "{level['name']}"
level_length = {arena_x + 640}
challenge = ExtResource("7_rules"){duel}
walk_top = {walk_top}
walk_bottom = {walk_bottom}
player_start = Vector2(300, {round((walk_top + walk_bottom) / 2)})
segments = Array[ExtResource("2_segment")]([{", ".join(seg_refs)}])
layers = Array[ExtResource("5_layer")]([{", ".join(layer_refs)}])
arena_texture_path = "{base}arena.png"
props = Array[ExtResource("6_placement")]([{", ".join(prop_refs)}])
''')
    return "\n".join(out)


def main() -> None:
    floor_lines = {}
    if os.path.exists(FLOOR_LINES):
        with open(FLOOR_LINES, encoding="utf-8") as f:
            floor_lines = {k: v for k, v in json.load(f).items() if v}
    for level in LEVELS:
        path = os.path.join(ROOT, "data", "levels", level["id"] + ".tres")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(build(level, floor_lines))
        print(f"{path}: walk {floor_lines.get(level['id'], '—')}")


if __name__ == "__main__":
    main()
