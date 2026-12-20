extends TestCase
## The client clip planner resolves the ability of a bar slot through the picks when it is given the state (CMB-45);
## without it, through the weapon's default bar (the picks do not travel to whoever is not the owner).


func test_the_planner_resolves_the_bar_through_the_picks() -> void:
	var weapon: WeaponTicks = CombatCatalog.weapon(CombatCatalog.weapon_id(&"sword_shield"))
	var state: CombatState = CombatState.initial(CombatCatalog.rules(), weapon.id, 0)
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 0),
			weapon.slot_ability_id(0, weapon.default_pick(0)), "without a state, the default bar")
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 0, state), CombatCatalog.ability_id(&"shield_bash"),
			"with the default picks, the shield bash")
	# A permutation of the pool: [2, 3, 1] -> rush, wall, bash.
	state.set_pick(0, 2)
	state.set_pick(1, 3)
	state.set_pick(2, 1)
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 0, state), CombatCatalog.ability_id(&"shield_rush"),
			"slot 1 follows its pick (2)")
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 1, state), CombatCatalog.ability_id(&"shield_wall"),
			"slot 2 follows its pick (3)")
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 2, state), CombatCatalog.ability_id(&"shield_bash"),
			"slot 3 follows its pick (1)")
	state.set_pick(0, 0)
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 0, state), 0, "a pick of 0 is an empty slot")
	assert_eq(CombatClipPlanner.ability_of_slot(weapon, 3, state), CombatCatalog.consumable_ids()[0],
			"slot 3 is still the potion")
