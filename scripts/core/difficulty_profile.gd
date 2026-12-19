class_name DifficultyProfile
extends Resource
## Режим меняет цену ошибки и темп заходов. Здоровье врагов и длина серий общие.

@export var title: String
@export_range(1, 9) var lives: int = 3
@export var damage_scale: float = 1.0
@export_range(1, 3) var attackers: int = 2
@export var strike_interval: float
## Восстановление потраченной жизни после последней дуэли перед портом.
@export var comeback: int = 0
