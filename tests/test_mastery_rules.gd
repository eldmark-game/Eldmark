extends TestCase
## Tests of the weapon mastery rules ([MasteryRules], [MasteryCurve] and [XpTables]; docs/advancement.md §6, §2.2 and
## §2.3, PRG-18): the curve of 20 levels with 21,110 XP, the split of a credit event between the weapon families by
## contribution (70/30 gives 70/30, healing counts), the XP of each NPC rank and level difference (a gray enemy gives
## none) and the XP of a war merit.


func test_the_curve_has_20_levels_and_21110_xp() -> void:
	var curve: MasteryCurve = MasteryCurve.shared()
	assert_eq(curve.get_errors(), PackedStringArray(), "the curve has no errors")
	assert_eq(curve.max_level, 20, "20 levels")
	assert_eq(curve.xp_to_next, PackedInt32Array([250, 290, 350, 420, 490, 570, 660, 750, 850, 950, 1050, 1150,
			1260, 1370, 1490, 1600, 1720, 1840, 1960, 2090]), "the table of the design")
	assert_eq(curve.total(), 21_110, "21,110 XP in total")
	assert_eq(MasteryRules.total_xp(), 21_110, "the rules read the same table")
	assert_eq(MasteryRules.talent_points(0), 0, "no talent point at mastery 0")
	assert_eq(MasteryRules.talent_points(7), 7, "one per level")
	assert_eq(MasteryRules.talent_points(20), 20, "20 points at the cap")
	assert_eq(MasteryRules.talent_points(25), 20, "never more than the cap")


func test_the_level_comes_from_the_xp() -> void:
	assert_eq(MasteryRules.level_for(0), 0)
	assert_eq(MasteryRules.level_for(249), 0, "one short of level 1")
	assert_eq(MasteryRules.level_for(250), 1)
	assert_eq(MasteryRules.level_for(539), 1, "one short of level 2")
	assert_eq(MasteryRules.level_for(540), 2)
	assert_eq(MasteryRules.level_for(21_109), 19, "one short of the cap")
	assert_eq(MasteryRules.level_for(21_110), 20, "the cap")
	assert_eq(MasteryRules.level_for(99_999), 20, "never above the cap")
	assert_eq(MasteryRules.level_for(-5), 0, "never below 0")
	assert_eq(MasteryRules.xp_in_level(0), 0)
	assert_eq(MasteryRules.xp_in_level(300), 50, "50 into level 1")
	assert_eq(MasteryRules.xp_in_level(21_110), 0, "nothing left at the cap")
	assert_eq(MasteryRules.xp_to_next(0), 250)
	assert_eq(MasteryRules.xp_to_next(19), 2090)
	assert_eq(MasteryRules.xp_to_next(20), 0, "nothing after the cap")


func test_the_server_accepts_only_xp_inside_the_curve() -> void:
	assert_true(MasteryRules.is_valid_xp(0))
	assert_true(MasteryRules.is_valid_xp(21_110), "the total of the curve")
	assert_false(MasteryRules.is_valid_xp(-1), "negative")
	assert_false(MasteryRules.is_valid_xp(21_111), "one above the total")


func test_adding_xp_levels_up_and_stops_at_the_cap() -> void:
	var first: MasteryRules.Result = MasteryRules.add_xp(0, 250)
	assert_eq(first.xp, 250)
	assert_eq(first.applied, 250)
	assert_eq(first.level_before, 0)
	assert_eq(first.level_after, 1, "250 XP is level 1")
	var second: MasteryRules.Result = MasteryRules.add_xp(240, 100)
	assert_eq(second.xp, 340)
	assert_eq(second.level_after, 1, "100 XP does not reach level 2")
	var capped: MasteryRules.Result = MasteryRules.add_xp(21_100, 500)
	assert_eq(capped.xp, 21_110, "clamped to the total")
	assert_eq(capped.applied, 10, "only what fits is applied")
	assert_eq(capped.level_after, 20)
	var full: MasteryRules.Result = MasteryRules.add_xp(21_110, 500)
	assert_eq(full.applied, 0, "the XP of a family at the cap is discarded")
	assert_eq(full.level_before, 20)
	assert_eq(full.level_after, 20)
	assert_eq(MasteryRules.add_xp(100, 0).applied, 0, "nothing to add")
	assert_eq(MasteryRules.add_xp(100, -50).xp, 100, "a negative amount does not take XP away")


func test_a_70_30_contribution_gives_a_70_30_split() -> void:
	var split: Dictionary[StringName, int] = MasteryRules.split(100, {&"sword_shield": 700, &"bow": 300})
	assert_eq(split, {&"sword_shield": 70, &"bow": 30}, "70/30")
	var odd: Dictionary[StringName, int] = MasteryRules.split(3, {&"sword_shield": 700, &"bow": 300})
	assert_eq(odd, {&"sword_shield": 2, &"bow": 1}, "2.1 and 0.9: the largest remainder takes the extra one")
	assert_eq(MasteryRules.split(10, {&"bow": 500, &"sword_shield": 500}), {&"bow": 5, &"sword_shield": 5}, "half and half")
	assert_eq(MasteryRules.split(1, {&"bow": 500, &"sword_shield": 500}), {&"bow": 1},
			"a tie goes to the first family in alphabetical order")
	var three: Dictionary[StringName, int] = MasteryRules.split(1000, {&"sword_shield": 123, &"bow": 456, &"hatchet": 7})
	var total: int = 0
	for family: StringName in three:
		total += three[family]
	assert_eq(total, 1000, "the parts always add up to the whole")


func test_healing_counts_as_contribution() -> void:
	# 50 damage with the sword and 50 healing with the bow: the same contribution.
	var contribution: Dictionary = {&"sword_shield": 50, &"bow": 50}
	assert_eq(MasteryRules.split(100, contribution), {&"sword_shield": 50, &"bow": 50}, "healing is contribution")
	# Only healing: the family that healed takes everything.
	assert_eq(MasteryRules.split(60, {&"life_staff": 400}), {&"life_staff": 60})


func test_only_the_family_that_contributed_takes_it_and_the_fallback_covers_the_rest() -> void:
	assert_eq(MasteryRules.split(100, {&"sword_shield": 700, &"bow": 0}), {&"sword_shield": 100},
			"a family with no contribution gets nothing")
	assert_eq(MasteryRules.split(100, {&"sword_shield": 700, &"bow": -50}), {&"sword_shield": 100},
			"a negative contribution does not count")
	assert_eq(MasteryRules.split(100, {}, &"bow"), {&"bow": 100}, "with no contribution the active weapon takes it")
	assert_eq(MasteryRules.split(100, {&"sword_shield": 0}, &"bow"), {&"bow": 100}, "the same with zeros")
	assert_eq(MasteryRules.split(100, {}, &""), {}, "with no family at all the XP is discarded")
	assert_eq(MasteryRules.split(0, {&"bow": 10}), {}, "nothing to split")
	assert_eq(MasteryRules.split(-5, {&"bow": 10}), {}, "a negative amount splits into nothing")


func test_npc_mastery_by_rank_and_level_difference() -> void:
	var tables: XpTables = XpTables.shared()
	assert_eq(tables.get_errors(), PackedStringArray(), "the tables have no errors")
	assert_eq(tables.npc_rank_mastery, PackedInt32Array([3, 10, 20, 60, 120, 250, 400, 600]), "the table of §2.2")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, 0), 10, "a normal NPC at the same level")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.MINION, 0), 3)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.STRONG, 0), 20)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.ELITE, 0), 60)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NAMED, 0), 120)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.BOSS, 0), 250)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.DUNGEON_BOSS, 0), 400)
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.WORLD_BOSS, 0), 600)
	# The level difference is NPC level − player level (§2.3).
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -7), 4, "×0.40")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -4), 7, "×0.70")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -1), 9, "×0.90")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, 2), 11, "×1.08 rounds to 11")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, 4), 12, "×1.15: 11.5 rounds up")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, 9), 12, "×1.20 from +5 on")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.BOSS, 3), 288, "250 × 1.15 = 287.5 rounds up")


func test_gray_enemies_give_no_mastery() -> void:
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -8), 0, "8 levels below: gray")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.WORLD_BOSS, -8), 0, "whatever its rank")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -30), 0, "further below: still gray")
	assert_eq(MasteryRules.npc_xp(NpcDefinition.Rank.NORMAL, -7), 4, "7 levels below is not gray yet")


func test_a_war_merit_gives_3_mastery_xp() -> void:
	assert_eq(XpTables.shared().mastery_xp_per_merit, 3)
	assert_eq(MasteryRules.merit_xp(1), 3)
	assert_eq(MasteryRules.merit_xp(10), 30, "10 merits")
	assert_eq(MasteryRules.merit_xp(0), 0)
	assert_eq(MasteryRules.merit_xp(-3), 0, "never negative")
