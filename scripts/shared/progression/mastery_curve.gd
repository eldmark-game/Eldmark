class_name MasteryCurve
extends Resource
## Weapon mastery curve (docs/advancement.md §6, PRG-18), in
## [code]data/progression/mastery_curve.tres[/code]: the XP needed to go from each mastery level to the
## next, up to the cap. It does not depend on the character's level.
## [br][br]
## GENERATED: do not edit the [code].tres[/code]. [code]tools/progression/build_tables.gd[/code] writes it from
## [code]data/progression/src/mastery.csv[/code] (docs/advancement.md §12.2), and a test fails if the repo differs from
## the tool's output. The data is the [member xp_to_next] table, not a formula. It is exported by
## [ProgressionRulesExport] ([code]mastery_curve[/code] section) and the platform uses it to check the mastery of
## each save (S10). Shared: no clock, no randomness.

## Path of the resource.
const PATH: String = "res://data/progression/mastery_curve.tres"

## Maximum mastery level.
@export_range(1, 255) var max_level: int = 20
## XP to go from level [code]i[/code] to [code]i + 1[/code]: [member max_level] values.
@export var xp_to_next: PackedInt32Array = PackedInt32Array()

static var _shared: MasteryCurve = null


## The curve at [constant PATH], loaded once. If it cannot be loaded, it logs the error and returns an
## empty curve (everyone at mastery 0, with nothing to reach).
static func shared() -> MasteryCurve:
	if _shared == null:
		_shared = ResourceLoader.load(PATH) as MasteryCurve
		if _shared == null:
			push_error("[Eldmark] No se puede cargar la curva de maestría %s" % PATH)
			_shared = MasteryCurve.new()
	return _shared


## Total XP of the curve: what mastery [member max_level] costs.
func total() -> int:
	var sum: int = 0
	for value: int in xp_to_next:
		sum += value
	return sum


## Mastery level corresponding to [param xp] (INV-15): the highest level whose total does not exceed it,
## between 0 and [member max_level]. A negative [param xp] is 0.
func level_for(xp: int) -> int:
	var level: int = 0
	var total: int = 0
	while level < max_level and level < xp_to_next.size():
		total += xp_to_next[level]
		if xp < total:
			break
		level += 1
	return level


## XP since the start of the level [param xp] is in (0 at the cap).
func xp_in_level(xp: int) -> int:
	return maxi(clampi(xp, 0, total()) - total_to(level_for(xp)), 0)


## Total XP needed to reach [param level] from 0: 0 for level 0 and, for the cap, [method total]. Outside
## [code]0..max_level[/code], the nearest end.
func total_to(level: int) -> int:
	var steps: int = mini(clampi(level, 0, max_level), xp_to_next.size())
	var sum: int = 0
	for i: int in range(steps):
		sum += xp_to_next[i]
	return sum


## XP missing for the next level from the start of [param level]; 0 at the cap.
func xp_for_next(level: int) -> int:
	if level < 0 or level >= max_level or level >= xp_to_next.size():
		return 0
	return xp_to_next[level]


## Data errors (empty if the curve is valid): as many values as levels, all greater than 0.
func get_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if xp_to_next.size() != max_level:
		errors.append("xp_to_next tiene %d valores y el tope %d pide %d" % [xp_to_next.size(), max_level, max_level])
	for i: int in range(xp_to_next.size()):
		if xp_to_next[i] <= 0:
			errors.append("xp_to_next[%d] = %d no es mayor que 0" % [i, xp_to_next[i]])
	return errors
