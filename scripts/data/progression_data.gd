class_name ProgressionData
extends Resource
## Level curve and career title configuration shared by every career.

@export var id: StringName = &"default_progression"
@export var max_level: int = 50
@export var base_xp: int = 100
@export var xp_growth: float = 1.35
@export var level_titles: PackedStringArray = PackedStringArray(["Biyahero Rookie", "Street Driver", "City Navigator", "Metro Pro", "Fleet Mentor"])
@export var rating_floor: float = 4.0


func xp_for_level(level: int) -> int:
	## XP required to advance FROM `level` to `level + 1`.
	if level < 1 or level >= max_level:
		return 0
	return int(round(base_xp * pow(xp_growth, float(level - 1))))


func cumulative_xp_for_level(level: int) -> int:
	var total := 0
	for i in range(1, level):
		total += xp_for_level(i)
	return total


func level_for_xp(total_xp: int) -> int:
	var level := 1
	var remaining := maxi(total_xp, 0)
	while level < max_level:
		var need := xp_for_level(level)
		if remaining < need:
			break
		remaining -= need
		level += 1
	return level


func title_for_level(level: int) -> String:
	if level_titles.is_empty():
		return "Driver"
	var idx := clampi(int(float(level - 1) / float(max_level) * level_titles.size()), 0, level_titles.size() - 1)
	return level_titles[idx]
