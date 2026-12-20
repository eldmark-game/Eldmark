class_name XpTables
extends Resource
## Experience sources (docs/advancement.md §2, PRG-22), in [code]data/progression/xp_sources.tres[/code]. Today it
## carries what weapon mastery needs (PRG-18): the mastery XP of each NPC rank (§2.2), the factor of the level
## difference (§2.3) and the mastery XP of a war merit (§6). The XP tables of PRG-22 (the base XP of a normal NPC,
## quests, captures, discoveries and dungeons) join it when they land.
## [br][br]
## GENERATED: do not edit the [code].tres[/code]. [code]tools/progression/build_tables.gd[/code] writes it from
## [code]data/progression/src/xp_sources.csv[/code] (docs/advancement.md §12.2), and a test fails if the repo differs
## from the tool's output. Shared: no clock, no randomness.

## Path of the resource.
const PATH: String = "res://data/progression/xp_sources.tres"
## Number of NPC ranks ([enum NpcDefinition.Rank]).
const RANK_COUNT: int = 8
## Lowest level difference with its own factor ([code]NPC level − player level[/code], §2.3); anything below it is
## gray and gives nothing.
const DIFF_MIN: int = -8
## Highest level difference with its own factor; anything above it takes the last one.
const DIFF_MAX: int = 5

## Mastery XP of an NPC of each rank, in [enum NpcDefinition.Rank] order (§2.2).
@export var npc_rank_mastery: PackedInt32Array = PackedInt32Array([3, 10, 20, 60, 120, 250, 400, 600])
## Factor of each level difference from [constant DIFF_MIN] to [constant DIFF_MAX] (§2.3): index
## [code]difference − DIFF_MIN[/code]. The first one (gray) is 0.
@export var level_diff_factor: PackedFloat32Array = PackedFloat32Array()
## Mastery XP of each war merit, of PvP and of objectives (§6).
@export var mastery_xp_per_merit: int = 3

static var _shared: XpTables = null


## The table at [constant PATH], loaded once. If it cannot be loaded, it logs the error and returns an empty
## table (no NPC and no merit gives mastery).
static func shared() -> XpTables:
	if _shared == null:
		_shared = ResourceLoader.load(PATH) as XpTables
		if _shared == null:
			push_error("[Eldmark] No se pueden cargar las tablas de XP %s" % PATH)
			_shared = XpTables.new()
	return _shared


## The factor of the level difference [param difference] ([code]NPC level − player level[/code]) in thousandths,
## rounded to an integer so that the result is the same on every machine: 0 for gray ([constant DIFF_MIN] or
## below), 1000 for the same level.
func factor_permille(difference: int) -> int:
	if level_diff_factor.is_empty():
		return 0
	var index: int = clampi(difference - DIFF_MIN, 0, level_diff_factor.size() - 1)
	return roundi(float(level_diff_factor[index]) * 1000.0)


## Data errors (empty if the table is valid): one mastery value per rank, one factor per level difference, a gray
## factor of 0, no negative value and a positive merit.
func get_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if npc_rank_mastery.size() != RANK_COUNT:
		errors.append("npc_rank_mastery tiene %d valores y los rangos son %d" % [npc_rank_mastery.size(), RANK_COUNT])
	for i: int in range(npc_rank_mastery.size()):
		if npc_rank_mastery[i] < 0:
			errors.append("npc_rank_mastery[%d] = %d es negativo" % [i, npc_rank_mastery[i]])
	if level_diff_factor.size() != DIFF_MAX - DIFF_MIN + 1:
		errors.append("level_diff_factor tiene %d valores y las diferencias son %d" % [level_diff_factor.size(),
				DIFF_MAX - DIFF_MIN + 1])
	elif level_diff_factor[0] != 0.0:
		errors.append("level_diff_factor[0] = %f y el gris tiene que dar 0" % level_diff_factor[0])
	for i: int in range(level_diff_factor.size()):
		if level_diff_factor[i] < 0.0:
			errors.append("level_diff_factor[%d] es negativo" % i)
	if mastery_xp_per_merit < 0:
		errors.append("mastery_xp_per_merit es negativo")
	return errors
