@tool
class_name SpawnGroup
extends Resource
## One stream of enemies inside a wave.

@export var enemy: Defs.EnemyKind = Defs.EnemyKind.BUG
@export_range(1, 300) var count: int = 5
## Seconds between each enemy in this group.
@export_range(0.05, 10.0, 0.05) var interval: float = 1.0
## Seconds after the wave starts before this group begins.
@export_range(0.0, 180.0, 0.5) var delay: float = 0.0
