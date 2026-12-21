extends TestCase
## The progression data validator (PRG-51; docs/advancement.md §12.2, the progression part of PRG-29): the level
## curve and its table, the hours of every band within ±10 % of §1.1 ([LevelingSimulator], the simulator that
## tools/progression/simulate_leveling.gd runs), the experience sources as fractions of the pace, the mastery curve,
## the talent trees (shape, requirements, what each kind of node may do, a capstone within 20 points) and the unlock
## table, with the malformed tree and the curve out of margin that it detects on purpose. There are no
## specializations to validate yet (PRG-49, PRG-50).


func _has(errors: PackedStringArray, fragment: String) -> bool:
	for message: String in errors:
		if message.contains(fragment):
			return true
	return false


## The curve: 59 strictly increasing values, the 60 rows of its CSV, the 1,327,360 XP to level 60, the XP of every
## band of §1.1 and its hours within ±10 %.
func test_the_curve_its_table_and_the_hours_of_every_band() -> void:
	var curve: LevelCurve = LevelCurve.shared()
	assert_eq(curve.get_errors(), PackedStringArray(), "the curve is valid")
	assert_eq([curve.level_cap, curve.xp_to_next.size()], [60, 59], "cap 60 and 59 values")
	for i: int in range(1, curve.xp_to_next.size()):
		assert_true(curve.xp_to_next[i] > curve.xp_to_next[i - 1], "strictly increasing at %d" % i)
	assert_eq(curve.total_to(60), 1_327_360, "1,327,360 XP to level 60")
	var csv_errors := PackedStringArray()
	var rows: Array[PackedStringArray] = LevelTables.parse_csv(
			FileAccess.get_file_as_string("%s/%s" % [LevelTables.SRC_DIR, LevelTables.LEVELS_CSV]),
			PackedStringArray(["level", "pace_xp_h", "minutes", "adjust"]), csv_errors)
	assert_eq(csv_errors, PackedStringArray(), "levels.csv parses")
	assert_eq(rows.size(), 60, "one row per level")
	assert_eq(LevelingSimulator.errors(curve), PackedStringArray(), "every band is within ±10 % of the design")
	for band: Dictionary in LevelingSimulator.report(curve):
		assert_eq(band["xp"], band["expected_xp"], "band %s: the XP of §1.1" % band["name"])
		assert_true(absf(float(band["hours"]) - float(band["expected_hours"]))
				<= float(band["expected_hours"]) * LevelingSimulator.MARGIN, "band %s: its hours" % band["name"])
	var total: float = LevelingSimulator.total_hours(curve)
	assert_true(absf(total - 50.1) <= 50.1 * LevelingSimulator.MARGIN, "about 50 h in total (%.1f)" % total)
	# The mix of the first band: 24 % of the XP from kills, at 0.006 of the pace per normal NPC, is 40 kills per hour.
	var first: Dictionary = LevelingSimulator.report(curve)[0]
	var kills: Dictionary = (first["sources"] as Array)[0]
	assert_eq(kills["source"], &"normal_npc", "the first source of the band is the kills")
	assert_near(float(kills["per_hour"]), 40.0, 0.001, "24 % of the XP at 0.006 of the pace per normal NPC: 40 per hour")


## The experience sources are the fractions of the pace of §2.1: the figures of its table at levels 1, 10, 30 and 60,
## the XP of a normal NPC in the NPC scaling table, the multiplier of each rank and the factors of level difference.
func test_the_experience_sources_are_the_fractions_of_the_pace() -> void:
	var expected: Dictionary[StringName, Array] = {
		&"normal_npc": [36, 68, 140, 248], &"main_quest": [660, 1254, 2574, 4554],
		&"side_quest": [450, 855, 1755, 3105], &"act_finale": [1320, 2508, -1, -1], &"trial": [720, 1368, -1, -1],
		&"merit": [15, 29, 59, 104], &"commission": [-1, 684, 1404, 2484], &"gold_event": [-1, 1368, 2808, 4968],
		&"discover": [120, 228, 468, 828], &"capture": [300, 570, 1170, 2070], &"dungeon": [3000, 5700, 11700, 20700],
	}
	var levels: Array[int] = [1, 10, 30, 60]
	for source: StringName in expected:
		for i: int in levels.size():
			if int(expected[source][i]) < 0:
				continue
			assert_eq(LevelingSimulator.source_xp(source, levels[i]), int(expected[source][i]),
					"%s at level %d" % [source, levels[i]])
	assert_eq(LevelingSimulator.source_xp(&"no_existe", 10), 0, "an unknown source gives nothing")
	var scaling: NpcScalingRules = NpcScalingRules.default_rules()
	assert_eq(scaling.validate(), PackedStringArray(), "the NPC scaling table is sound")
	for level: int in range(1, 61):
		var formula: int = LevelingSimulator.source_xp(&"normal_npc", level)
		if level in levels:
			assert_eq(scaling.base_xp_at(level), formula,
					"the XP of a normal NPC at level %d (an anchor of the table)" % level)
		else:
			# Between its anchors the table interpolates the rounded figures of the design.
			assert_true(absi(scaling.base_xp_at(level) - formula) <= 1,
					"the XP of a normal NPC at level %d is within 1 of the formula" % level)
	assert_eq(scaling.rank_xp, PackedFloat32Array([0.25, 1.0, 2.0, 6.0, 12.0, 25.0, 40.0, 60.0]),
			"the XP multiplier of each rank (§2.2)")
	var tables: XpTables = XpTables.shared()
	assert_eq(tables.get_errors(), PackedStringArray(), "the XP tables are valid")
	assert_eq(tables.level_diff_factor, PackedFloat32Array([0.0, 0.4, 0.4, 0.4, 0.7, 0.7, 0.9, 0.9, 1.0, 1.08, 1.08,
			1.15, 1.15, 1.2]), "the factors of the level difference (§2.3)")


## The mastery curve: 20 increasing values, 21,110 XP in total and the mastery of each NPC rank.
func test_the_mastery_curve_and_its_sources() -> void:
	var curve: MasteryCurve = MasteryCurve.shared()
	assert_eq(curve.get_errors(), PackedStringArray(), "the mastery curve is valid")
	assert_eq(curve.xp_to_next.size(), 20, "20 levels")
	for i: int in range(1, curve.xp_to_next.size()):
		assert_true(curve.xp_to_next[i] > curve.xp_to_next[i - 1], "strictly increasing at %d" % i)
	assert_eq(MasteryRules.total_xp(), 21110, "21,110 XP in total")
	assert_eq(XpTables.shared().npc_rank_mastery, PackedInt32Array([3, 10, 20, 60, 120, 250, 400, 600]),
			"the mastery of each rank (§2.2)")


## Every tree: the shape and the content that the catalog validates, what each kind of node may do (an M node only
## changes server fields, a V node is a catalog variant, an A node opens an ability of the weapon's pool), the caps
## of the closed set and a capstone that is reachable with 20 points (11 + 9).
func test_every_tree_has_its_shape_and_a_capstone_within_twenty_points() -> void:
	assert_eq(TalentCatalog.errors(), PackedStringArray(), "every tree of data/progression/talents is valid")
	assert_eq(PassiveCatalog.errors(), PackedStringArray(), "every passive of the closed set respects its caps")
	var trees: Dictionary[StringName, TalentTree] = TalentCatalog.trees()
	assert_true(trees.size() >= 1, "there is at least one tree")
	# An M node only changes server fields: its modifier has no predicted field at all (so no cooldown node).
	var predicted: Array[StringName] = [&"cooldown_s", &"cast_s", &"active_s", &"recovery_s", &"channel",
			&"channel_hold", &"dash_distance_m", &"dash_from_s", &"dash_to_s", &"dash_curve", &"dash_direction",
			&"projectile", &"projectile_count", &"projectile_spread_deg", &"projectile_speed_mps",
			&"move_speed_scale", &"turn_rate", &"lunge_speed", &"usable_in_air", &"stamina_restore", &"blocks",
			&"cancel_to_dodge_from_s", &"cancel_to_attack_from_s"]
	for property: Dictionary in ActionModifier.new().get_property_list():
		assert_false(StringName(property["name"]) in predicted, "the modifier has no predicted field (%s)" % property["name"])
	for family: StringName in trees:
		var tree: TalentTree = trees[family]
		assert_eq(tree.nodes.size(), TalentRules.NODES, "%s: 30 nodes" % family)
		var letters: String = ""
		for node: TalentNode in tree.nodes:
			letters += node.type_letter()
			if not node.requires.is_empty():
				var required: TalentNode = tree.node(node.requires)
				assert_true(required.branch == node.branch and required.tier <= node.tier,
						"%s: its requirement is in its branch and in a row not later" % node.id)
			if node.unlock_ability != null:
				assert_true(CombatCatalog.pool_index(family, CombatCatalog.ability_id(node.unlock_ability.id)) > 0,
						"%s opens an ability of the weapon's pool" % node.id)
			if node.variant != null:
				assert_not_null(node.variant.upgrade_of, "%s is a catalog variant" % node.id)
		assert_eq(letters.length(), TalentRules.NODES, "%s: one letter per node" % family)
		# 20 points: the 11 nodes of rows 0-3 of a branch, its capstone and the 8 of rows 0-2 of the other.
		for capstone_branch: int in TalentRules.BRANCHES:
			var ids: Array = []
			for node: TalentNode in tree.nodes:
				if node.branch == capstone_branch and (node.tier <= 3 or node.capstone):
					ids.append(node.id)
				elif node.branch != capstone_branch and node.tier <= 2:
					ids.append(node.id)
			var mask: int = tree.mask_of(ids)
			assert_eq(TalentRules.count(mask), 20, "%s: 11 + 9 points" % family)
			assert_eq(TalentRules.errors_of_mask(tree, mask, 20, 25), PackedStringArray(),
					"%s: the capstone of branch %d is reachable with 20 points" % [family, capstone_branch])


## The unlock table opens the ability slots at 1, 3 and 6, the rows of the trees at the levels that the rules ask
## for (the first row covers the two that open at level 1) and the specialization at 10.
func test_the_unlock_table_opens_the_rows_of_the_trees() -> void:
	var rewards: LevelRewards = LevelRewards.shared()
	assert_eq(rewards.get_errors(), PackedStringArray(), "the table is valid")
	assert_eq([rewards.ability_slots(1), rewards.ability_slots(3), rewards.ability_slots(6)], [1, 2, 3],
			"the slots at 1, 3 and 6")
	assert_eq(rewards.tree_rows(1), 1, "the first row from level 1")
	for tier: int in range(2, TalentRules.TIERS):
		var level: int = TalentRules.tier_level(tier)
		assert_eq(rewards.tree_rows(level), tier, "row %d opens at level %d" % [tier, level])
		assert_eq(rewards.tree_rows(level - 1), tier - 1, "row %d does not open before" % tier)
	assert_eq([rewards.spec_rank(9), rewards.spec_rank(10)], [0, 1], "the specialization at 10")


## What the validator detects on purpose: a malformed tree (a repeated id, a requirement of the other branch, a node
## of two kinds) and a curve whose band drifts more than ±10 % from the hours of the design.
func test_a_malformed_tree_and_a_curve_out_of_margin_are_detected() -> void:
	var good: TalentTree = TalentCatalog.tree(&"sword_shield")
	assert_eq(TalentCatalog.errors_of_tree(good), PackedStringArray(), "the shipped tree is valid")
	var repeated: TalentTree = good.duplicate(true) as TalentTree
	repeated.nodes[1].id = repeated.nodes[0].id
	assert_true(_has(TalentCatalog.errors_of_tree(repeated), "id repetido"), "a repeated id")
	var other_branch: TalentTree = good.duplicate(true) as TalentTree
	other_branch.nodes[6].requires = &"ss_s0_sharp_edge"
	assert_true(_has(TalentCatalog.errors_of_tree(other_branch), "de su rama"), "a requirement of the other branch")
	var two_kinds: TalentTree = good.duplicate(true) as TalentTree
	two_kinds.nodes[0].passives = [two_kinds.nodes[1].passives[0]]
	assert_true(_has(TalentCatalog.errors_of_tree(two_kinds), "un solo tipo"), "a node of two kinds")
	var fewer: TalentTree = good.duplicate(true) as TalentTree
	fewer.nodes.remove_at(29)
	assert_true(_has(TalentCatalog.errors_of_tree(fewer), "nodos (son 30)"), "a node is missing")
	# The curve: 30 % more XP in the levels of band 10-20 is out of margin; 5 % is not. The copies are new curves
	# with their own values (a packed array of a duplicated resource is still the same one).
	var curve: LevelCurve = LevelCurve.shared()
	assert_eq(LevelingSimulator.errors(curve), PackedStringArray(), "the shipped curve is within the margin")
	var slow := LevelCurve.new()
	slow.level_cap = curve.level_cap
	slow.xp_to_next = curve.xp_to_next.duplicate()
	var close := LevelCurve.new()
	close.level_cap = curve.level_cap
	close.xp_to_next = curve.xp_to_next.duplicate()
	for i: int in range(9, 19):
		slow.xp_to_next[i] = roundi(float(slow.xp_to_next[i]) * 1.3)
		close.xp_to_next[i] = roundi(float(close.xp_to_next[i]) * 1.05)
	var out: PackedStringArray = LevelingSimulator.errors(slow)
	assert_eq(out.size(), 1, "only that band is out of margin: %s" % ["; ".join(out)])
	assert_true(_has(out, "banda 10-20"), "and it says which")
	assert_eq(LevelingSimulator.errors(close), PackedStringArray(), "5 % more is within the margin")
