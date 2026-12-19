class_name RunRules
extends Resource
## Одна жизнь уже включает текущую попытку.

@export_range(1, 9) var lives: int = 3
@export var respawn_delay: float = 1.0
@export var respawn_protection: float = 2.0
