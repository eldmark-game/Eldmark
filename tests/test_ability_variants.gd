extends TestCase
## Catalog variants (PRG-19, docs/weapons.md section 3.2): `<id>_2` improves an ability of its own weapon's pool,
## differs from it in at least one predicted field and in no server field, and there are at most two per weapon.
## The shipped ones (Quick Bash and Quick Thrust, with the two branch abilities of the sword and shield), the two
## branch abilities of the bow (CMB-52, N7, which has no variants) and the mistakes the catalog detects.


func after_each() -> void:
	CombatCatalog.reload()


func test_the_sword_and_shield_pool_carries_its_branch_abilities_and_variants() -> void:
	var tables: CombatTables = CombatCatalog.tables()
	assert_eq(tables.errors, PackedStringArray(), "the data of data/combat is valid")
	var sword: WeaponTicks = tables.weapon(CombatCatalog.weapon_id(&"sword_shield"))
	assert_eq(sword.ability_pool_ids.size(), 7, "3 base + 2 branch + 2 variants")
	assert_eq(sword.default_picks, PackedInt32Array([1, 2, 3]), "the default bar is still the base triple")
	var bash: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"shield_bash"))
	var quick_bash: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"shield_bash_2"))
	assert_eq(quick_bash.upgrade_of_id, bash.id, "Quick Bash improves Shield Bash")
	assert_eq(bash.cooldown_ticks, 720, "12 s")
	assert_eq(quick_bash.cooldown_ticks, 600, "10 s")
	assert_eq(quick_bash.weapon_id, sword.id, "the variant belongs to the weapon")
	assert_eq(quick_bash.slot, -1, "and to no fixed slot: it is chosen through the picks")
	assert_eq(quick_bash.hit.stun_ticks, bash.hit.stun_ticks, "what only the server uses is the same")
	var thrust: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"sword_rending_thrust"))
	var quick_thrust: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"sword_rending_thrust_2"))
	assert_eq(quick_thrust.upgrade_of_id, thrust.id, "Quick Thrust improves Rending Thrust")
	assert_eq(quick_thrust.cooldown_ticks, 600, "10 s")
	assert_eq([CombatCatalog.pool_index(&"sword_shield", bash.id), CombatCatalog.pool_index(&"sword_shield", thrust.id),
			CombatCatalog.pool_index(&"sword_shield", quick_bash.id), CombatCatalog.pool_index(&"sword_shield", quick_thrust.id)],
			[1, 5, 6, 7], "their places in the pool")
	var bow: WeaponTicks = tables.weapon(CombatCatalog.weapon_id(&"bow"))
	assert_eq(bow.ability_pool_ids.size(), 5, "the bow: its three and the two branch abilities, and no variant")
	assert_eq(bow.default_picks, PackedInt32Array([1, 2, 3]), "its default bar is still the base triple")


func test_the_branch_abilities_are_what_the_design_says() -> void:
	var challenge: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"sword_challenge"))
	assert_eq(challenge.cooldown_ticks, 1200, "Challenge: 20 s")
	assert_near(challenge.hit.shape.range_m, 6.0, 0.001, "6 m around (the cap of V9)")
	assert_near(challenge.hit.shape.angle_deg, 360.0, 0.001, "360 degrees")
	assert_eq(challenge.hit.base_damage, 0, "it does no damage")
	assert_eq(challenge.taunt_ticks, 240, "it taunts for 4 s (when the threat table exists)")
	if assert_eq(challenge.self_statuses.size(), 1, "it fortifies the caster"):
		var fortified: StatusApplicationTicks = challenge.self_statuses[0]
		assert_eq(fortified.status_id, CombatCatalog.status_id(&"fortified"))
		assert_near(fortified.magnitude, 0.15, 0.0001, "15 %")
		assert_eq(fortified.duration_ticks, 240, "for 4 s")
	var thrust: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"sword_rending_thrust"))
	assert_eq(thrust.cooldown_ticks, 720, "Rending Thrust: 12 s")
	assert_near(thrust.hit.shape.range_m, 3.0, 0.001, "3 m")
	assert_near(thrust.hit.shape.angle_deg, 40.0, 0.001, "40 degrees")
	assert_eq(thrust.hit.base_damage, 110, "110")
	assert_eq(thrust.hit.damage_type, DamageFormula.DamageType.PIERCE, "piercing")
	if assert_eq(thrust.hit.on_hit_statuses.size(), 1, "it applies vulnerable"):
		var vulnerable: StatusApplicationTicks = thrust.hit.on_hit_statuses[0]
		assert_eq(vulnerable.status_id, CombatCatalog.status_id(&"vulnerable"))
		assert_near(vulnerable.magnitude, 0.1, 0.0001, "+10 %")
		assert_eq(vulnerable.duration_ticks, 360, "for 6 s")


## The bow's branch abilities (CMB-52, N7; docs/weapons.md section 4.2): Piercing Arrow (16 s, 70 m/s, 140 piercing)
## and Poison Arrow (16 s, 55 m/s, 50 piercing and `poisoned`: 20 per second for 5 s, up to 2 stacks).
func test_the_bow_branch_abilities_are_what_the_design_says() -> void:
	var bow: WeaponTicks = CombatCatalog.tables().weapon(CombatCatalog.weapon_id(&"bow"))
	var piercing: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"bow_piercing_shot"))
	assert_eq(piercing.cooldown_ticks, 960, "Piercing Arrow: 16 s")
	assert_eq([piercing.cast_ticks, piercing.active_ticks, piercing.recovery_ticks], [30, 1, 18], "0.5 / 1 tick / 0.3")
	assert_near(piercing.projectile_speed_mps, 70.0, 0.001, "70 m/s")
	assert_eq(piercing.projectile_count, 1, "one arrow")
	assert_eq(piercing.hit.base_damage, 140, "140")
	assert_eq(piercing.hit.damage_type, DamageFormula.DamageType.PIERCE, "piercing")
	assert_eq(piercing.hit.on_hit_statuses.size(), 0, "it applies no status")
	assert_eq(piercing.upgrade_of_id, 0, "and it is not a variant: the bow has none")
	assert_eq(piercing.weapon_id, bow.id, "it belongs to the bow")
	assert_eq(piercing.slot, -1, "and to no fixed slot: it is chosen through the picks")
	var poison: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(&"bow_poison_arrow"))
	assert_eq(poison.cooldown_ticks, 960, "Poison Arrow: 16 s (with 14 s the bow's strongest triple is over V5's 25 %)")
	assert_eq([poison.cast_ticks, poison.active_ticks, poison.recovery_ticks], [21, 1, 18], "0.35 / 1 tick / 0.3")
	assert_near(poison.projectile_speed_mps, 55.0, 0.001, "55 m/s")
	assert_eq(poison.hit.base_damage, 50, "50")
	assert_eq(poison.hit.damage_type, DamageFormula.DamageType.PIERCE, "piercing")
	var poisoned: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"poisoned"))
	assert_eq(poison.hit.on_hit_status_id, poisoned.id, "it applies poisoned")
	assert_eq(poison.hit.on_hit_status_applications, 1, "once per hit")
	assert_eq(poison.hit.on_hit_statuses.size(), 0, "and nothing else")
	assert_eq(poisoned.kind, StatusEffectDefinition.Kind.DAMAGE_OVER_TIME, "poisoned: damage over time")
	assert_eq([poisoned.duration_ticks, poisoned.pulse_ticks, poisoned.pulse_amount], [300, 60, 20], "20 per second for 5 s")
	assert_eq([poisoned.stacking, poisoned.max_stacks], [StatusEffectDefinition.Stacking.STACK, 2], "up to 2 stacks")
	assert_eq([CombatCatalog.pool_index(&"bow", piercing.id), CombatCatalog.pool_index(&"bow", poison.id)], [4, 5],
			"their places in the pool")


func test_the_catalog_rejects_a_variant_that_is_not_one() -> void:
	var cases: Array[Dictionary] = [
		{"what": "it changes no predicted field", "fragment": "no cambia ningún campo predicho", "cooldown": 2.0,
				"damage": 0, "id": &"golpe_2", "in_slots": false},
		{"what": "it changes a server field", "fragment": "campos de servidor", "cooldown": 1.5,
				"damage": 90, "id": &"golpe_2", "in_slots": false},
		{"what": "it is not called <base>_2", "fragment": "se llama <base>_2", "cooldown": 1.5,
				"damage": 0, "id": &"golpe_mejorado", "in_slots": false},
		{"what": "it is in the weapon's slots", "fragment": "no en las ranuras", "cooldown": 1.5,
				"damage": 0, "id": &"golpe_2", "in_slots": true},
	]
	for case: Dictionary in cases:
		var base: AbilityDefinition = _ability(&"golpe")
		var variant: AbilityDefinition = _ability(case["id"], case["cooldown"])
		variant.base_damage = case["damage"]
		variant.upgrade_of = base
		var weapon: WeaponDefinition = _weapon(&"arma", &"a")
		weapon.abilities = [base, _ability(&"otro"), _ability(&"otro_mas")]
		weapon.ability_pool = [base, _ability(&"otro"), _ability(&"otro_mas"), variant]
		if case["in_slots"]:
			weapon.abilities[1] = variant
		var tables: CombatTables = CombatCatalog.build_from_resources([CombatRules.new(), weapon])
		assert_true(_has_error(tables.errors, case["fragment"]), "%s: %s" % [case["what"], _errors_text(tables.errors)])


func test_a_variant_improves_an_ability_of_its_own_weapon_and_there_are_at_most_two() -> void:
	# A third variant in the same weapon.
	var weapon: WeaponDefinition = _weapon(&"arma", &"a")
	var bases: Array[AbilityDefinition] = [_ability(&"golpe"), _ability(&"otro"), _ability(&"otro_mas")]
	weapon.abilities = bases
	weapon.ability_pool = [bases[0], bases[1], bases[2], _variant(bases[0]), _variant(bases[1]), _variant(bases[2])]
	var tables: CombatTables = CombatCatalog.build_from_resources([CombatRules.new(), weapon])
	assert_true(_has_error(tables.errors, "variantes (como mucho 2)"), _errors_text(tables.errors))
	# A variant of a variant.
	var chain: WeaponDefinition = _weapon(&"arma", &"b")
	var first: AbilityDefinition = _variant(_ability(&"golpe"))
	var second: AbilityDefinition = _ability(&"golpe_2_2", 1.0)
	second.upgrade_of = first
	chain.abilities = [_ability(&"golpe"), _ability(&"otro"), _ability(&"otro_mas")]
	chain.ability_pool = [chain.abilities[0], chain.abilities[1], chain.abilities[2], first, second]
	tables = CombatCatalog.build_from_resources([CombatRules.new(), chain])
	assert_true(_has_error(tables.errors, "no mejora otra variante"), _errors_text(tables.errors))
	# A variant whose base belongs to another weapon.
	var owner: WeaponDefinition = _weapon(&"arma", &"c")
	var other: WeaponDefinition = _weapon(&"otra", &"d")
	owner.abilities = [_ability(&"golpe"), _ability(&"otro"), _ability(&"otro_mas")]
	owner.ability_pool = [owner.abilities[0], owner.abilities[1], owner.abilities[2]]
	other.abilities = [_ability(&"ajeno"), _ability(&"ajeno2"), _ability(&"ajeno3")]
	other.ability_pool = [other.abilities[0], other.abilities[1], other.abilities[2], _variant(owner.abilities[0])]
	tables = CombatCatalog.build_from_resources([CombatRules.new(), owner, other])
	assert_true(_has_error(tables.errors, "son del mismo arma"), _errors_text(tables.errors))


# --- Helpers ----------------------------------------------------------------------------------

func _ability(ability_id: StringName, cooldown_s: float = 2.0) -> AbilityDefinition:
	var ability := AbilityDefinition.new()
	ability.id = ability_id
	ability.cast_s = 0.1
	ability.active_s = 0.1
	ability.recovery_s = 0.1
	ability.cooldown_s = cooldown_s
	ability.shape = HitShape.new()
	return ability


## The variant `<base>_2` of [param base]: the same ability with a shorter cooldown.
func _variant(base: AbilityDefinition) -> AbilityDefinition:
	var variant: AbilityDefinition = base.duplicate() as AbilityDefinition
	variant.id = StringName(String(base.id) + "_2")
	variant.cooldown_s = base.cooldown_s - 0.5
	variant.upgrade_of = base
	return variant


## A complete, valid weapon with its own attacks (the ids carry [param suffix]).
func _weapon(weapon_id: StringName, suffix: StringName) -> WeaponDefinition:
	var weapon := WeaponDefinition.new()
	weapon.id = weapon_id
	for i: int in 3:
		var light := AttackDefinition.new()
		light.id = StringName("luz_%d%s" % [i, suffix])
		light.shape = HitShape.new()
		light.combo_window_s = 0.15
		weapon.light_combo.append(light)
	var heavy := AttackDefinition.new()
	heavy.id = StringName("fuerte%s" % suffix)
	heavy.shape = HitShape.new()
	heavy.heavy = true
	heavy.charge_min_s = 0.35
	heavy.charge_max_s = 1.2
	heavy.charge_damage_scale = 1.7
	heavy.stamina_cost = 150
	weapon.heavy_attack = heavy
	var dodge := DodgeDefinition.new()
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.4, 0.75))
	curve.add_point(Vector2(1.0, 0.05))
	dodge.speed_curve = curve
	weapon.dodge = dodge
	weapon.default_picks = PackedInt32Array([1, 2, 3])
	return weapon


func _has_error(errors: PackedStringArray, fragment: String) -> bool:
	for message: String in errors:
		if message.contains(fragment):
			return true
	return false


func _errors_text(errors: PackedStringArray) -> String:
	return "errores: %s" % ["; ".join(errors)]
