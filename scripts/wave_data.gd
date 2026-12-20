@tool
class_name WaveData
extends Resource
## One wave. Groups run in parallel, each with its own delay.

## Banner text shown when the wave starts. Empty = "WAVE n".
@export var banner: String = ""
## Commits awarded when the wave is cleared.
@export var clear_bonus: int = 40
## Multiplies every enemy's HP in this wave.
@export_range(0.1, 10.0, 0.05) var hp_mult: float = 1.0
@export var groups: Array[SpawnGroup] = []
