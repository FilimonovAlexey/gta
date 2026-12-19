# Анимации героини

[Кадры из игры](actions.png) показывают четыре дуэли, оба удара в финальной серии против Рука, захват, удар коленом, парирование и «Нову».

При [добивании на расстоянии](ranged.webp) дуга от рук героини достигает цели в момент вспышки.

Четыре исходных листа созданы встроенным ImageGen по трём кадрам из игры. Для каждого листа использованы одни и те же изображения героини [idle_02.png](../../assets/sprites/heroine/idle_02.png), [jab_02.png](../../assets/sprites/heroine/jab_02.png), [uppercut_02.png](../../assets/sprites/heroine/uppercut_02.png). У всех четырёх листов прозрачный фон и 16 поз. В игре нет обращений к генератору.

## Пересборка

[Скрипт Godot](../../tools/build_hero_moves.gd) вырезает каждую позу по заданной рамке. Для каждого листа задан общий масштаб, для каждой позы своя опорная точка. Готовые [64 кадра WebP и 12 анимаций SpriteFrames](../../assets/sprites/heroine/techniques/) хранятся рядом с основным набором. Пересборка базовых анимаций его не затрагивает.

Из корня проекта выполните

```powershell
.\play.cmd --headless --script res://tools/build_hero_moves.gd -- --pack
.\play.cmd --headless --import
.\play.cmd --headless --script res://tools/build_hero_moves.gd
.\play.cmd --headless --fixed-fps 60 --script res://tools/check_cinema.gd
```

В бою длительность кадров задают [ресурсы атак](../../data/attacks/player/). В [сцене добивания](../../scripts/level/boss_finish.gd) шаги привязаны к замаху, попаданию и отъезду камеры из [impacts.tres](../../data/impacts.tres). Урон и награды привязаны к настоящему попаданию в бою.

## Запросы к ImageGen

Для каждого листа к общей части через перевод строки добавлен соответствующий блок ниже.

```text
Use case: illustration-story. Make a transparent original 2D beat-em-up game SPRITE SHEET of the exact same adult heroine in the supplied art. Every pose MUST be full length from crown to boots, side-view looking and fighting toward the RIGHT. Exact same brown ponytail, face, body proportions, simple plain short sleeve orange V-neck prison shirt with narrow pale piping at collar, loose orange prison trousers, dark low black shoes. Bare hands, absolutely no jewelry, belt, weapons or gloves. Keep the warm skintone, rich orange color, crisp black contours and clean cel shading of the references. Portrait page with FOUR equally spaced columns and FOUR rows, a regular 4 x 4 grid of exactly SIXTEEN individual drawings. Each figure centered independently in its imaginary cell, consistent body scale, standing height approximately 78% of cell, standing feet baseline. Leave clear transparent gaps between silhouettes all around. Read in row-major order like animation frames with small purposeful in-betweens. No letters or captions, no numbers, no lines separating cells, no speed lines, no effects, no shadows or floor or background. One woman per cell, NO other character, NO opponent.
```

### [Захват, бросок и колено](grip.png)

```text
ROW 1 four left to right poses of reaching to grab: 1 both fists guard, 2 open both hands lean forward, 3 lunge forward with outstretched grabbing hands at shoulder height, 4 grab imaginary lapels with both hands, elbows bent. ROW 2 sustained grapple to throw: 5 firmly hold invisible opponent close at chest height with both fists in front, legs braced, 6 pull hands slightly in, 7 shift weight onto back leg and twist waist, 8 crouch very low still pulling. ROW 3 forward throw: 9 low squat arms gripping, 10 rise forcefully arms pulling up, 11 arms slinging forward and UP to the right now letting go with open fingers, 12 lean forward arms following through. ROW 4 powerful knee strike while holding an opponent: 13 hips forward both hands pulling DOWN, 14 right knee raised, 15 sharp HIGH bent knee strike into invisible stomach, both hands up holding, 16 lower knee into guard. Ensure row four reads as knees not kicks.
```

### [Парирование и контратака](guard.png)

```text
ROW 1 arm parry going up: 1 fighting guard, 2 flinch inward, 3 bring open palms up, 4 both forearms crossing in X at face level to absorb attack. ROW 2 deflect: 5 forceful open palm blocking to right, 6 sweep extended forearm out, 7 back fist by cheek ready to counter, 8 return to guard. ROW 3 and 4 one hard riposte elbow strike with eight DIFFERENT poses in sequence. ROW 3: 9 defensive crouch, 10 chamber near arm tightly, 11 step with body turning, 12 explosive elbow strike toward screen RIGHT with fist folded sideways to chest, low wide lunge, elbow pointed out. ROW 4: 13 elbow follows through, 14 recoil low, 15 pull back to guard, 16 stand back up in stance. No flipped facing directions.
```

### [«Нова» и приземление из воздушной серии](nova.png)

```text
ROW 1 super power charge windup: four poses progressively crouching, elbows out and both fists pulling into chest, shoulders tense, head bowed. ROW 2 super power explosion: 5 beginning to straighten with fists crossed at chest, 6 straighten suddenly with arms sweeping outward, 7 both fists punch skyward in a dramatic wide V, hair flying up, 8 fully extended V overhead head thrown back. ROW 3 four recovery frames from this move: 9 arms descending to shoulders, 10 land on one knee from the force, 11 start to rise with fist on thigh, 12 fists back into fighting guard. ROW 4 a ground punch: 13 crouch with fist high overhead, 14 start to strike down toward ground, 15 kneeling smashing the GROUND with one fist, 16 lifting fist to stand up. Don't draw actual effects. The four poses of each row are separate full figures.
```

### [Апперкот и высокий удар ногой](finish.png)

```text
Two different FINAL ATTACK animations of 8 frames each. Dramatic athletic action and vivid foreshortening. ROW 1 four poses building up a massive rising uppercut, starting guard, twist torso back, sink low with fist down beside hip, start to explode upwards. ROW 2 next four poses: 5 power uppercut fully extended pointing diagonally up RIGHT with ponytail flying, 6 fully extended straight up coming off feet, 7 arm draws back on landing, 8 guard. ROW 3 four poses building up a high rightward roundhouse kick: 9 protective guard, 10 step through with twisting hips, 11 side-on lift bent leg, 12 knee chambered very high. ROW 4 next four poses: 13 powerful high side kick LEG FULLY EXTENDED at head height to RIGHT, 14 follow-through leg still extended at chest height, 15 pull knee back, 16 foot back on ground, fighting guard. Leave extra transparent room between those kicking figures even if you need to reduce the page scale slightly.
```
