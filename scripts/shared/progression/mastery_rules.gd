class_name MasteryRules
extends RefCounted
## Rules of weapon mastery (docs/advancement.md §6, PRG-18): one level 0-20 per weapon family, each with a talent
## point, fed only by credit events (kills and merits, never by hitting). Mastery does not depend on the
## character's level. The XP of a family is the [MasteryCurve]; what each event gives comes from the [XpTables].
## [br][br]
## The XP of a credit event is split between the weapon families by the contribution made with each one in the
## credit window (the 900 ticks of the [DamageLedger]: damage dealt plus healing done). If only one family was
## used, it takes everything; with no contribution at all, the active weapon's family takes it.
## [br][br]
## Shared: no clock, no randomness, integer arithmetic (the level-difference factor is read in thousandths).
## All the functions that read data use [method MasteryCurve.shared] and [method XpTables.shared].

## Result of [method add_xp].
class Result:
	extends RefCounted
	## XP of the family after adding (never above the total of the curve).
	var xp: int = 0
	## What was really added (0 at the cap: the XP of a family at mastery 20 is discarded).
	var applied: int = 0
	var level_before: int = 0
	var level_after: int = 0


## Mastery level of a family with [param xp] (INV-15).
static func level_for(xp: int) -> int:
	return MasteryCurve.shared().level_for(xp)


## XP since the start of the level [param xp] is in (0 at the cap).
static func xp_in_level(xp: int) -> int:
	return MasteryCurve.shared().xp_in_level(xp)


## XP needed to go from [param level] to the next one; 0 at the cap.
static func xp_to_next(level: int) -> int:
	return MasteryCurve.shared().xp_for_next(level)


## Talent points a family at [param level] has: one per level (20 at the cap).
static func talent_points(level: int) -> int:
	return clampi(level, 0, MasteryCurve.shared().max_level)


## Total XP of the curve (21,110 today): the most a family can have.
static func total_xp() -> int:
	return MasteryCurve.shared().total()


## true if [param xp] is one the server accepts (INV-15): between 0 and the total of the curve.
static func is_valid_xp(xp: int) -> bool:
	return xp >= 0 and xp <= total_xp()


## Adds [param amount] of XP to a family that has [param xp]. At the cap nothing is added: the XP of a family at
## mastery 20 is discarded (the character's overflow goes to veteranship).
static func add_xp(xp: int, amount: int) -> Result:
	var curve: MasteryCurve = MasteryCurve.shared()
	var total: int = curve.total()
	var base: int = clampi(xp, 0, total)
	var result := Result.new()
	result.level_before = curve.level_for(base)
	result.applied = mini(maxi(amount, 0), total - base)
	result.xp = base + result.applied
	result.level_after = curve.level_for(result.xp)
	return result


## Splits [param amount] of mastery XP among the families of [param contribution] (family → damage dealt plus
## healing done in the credit window), in proportion to each one and with the largest remainders so that the
## parts add up to [param amount] exactly (ties go to the first family in alphabetical order). A family with no
## contribution gets nothing. With no contribution at all, [param fallback] (the active weapon's family) takes
## everything; with an empty fallback, the XP is discarded. Only the families that receive something come out.
static func split(amount: int, contribution: Dictionary, fallback: StringName = &"") -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	if amount <= 0:
		return out
	var families: Array[StringName] = []
	var total: int = 0
	for family: StringName in contribution:
		var value: int = int(contribution[family])
		if value > 0:
			families.append(family)
			total += value
	if total <= 0:
		if not fallback.is_empty():
			out[fallback] = amount
		return out
	families.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var remainders: PackedInt64Array = PackedInt64Array()
	var assigned: int = 0
	for family: StringName in families:
		var scaled: int = amount * int(contribution[family])
		@warning_ignore("integer_division")
		var part: int = scaled / total
		out[family] = part
		remainders.append(scaled % total)
		assigned += part
	while assigned < amount:
		var best: int = -1
		for i: int in range(families.size()):
			if remainders[i] >= 0 and (best < 0 or remainders[i] > remainders[best]):
				best = i
		out[families[best]] += 1
		remainders[best] = -1
		assigned += 1
	for family: StringName in families:
		if out[family] <= 0:
			out.erase(family)
	return out


## Mastery XP of killing an NPC of [param rank] ([enum NpcDefinition.Rank]) with the level difference
## [param difference] ([code]NPC level − player level[/code], docs/advancement.md §2.2 and §2.3): the rank's
## value times the factor of the difference, rounded half up. A gray NPC (8 or more levels below) gives 0.
static func npc_xp(rank: int, difference: int) -> int:
	var table: XpTables = XpTables.shared()
	if rank < 0 or rank >= table.npc_rank_mastery.size():
		return 0
	var factor: int = table.factor_permille(difference)
	@warning_ignore("integer_division")
	return (table.npc_rank_mastery[rank] * factor + 500) / 1000


## Mastery XP of [param merits] war merits (PvP and objectives; docs/advancement.md §6).
static func merit_xp(merits: int) -> int:
	return maxi(merits, 0) * XpTables.shared().mastery_xp_per_merit
