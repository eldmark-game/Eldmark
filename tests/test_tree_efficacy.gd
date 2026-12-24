extends TestCase
## The budget of the talent trees, measured with the server (PRG-51; docs/advancement.md §7.1 and §10.1): the
## efficacy E of the four canonical builds of 20 points of every tree against no talents ([TreeEfficacy]). The trees
## are above the 8 % of the budget today (docs/advancement.md §7.2), so what is checked here is the measurement and
## not the figures: that every build is valid and counted, that the tree helps, that the validator flags exactly the
## builds that are over, that a build seeded on purpose over the budget is detected and that the figure is the same
## on every run. [code]tools/combat_balance.gd --trees=all[/code] is the one that says which builds are over.


func _init() -> void:
	# A few dozen windows against a network-less server: more than the runner's 30 s per phase.
	phase_timeout_msec = 900000


## Every tree: its four builds spend 20 points in a valid way, every measurement counts and the tree helps; the
## validator's errors are exactly the builds above the budget.
func test_every_tree_is_measured() -> void:
	var efficacy := TreeEfficacy.new(tree)
	var measured: int = 0
	for family: StringName in TalentCatalog.trees():
		var talent_tree: TalentTree = TalentCatalog.tree(family)
		var result: Dictionary = await efficacy.measure_tree(family)
		var over: int = 0
		for build: Dictionary in result["builds"]:
			measured += 1
			var label: String = "%s, %s of branch %d" % [family, build["kind"], int(build["branch"])]
			var mask: int = int(build["mask"])
			assert_eq(TalentRules.count(mask), TalentRules.MAX_POINTS, "%s: 20 points" % label)
			assert_true(TalentRules.errors_of_mask(talent_tree, mask, TalentRules.MAX_POINTS, 60).is_empty(),
					"%s: a build a level 60 character can hold" % label)
			assert_eq(int(build["timeouts"]), 0, "%s: the attacker lands hits in every window" % label)
			assert_true(int(build["defense_hits"]) > 0, "%s: the defense measurement counts hits" % label)
			assert_true(float(build["efficacy"]) > 1.0, "%s: the tree helps (E = %.3f)" % [label, build["efficacy"]])
			if float(build["efficacy"]) > 1.0 + TreeEfficacy.BUDGET:
				over += 1
		assert_eq(TreeEfficacy.errors_of(result).size(), over,
				"%s: the validator flags exactly the builds over the budget" % family)
	assert_eq(measured, TalentCatalog.trees().size() * 4, "four builds per tree")


## Nothing in the measurement is random: the same build gives the same figure on every run.
func test_the_figure_is_the_same_on_every_run() -> void:
	var efficacy := TreeEfficacy.new(tree)
	var mask: int = int(TreeEfficacy.builds(TalentCatalog.tree(&"sword_shield"))[0]["mask"])
	var first: Dictionary = await efficacy.measure(&"sword_shield", mask)
	var second: Dictionary = await efficacy.measure(&"sword_shield", mask)
	assert_eq(float(second["offense"]), float(first["offense"]), "the same offense (%.4f)" % float(first["offense"]))
	assert_eq(float(second["defense"]), float(first["defense"]), "the same defense (%.4f)" % float(first["defense"]))
	assert_eq(float(second["efficacy"]), float(first["efficacy"]), "the same E (%.4f)" % float(first["efficacy"]))


## A build that is not a tree and gives 60 % more damage with every light attack is over the budget; without talents
## the same windows give 1.
func test_a_build_over_the_budget_is_detected() -> void:
	var efficacy := TreeEfficacy.new(tree)
	var set := TalentSet.new()
	set.family = &"sword_shield"
	var modifier := ActionModifier.new()
	modifier.attack = load("res://data/combat/sword_shield/sword_light_1.tres") as AttackDefinition
	modifier.damage_scale = 1.6
	set.attack_modifiers[CombatCatalog.attack_id(&"sword_light_1")] = [modifier]
	var result: Dictionary = await efficacy.measure_set(&"sword_shield", set, PackedInt32Array())
	assert_true(float(result["efficacy"]) > 1.0 + TreeEfficacy.BUDGET,
			"60 %% more damage on the light attack is over the budget (E = %.3f)" % result["efficacy"])
	var none: Dictionary = await efficacy.measure_set(&"sword_shield", null, PackedInt32Array())
	assert_near(float(none["efficacy"]), 1.0, 0.05, "no talents, no change (E = %.3f)" % none["efficacy"])
