extends TestCase
## The talent trees (PRG-19, docs/advancement.md sections 7.1 and 7.2): the trees of the sword and shield and of the
## bow (N7) as data (30 nodes, two branches of six rows), the gates that decide which nodes can be held, what a
## set of nodes gives and what the catalog rejects.


func after_each() -> void:
	TalentCatalog.reload()


func test_the_sword_and_shield_tree_loads_and_is_valid() -> void:
	assert_eq(TalentCatalog.errors(), PackedStringArray(), "every tree of data/progression/talents is valid")
	var tree: TalentTree = TalentCatalog.tree(&"sword_shield")
	if not assert_not_null(tree, "the sword and shield has a tree"):
		return
	assert_eq(tree.branch_names, PackedStringArray(["Bulwark", "Steel"]), "its two branches")
	assert_eq(tree.nodes.size(), 30, "30 nodes")
	assert_not_null(TalentCatalog.tree(&"bow"), "the bow has its own tree (N7)")
	assert_eq(TalentCatalog.trees().size(), 2, "two trees in the catalog")
	# The wire order: branch 0, rows 0 to 5, and then branch 1.
	var expected: Array[StringName] = [
		&"ss_b0_bash_stun", &"ss_b0_solid_guard",
		&"ss_b1_rush_knockback", &"ss_b1_hardness", &"ss_b1_repression",
		&"ss_b2_challenge", &"ss_b2_challenge_fortified", &"ss_b2_firmness",
		&"ss_b3_wall_cost", &"ss_b3_reprisal", &"ss_b3_firm_footing",
		&"ss_b4_quick_bash", &"ss_b4_bastion", &"ss_b4_challenge_taunt",
		&"ss_b5_unbreakable",
		&"ss_s0_final_slash", &"ss_s0_sharp_edge",
		&"ss_s1_bash_damage", &"ss_s1_punish", &"ss_s1_from_behind",
		&"ss_s2_rending_thrust", &"ss_s2_thrust_vulnerable", &"ss_s2_haemorrhage",
		&"ss_s3_rush_slow", &"ss_s3_momentum", &"ss_s3_finisher",
		&"ss_s4_heavy_bleed", &"ss_s4_ruthless", &"ss_s4_quick_thrust",
		&"ss_s5_thirst_for_steel",
	]
	assert_eq(tree.names_of((1 << 30) - 1), expected, "the nodes in wire order")
	var letters: String = ""
	for node: TalentNode in tree.nodes:
		letters += node.type_letter()
	assert_eq(letters, "MP" + "MMP" + "AMP" + "MPP" + "VPM" + "P" + "MP" + "MPP" + "AMP" + "MPP" + "MPV" + "P",
			"the type of each node, row by row (Hardness is an M: it improves two abilities)")
	assert_eq(tree.index_of(&"ss_b5_unbreakable"), 14, "the capstone of the first branch is bit 14")
	assert_eq(tree.mask_of([&"ss_b0_solid_guard", &"no_existe"]), 1 << 1, "a mask from names (the unknown ones are ignored)")
	TalentCatalog.reload()
	assert_eq(TalentCatalog.trees().size(), 2, "reloading reads the folder again")


## The bow's tree (N7, the other half of CMB-52): 30 nodes in wire order, the two branch abilities that its A nodes
## open, no variant (its upgrades are server fields) and the passives of its P nodes.
func test_the_bow_tree_loads_and_is_valid() -> void:
	assert_eq(TalentCatalog.errors(), PackedStringArray(), "every tree of data/progression/talents is valid")
	var tree: TalentTree = TalentCatalog.tree(&"bow")
	if not assert_not_null(tree, "the bow has a tree"):
		return
	assert_eq(tree.branch_names, PackedStringArray(["Marksman", "Tracker"]), "its two branches")
	assert_eq(tree.nodes.size(), 30, "30 nodes")
	var expected: Array[StringName] = [
		&"bw_m0_drawn_damage", &"bw_m0_steady_eye",
		&"bw_m1_volley_damage", &"bw_m1_flanking", &"bw_m1_taut_string",
		&"bw_m2_piercing_shot", &"bw_m2_piercing_damage", &"bw_m2_hawk_eye",
		&"bw_m3_slowing_damage", &"bw_m3_steady_shooter", &"bw_m3_quick_hand",
		&"bw_m4_piercing_armor", &"bw_m4_elite_aim", &"bw_m4_drawn_armor",
		&"bw_m5_killing_shot",
		&"bw_t0_evasive_damage", &"bw_t0_harass",
		&"bw_t1_slowing_duration", &"bw_t1_elusive", &"bw_t1_tainted_tip",
		&"bw_t2_poison_arrow", &"bw_t2_poison_duration", &"bw_t2_toxins",
		&"bw_t3_volley_poison", &"bw_t3_hit_and_run", &"bw_t3_venom_rush",
		&"bw_t4_evasive_damage_2", &"bw_t4_harrying", &"bw_t4_poison_pulse",
		&"bw_t5_plague",
	]
	assert_eq(tree.names_of((1 << 30) - 1), expected, "the nodes in wire order")
	var letters: String = ""
	for node: TalentNode in tree.nodes:
		letters += node.type_letter()
	assert_eq(letters, "MP" + "MPP" + "AMP" + "MPP" + "MPM" + "P" + "MP" + "MPP" + "AMP" + "MPP" + "MPM" + "P",
			"the type of each node, row by row (no V node: the bow has no catalog variant)")
	assert_eq([tree.index_of(&"bw_m5_killing_shot"), tree.index_of(&"bw_t5_plague")], [14, 29],
			"the capstones are bits 14 and 29")
	# The whole Tracker branch (15 points at level 25): valid, and this is what it gives.
	var tracker: Array[StringName] = expected.slice(15)
	var mask: int = tree.mask_of(tracker)
	assert_eq(TalentRules.errors_of_mask(tree, mask, 15, 25), PackedStringArray(), "the 15 nodes of a branch are a valid build")
	var set: TalentSet = TalentCatalog.build_set(tree, mask)
	assert_eq(set.unlocked_ability_ids, PackedInt32Array([CombatCatalog.ability_id(&"bow_poison_arrow")]),
			"its A node opens Poison Arrow")
	assert_eq(set.variant_ids, PackedInt32Array(), "and there is no variant")
	var passive_names: Array[StringName] = []
	for passive_id: int in set.passive_ids:
		passive_names.append(PassiveCatalog.passive(passive_id).name)
	assert_eq(passive_names, [&"harass", &"elusive", &"tainted_tip", &"toxins", &"hit_and_run", &"venom_rush",
			&"harrying", &"plague"], "the passives of its P nodes")
	var improved: Array = set.ability_modifiers.keys()
	improved.sort()
	assert_eq(improved, [CombatCatalog.ability_id(&"bow_evasive_shot"), CombatCatalog.ability_id(&"bow_poison_arrow"),
			CombatCatalog.ability_id(&"bow_slowing_shot"), CombatCatalog.ability_id(&"bow_volley")],
			"the abilities its M nodes improve")
	assert_eq(set.attack_modifiers.keys(), [], "the Tracker branch improves no attack")
	# The A node of the other branch opens Piercing Arrow, and its two nodes on the drawn shot only count at full draw.
	var marksman: TalentSet = TalentCatalog.build_set(tree, tree.mask_of([&"bw_m2_piercing_shot", &"bw_m0_drawn_damage",
			&"bw_m4_drawn_armor"]))
	assert_eq(marksman.unlocked_ability_ids, PackedInt32Array([CombatCatalog.ability_id(&"bow_piercing_shot")]),
			"the Marksman A node opens Piercing Arrow")
	var drawn: Array = marksman.attack_modifiers[CombatCatalog.attack_id(&"bow_drawn")]
	if assert_eq(drawn.size(), 2, "and its two nodes improve the drawn shot"):
		assert_true((drawn[0] as ActionModifier).full_charge_only and (drawn[1] as ActionModifier).full_charge_only,
				"only at full draw")


func test_the_gates_of_a_tree() -> void:
	var points: Array[int] = []
	var levels: Array[int] = []
	for tier: int in TalentRules.TIERS:
		points.append(TalentRules.tier_points(tier))
		levels.append(TalentRules.tier_level(tier))
	assert_eq(points, [0, 2, 4, 6, 8, 10], "points in the branch that open each row")
	assert_eq(levels, [1, 1, 8, 14, 20, 25], "the level each row asks for")
	var tree: TalentTree = TalentCatalog.tree(&"sword_shield")
	var solid: int = tree.index_of(&"ss_b0_solid_guard")
	var bash_stun: int = tree.index_of(&"ss_b0_bash_stun")
	var two: int = (1 << solid) | (1 << bash_stun)
	var hardness: int = tree.index_of(&"ss_b1_hardness")
	var repression: int = tree.index_of(&"ss_b1_repression")
	var firmness: int = tree.index_of(&"ss_b2_firmness")
	assert_true(TalentRules.is_valid_mask(tree, 0, 0, 1), "no node is always valid")
	assert_true(TalentRules.is_valid_mask(tree, two, 2, 1), "the two nodes of row 0")
	# Row 2 (the A row) opens with 4 points in the branch under it and at level 8.
	var one_below: PackedStringArray = TalentRules.errors_of_mask(tree, (1 << solid) | (1 << firmness), 2, 8)
	assert_true(_has(one_below, "la fila 2 pide 4 puntos en la rama"),
			"row 2 asks for 4 points under it: one is not enough (%s)" % "; ".join(one_below))
	var four_below: int = two | (1 << hardness) | (1 << repression)
	assert_true(TalentRules.is_valid_mask(tree, four_below | (1 << firmness), 5, 8),
			"with 4 points under it and level 8, yes")
	assert_true(_has(TalentRules.errors_of_mask(tree, four_below | (1 << firmness), 5, 7), "pide nivel 8"),
			"at level 7 the row is closed")
	assert_true(_has(TalentRules.errors_of_mask(tree, four_below | (1 << firmness), 4, 8), "gasta 5 puntos y hay 4"),
			"a fifth node does not fit in 4 points")
	var challenge: int = tree.index_of(&"ss_b2_challenge")
	var fortified: int = tree.index_of(&"ss_b2_challenge_fortified")
	var six: int = four_below | (1 << firmness) | (1 << fortified)
	assert_true(_has(TalentRules.errors_of_mask(tree, six, 6, 8), "pide el nodo ss_b2_challenge"),
			"the modifier of Challenge asks for its A node")
	assert_true(TalentRules.is_valid_mask(tree, six | (1 << challenge), 7, 8), "with it, yes")
	assert_true(_has(TalentRules.errors_of_mask(tree, 1 << 30, 1, 1), "no existen"), "a bit past the tree is not a node")
	assert_true(TalentRules.only_adds(two, two | (1 << firmness)), "adding a node keeps the ones taken")
	assert_false(TalentRules.only_adds(two | (1 << firmness), two), "taking one away is not a change of talents")
	assert_eq(TalentRules.count(two | (1 << firmness)), 3, "count")
	assert_eq(TalentRules.branch_points(tree, two | (1 << firmness), 0), 3, "points in the branch")
	assert_eq(TalentRules.branch_points_below(tree, two | (1 << firmness), 0, 2), 2, "and under row 2")


func test_twenty_points_take_a_capstone_and_nine_nodes_of_the_other_branch() -> void:
	var tree: TalentTree = TalentCatalog.tree(&"sword_shield")
	var bulwark: Array[StringName] = [
		&"ss_b0_bash_stun", &"ss_b0_solid_guard", &"ss_b1_rush_knockback", &"ss_b1_hardness", &"ss_b1_repression",
		&"ss_b2_challenge", &"ss_b2_challenge_fortified", &"ss_b2_firmness", &"ss_b3_wall_cost", &"ss_b3_reprisal",
		&"ss_b5_unbreakable",
	]
	var steel: Array[StringName] = [
		&"ss_s0_final_slash", &"ss_s0_sharp_edge", &"ss_s1_bash_damage", &"ss_s1_punish", &"ss_s1_from_behind",
		&"ss_s2_rending_thrust", &"ss_s2_thrust_vulnerable", &"ss_s2_haemorrhage", &"ss_s3_momentum",
	]
	var mask: int = tree.mask_of(bulwark + steel)
	assert_eq(TalentRules.count(mask), 20, "20 points")
	assert_eq(TalentRules.branch_points(tree, mask, 0), 11, "11 in Bulwark, capstone included")
	assert_eq(TalentRules.branch_points(tree, mask, 1), 9, "and 9 in Steel")
	assert_eq(TalentRules.errors_of_mask(tree, mask, 20, 25), PackedStringArray(), "it is a valid build at level 25")
	assert_true(_has(TalentRules.errors_of_mask(tree, mask, 19, 25), "gasta 20 puntos y hay 19"),
			"with mastery 19 there is one point less")
	# Both capstones do not fit: 22 points.
	var both: int = mask | (1 << tree.index_of(&"ss_s5_thirst_for_steel"))
	assert_true(_has(TalentRules.errors_of_mask(tree, both, 20, 25), "gasta 21 puntos y hay 20"), "two capstones do not fit")
	assert_true(_has(TalentRules.errors_of_mask(tree, both, 21, 25), "dos capstone"), "and are not allowed either")
	# What it gives.
	var set: TalentSet = TalentCatalog.build_set(tree, mask)
	assert_eq(set.family, &"sword_shield")
	assert_eq(set.node_ids.size(), 20, "the names of the 20 nodes")
	var passive_names: Array[StringName] = []
	for passive_id: int in set.passive_ids:
		passive_names.append(PassiveCatalog.passive(passive_id).name)
	assert_eq(passive_names, [&"solid_guard", &"repression", &"firmness", &"reprisal", &"unbreakable", &"sharp_edge",
			&"punish", &"from_behind", &"haemorrhage", &"momentum"], "the passives of its P nodes")
	var bash: int = CombatCatalog.ability_id(&"shield_bash")
	var rush: int = CombatCatalog.ability_id(&"shield_rush")
	var wall: int = CombatCatalog.ability_id(&"shield_wall")
	var challenge: int = CombatCatalog.ability_id(&"sword_challenge")
	var thrust: int = CombatCatalog.ability_id(&"sword_rending_thrust")
	var improved: Array = set.ability_modifiers.keys()
	improved.sort()
	assert_eq(improved, [bash, rush, wall, challenge, thrust], "the abilities its M nodes improve")
	assert_eq((set.modifiers_of_ability(bash) as Array).size(), 3, "Shield Bash: the stun, Hardness and the damage")
	assert_eq((set.modifiers_of_ability(rush) as Array).size(), 2, "Shield Rush: the knockback and Hardness")
	assert_eq(set.attack_modifiers.keys(), [CombatCatalog.attack_id(&"sword_light_3")], "and the third light attack")
	assert_eq(set.unlocked_ability_ids, PackedInt32Array([challenge, thrust]), "the abilities its A nodes open")
	assert_eq(set.variant_ids, PackedInt32Array(), "no variant in this build")
	assert_true(set.has_modifiers(), "it has modifiers")
	# With Quick Bash instead of Bastion, the variant goes on the bar in place of Shield Bash.
	var with_variant: TalentSet = TalentCatalog.build_set(tree, (1 << tree.index_of(&"ss_b4_quick_bash")))
	assert_eq(with_variant.variant_ids, PackedInt32Array([CombatCatalog.ability_id(&"shield_bash_2")]), "the variant")
	assert_eq(with_variant.variant_base_ids, PackedInt32Array([bash]), "replaces Shield Bash")
	assert_eq(TalentCatalog.build_set(null, 1).node_ids.size(), 0, "without a tree there is nothing")


func test_resetting_a_tree_costs_four_per_level_and_ten_per_mastery() -> void:
	assert_eq(TalentRules.reset_cost(60, 20), 440, "440 at level 60 with mastery 20")
	assert_eq(TalentRules.reset_cost(30, 10), 220, "120 + 100")
	assert_eq(TalentRules.reset_cost(60, 4), 0, "free with mastery under 5")
	assert_eq(TalentRules.reset_cost(14, 20), 0, "free under level 15")
	assert_eq(TalentRules.reset_cost(15, 5), 110, "60 + 50 from the thresholds on")


func test_the_catalog_rejects_a_malformed_tree() -> void:
	var good: TalentTree = TalentCatalog.tree(&"sword_shield")
	assert_eq(TalentCatalog.errors_of_tree(good), PackedStringArray(), "the shipped tree is valid")
	var cases: Array[Dictionary] = [
		{"what": "a node is missing", "fragment": "nodos (son 30)", "mutate":
			func(tree: TalentTree) -> void: tree.nodes.remove_at(29)},
		{"what": "a repeated id", "fragment": "id repetido", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[1].id = &"ss_b0_bash_stun"},
		{"what": "a bad id", "fragment": "no cumple", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[1].id = &"Sólido"},
		{"what": "a node of two types", "fragment": "un solo tipo", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[0].passives = [tree.nodes[1].passives[0]]},
		{"what": "a node with nothing", "fragment": "un solo tipo", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[1].passives = []},
		{"what": "a passive that is not in the closed set", "fragment": "no está en el conjunto cerrado", "mutate":
			func(tree: TalentTree) -> void:
				var stranger := PassiveDefinition.new()
				stranger.id = &"no_existe"
				tree.nodes[1].passives = [stranger]},
		{"what": "a passive that gives maximum health", "fragment": "da vida máxima", "mutate":
			func(tree: TalentTree) -> void:
				var copy: PassiveDefinition = tree.nodes[1].passives[0].duplicate() as PassiveDefinition
				copy.statistic = PassiveDefinition.Statistic.MAX_HEALTH
				tree.nodes[1].passives = [copy]},
		{"what": "a passive of another family", "fragment": "es de otra familia", "mutate":
			func(tree: TalentTree) -> void:
				var copy: PassiveDefinition = tree.nodes[1].passives[0].duplicate() as PassiveDefinition
				copy.family = &"bow"
				tree.nodes[1].passives = [copy]},
		{"what": "an A node with an ability of another weapon", "fragment": "no está en la reserva del arma", "mutate":
			func(tree: TalentTree) -> void:
				tree.nodes[5].unlock_ability = load("res://data/combat/bow/abilities/bow_volley.tres") as AbilityDefinition},
		{"what": "a V node with a base ability", "fragment": "es una variante del catálogo", "mutate":
			func(tree: TalentTree) -> void:
				tree.nodes[11].variant = load("res://data/combat/sword_shield/abilities/shield_bash.tres") as AbilityDefinition},
		{"what": "a modifier of an attack of another weapon", "fragment": "un ataque que no es del arma", "mutate":
			func(tree: TalentTree) -> void:
				var modifier := ActionModifier.new()
				modifier.attack = load("res://data/combat/bow/bow_quick.tres") as AttackDefinition
				modifier.damage_add = 5
				tree.nodes[0].modifiers.append(modifier)},
		{"what": "a modifier that changes nothing", "fragment": "un modificador cambia algo", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[0].modifiers[0].stun_add_s = 0.0},
		{"what": "a requirement that is not in the tree", "fragment": "no está en el árbol", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[6].requires = &"ss_b2_no_existe"},
		{"what": "a requirement of the other branch", "fragment": "de su rama", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[6].requires = &"ss_s0_sharp_edge"},
		{"what": "a capstone outside the last row", "fragment": "solo el capstone de la fila 5 lo es", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[1].capstone = true},
		{"what": "a row with the wrong number of nodes", "fragment": "nodos en la fila", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[3].tier = 0},
		{"what": "a node without texts", "fragment": "faltan display_name", "mutate":
			func(tree: TalentTree) -> void: tree.nodes[1].display_name = ""},
		{"what": "an unknown family", "fragment": "la familia de arma no existe", "mutate":
			func(tree: TalentTree) -> void: tree.family = &"hacha"},
		{"what": "a branch without a name", "fragment": "ramas (son 2)", "mutate":
			func(tree: TalentTree) -> void: tree.branch_names = PackedStringArray(["Bulwark"])},
	]
	for case: Dictionary in cases:
		var tree: TalentTree = good.duplicate(true) as TalentTree
		(case["mutate"] as Callable).call(tree)
		var errors: PackedStringArray = TalentCatalog.errors_of_tree(tree)
		assert_true(_has(errors, case["fragment"]), "%s: %s" % [case["what"], "; ".join(errors)])
	# A family cannot have two trees.
	var repeated: Dictionary = TalentCatalog.build_from_trees([good, good.duplicate(true) as TalentTree])
	assert_true(_has(repeated["errors"], "repetido"), "two trees for one family")
	assert_eq((repeated["trees"] as Dictionary).size(), 1, "only the first stays")


func _has(errors: PackedStringArray, fragment: String) -> bool:
	for message: String in errors:
		if message.contains(fragment):
			return true
	return false
