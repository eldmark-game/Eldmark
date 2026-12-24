extends TestCase
## Talent modifiers on the server (PRG-19, docs/advancement.md section 7.1): [ModifierSystem] (what each combatant
## has, grouped by ability and by attack, and how it is forgotten) and [CombatDirector] applying them to real hits and
## commits: damage adds and scales, controls, status duration and magnitude, target and self statuses, armor
## penetration (clamped), the shield wall's block stamina and box, the full-charge gate and the untouched path without
## modifiers.
## [br][br]
## There is no network or server: the director receives the bodies and is called tick by tick with
## [method CombatDirector.process_tick], as in test_combat_director.gd.

const VARDHEIM: int = NetProtocol.Realm.VARDHEIM
const SOLMARCH: int = NetProtocol.Realm.SOLMARCH
const ZONE_ID: StringName = &"test_world"
const S: int = 400

var _viewport: SubViewport
var _world: Node3D
var _history: StateHistory
var _director: CombatDirector


func before_each() -> void:
	_viewport = CombatFixture.make_world(tree.root)
	_world = NetHarness.get_world(_viewport)
	_history = StateHistory.new()
	_director = CombatDirector.new(_history, ZONE_ID, _world, SafeAreas.new(),
			CombatFixture.place, _pick_spawn)
	await wait_physics_frames(3)


func after_each() -> void:
	_director = null
	if is_instance_valid(_viewport):
		_viewport.get_parent().remove_child(_viewport)
		_viewport.free()
	_viewport = null
	_world = null
	await wait_process_frames()


# --- Helpers ----------------------------------------------------------------------------------

func _pick_spawn(realm: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(100.0 + float(realm), 0.0, 100.0))


func _body(net_id: int, realm: int, position: Vector3, yaw: float) -> Combatant:
	var entity: NetEntity = CombatFixture.make_entity(_world, net_id, realm, position, yaw)
	_history.add_entity(net_id)
	return _director.add(entity, CombatFixture.make_queue(yaw), null)


## Attacker from Vardheim at the origin facing -Z and a victim from Solmarch 1.5 m in front, facing it.
func _duel() -> Array[Combatant]:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var victim: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	return [attacker, victim]


func _tick(s: int = S) -> void:
	_director.process_tick(s, _world.get_world_3d().direct_space_state)


func _combat_of(combatant: Combatant) -> CombatState:
	return combatant.get_character().combat


func _ability_ticks(ability_name: StringName) -> AbilityTicks:
	var ticks: AbilityTicks = CombatCatalog.ability(CombatCatalog.ability_id(ability_name))
	assert_not_null(ticks, "the ability %s exists" % ability_name)
	return ticks


## Puts [param fighter] in the ability [param ability_name] started at [param action_tick].
func _start_ability(fighter: Combatant, ability_name: StringName, action_tick: int) -> AbilityTicks:
	var ability: AbilityTicks = _ability_ticks(ability_name)
	var combat: CombatState = _combat_of(fighter)
	combat.action = CombatState.Action.ABILITY
	combat.action_id = ability.id
	combat.action_tick = action_tick
	return ability


## The [TalentSet] of the real tree for the nodes [param nodes] of the sword and shield.
func _tree_set(nodes: Array[StringName]) -> TalentSet:
	var tree: TalentTree = TalentCatalog.tree(&"sword_shield")
	assert_not_null(tree, "the sword and shield has a tree")
	return TalentCatalog.build_set(tree, tree.mask_of(nodes))


## The [TalentSet] of the real tree for the nodes [param nodes] of the bow.
func _bow_set(nodes: Array[StringName]) -> TalentSet:
	var tree: TalentTree = TalentCatalog.tree(&"bow")
	assert_not_null(tree, "the bow has a tree")
	return TalentCatalog.build_set(tree, tree.mask_of(nodes))


## Leaves in [param fighter]'s queue the input simulated at [param s] with the camera toward [param point] (the
## canonical ray passes through it), as test_projectiles.gd does to shoot at a target that is not in front of the muzzle.
func _aim_at(fighter: Combatant, s: int, point: Vector3) -> void:
	var look: Vector2 = AimRay.look_for(fighter.entity.get_position(), point, false)
	var input := PlayerInput.new()
	input.tick = s
	input.look_yaw = look.x
	input.look_pitch = look.y
	fighter.queue.reset(s - 1, NetProtocol.neutral_input(s - 1, look.x))
	fighter.queue.push(input.quantized(), 0, s)
	fighter.queue.take(s)


## A [TalentSet] with the [ActionModifier]s of the test, grouped by their ability or attack id as the catalog does.
func _custom_set(modifiers: Array) -> TalentSet:
	var set := TalentSet.new()
	set.family = &"prueba"
	for value: Variant in modifiers:
		var modifier: ActionModifier = value
		if modifier.ability != null:
			var ability_id: int = CombatCatalog.ability_id(modifier.ability.id)
			if not set.ability_modifiers.has(ability_id):
				set.ability_modifiers[ability_id] = []
			(set.ability_modifiers[ability_id] as Array).append(modifier)
		elif modifier.attack != null:
			var attack_id: int = CombatCatalog.attack_id(modifier.attack.id)
			if not set.attack_modifiers.has(attack_id):
				set.attack_modifiers[attack_id] = []
			(set.attack_modifiers[attack_id] as Array).append(modifier)
	return set


func _modifier_ability(ability_name: StringName, fields: Dictionary) -> ActionModifier:
	var modifier := ActionModifier.new()
	modifier.ability = load("res://data/combat/sword_shield/abilities/%s.tres" % ability_name) as AbilityDefinition
	assert_not_null(modifier.ability, "the ability definition %s loads" % ability_name)
	_apply_fields(modifier, fields)
	return modifier


func _modifier_attack(attack_name: StringName, fields: Dictionary) -> ActionModifier:
	var modifier := ActionModifier.new()
	modifier.attack = load("res://data/combat/sword_shield/%s.tres" % attack_name) as AttackDefinition
	assert_not_null(modifier.attack, "the attack definition %s loads" % attack_name)
	_apply_fields(modifier, fields)
	return modifier


func _apply_fields(modifier: ActionModifier, fields: Dictionary) -> void:
	for key: String in fields:
		modifier.set(key, fields[key])


func _status_definition(status_name: StringName) -> StatusEffectDefinition:
	var definition: StatusEffectDefinition = load("res://data/combat/shared/status/%s.tres" % status_name) \
			as StatusEffectDefinition
	assert_not_null(definition, "the status definition %s loads" % status_name)
	return definition


func _give_custom(combatant: Combatant, modifiers: Array) -> void:
	_director.modifiers.set_sets(combatant, [_custom_set(modifiers)])


func _effect_of(combatant: Combatant, status_name: StringName) -> StatusSystem.ActiveEffect:
	return _director.status.find(combatant, CombatCatalog.status_id(status_name))


# --- The system -------------------------------------------------------------------------------

func test_modifier_system_groups_sets_by_combatant_ability_and_attack() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var modifiers: ModifierSystem = _director.modifiers
	var bash: int = CombatCatalog.ability_id(&"shield_bash")
	var rush: int = CombatCatalog.ability_id(&"shield_rush")
	var wall: int = CombatCatalog.ability_id(&"shield_wall")
	var light_1: int = CombatCatalog.attack_id(&"sword_light_1")
	var light_3: int = CombatCatalog.attack_id(&"sword_light_3")
	var mixed: TalentSet = _tree_set([&"ss_b0_bash_stun", &"ss_b1_hardness", &"ss_s0_final_slash"])
	assert_true(mixed.has_modifiers(), "the set of the test has modifiers")
	assert_false(modifiers.has(attacker.get_id()), "nobody starts with modifiers")
	assert_true(modifiers.of_ability(attacker, bash).is_empty(), "without sets there are no modifiers")
	modifiers.set_sets(attacker, [mixed])
	assert_true(modifiers.has(attacker.get_id()), "the attacker now has modifiers")
	assert_eq(modifiers.sets_of(attacker), [mixed], "its set is kept")
	assert_true(modifiers.sets_of(victim).is_empty(), "the victim has none")
	assert_true(modifiers.sets_of(null).is_empty(), "a null combatant has none")
	assert_eq((modifiers.of_ability(attacker, bash) as Array).size(), 2, "Shield Bash: the stun and Hardness")
	assert_eq((modifiers.of_ability(attacker, rush) as Array).size(), 1, "Shield Rush: Hardness")
	assert_true(modifiers.of_ability(attacker, wall).is_empty(), "the wall has none in this set")
	assert_eq((modifiers.of_attack(attacker, light_3) as Array).size(), 1, "the third light attack: Final Slash")
	assert_true(modifiers.of_attack(attacker, light_1).is_empty(), "the first light attack has none")
	assert_true(modifiers.of_ability(attacker, 0).is_empty(), "ability 0 has none")
	assert_true(modifiers.of_attack(attacker, 0).is_empty(), "attack 0 has none")
	assert_true(modifiers.of_ability(null, bash).is_empty(), "a null combatant has none")
	assert_true(modifiers.of_ability(victim, bash).is_empty(), "another combatant has none")
	# Two sets: the modifiers of the first come before those of the second.
	var stun_only: TalentSet = _tree_set([&"ss_b0_bash_stun"])
	modifiers.set_sets(attacker, [mixed, stun_only])
	var both: Array = modifiers.of_ability(attacker, bash)
	if assert_eq(both.size(), 3, "both sets add up"):
		assert_true(both[0] == (mixed.modifiers_of_ability(bash) as Array)[0], "the first set goes first")
		assert_true(both[2] == (stun_only.modifiers_of_ability(bash) as Array)[0], "and the second after it")
	# The list given is copied and anything that is not a TalentSet is ignored.
	var list: Array = [stun_only]
	modifiers.set_sets(attacker, list)
	list.clear()
	assert_eq(modifiers.sets_of(attacker).size(), 1, "the system copies the list")
	modifiers.set_sets(attacker, [])
	assert_false(modifiers.has(attacker.get_id()), "an empty list clears the sets")
	modifiers.set_sets(attacker, [mixed])
	modifiers.set_sets(attacker, [null, 5, &"x"])
	assert_false(modifiers.has(attacker.get_id()), "a list without TalentSet clears them")
	modifiers.set_sets(null, [mixed])
	assert_false(modifiers.has(0), "a null combatant is ignored")
	modifiers.set_sets(attacker, [mixed])
	modifiers.set_sets(victim, [mixed])
	modifiers.clear(attacker.get_id())
	assert_false(modifiers.has(attacker.get_id()), "clear forgets one combatant")
	assert_true(modifiers.has(victim.get_id()), "and not the others")
	modifiers.clear_all()
	assert_false(modifiers.has(victim.get_id()), "clear_all forgets everyone")


func test_the_director_forgets_modifiers_when_a_body_leaves_or_the_zone_clears() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var set: TalentSet = _tree_set([&"ss_b0_bash_stun"])
	_director.modifiers.set_sets(attacker, [set])
	_director.modifiers.set_sets(victim, [set])
	_director.remove(attacker.get_id(), S)
	assert_false(_director.modifiers.has(attacker.get_id()), "removing the body forgets its modifiers")
	assert_true(_director.modifiers.has(victim.get_id()), "and keeps the others")
	_director.modifiers.set_sets(attacker, [set])
	_director.clear()
	assert_false(_director.modifiers.has(attacker.get_id()), "clearing the zone forgets everyone")
	assert_false(_director.modifiers.has(victim.get_id()), "both of them")


# --- Hits -------------------------------------------------------------------------------------

func test_talent_modifiers_add_and_multiply_the_damage_of_an_ability() -> void:
	# The real tree: Hardness (×1.02 to Shield Bash) and the Steel node (+3 damage) improve the same ability.
	var duel: Array[Combatant] = _duel()
	_director.modifiers.set_sets(duel[0], [_tree_set([&"ss_b1_hardness", &"ss_s1_bash_damage"])])
	var bash: AbilityTicks = _start_ability(duel[0], &"shield_bash", S - _ability_ticks(&"shield_bash").cast_ticks)
	_tick()
	assert_eq(duel[1].health, 1000 - 64, "(60 + 3) × 1.02 = 64.26, rounded to 64")
	# Two modifiers on the same ability: the adds sum and the scales multiply.
	var attacker: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var victim: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -1.5), PI)
	_give_custom(attacker, [
		_modifier_ability(&"shield_bash", {"damage_add": 20, "damage_scale": 2.0}),
		_modifier_ability(&"shield_bash", {"damage_add": 10, "damage_scale": 1.5}),
	])
	_start_ability(attacker, &"shield_bash", S + 100 - bash.cast_ticks)
	_tick(S + 100)
	assert_eq(victim.health, 1000 - 270, "(60 + 20 + 10) × 2.0 × 1.5 = 270")


func test_talent_modifiers_extend_the_stun_and_the_push_of_the_abilities() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var bash: AbilityTicks = _ability_ticks(&"shield_bash")
	_director.modifiers.set_sets(attacker, [_tree_set([&"ss_b0_bash_stun"])])
	_start_ability(attacker, &"shield_bash", S - bash.cast_ticks)
	_tick()
	assert_eq(_combat_of(victim).action, CombatState.Action.STUN, "Shield Bash stuns")
	assert_eq(_combat_of(victim).cc_until_tick, S + 60, "0.8 s + 0.2 s")
	assert_eq(victim.health, 1000 - 60, "and its damage is unchanged")
	# Shield Rush: its node adds 0.5 m/s to the push and nothing else.
	var rusher: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var target: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -1.5), PI)
	var rush: AbilityTicks = _ability_ticks(&"shield_rush")
	_director.modifiers.set_sets(rusher, [_tree_set([&"ss_b1_rush_knockback"])])
	_start_ability(rusher, &"shield_rush", S + 100 - rush.cast_ticks)
	_tick(S + 100)
	assert_eq(_combat_of(target).action, CombatState.Action.STAGGER, "Shield Rush staggers")
	assert_eq(_combat_of(target).cc_until_tick, S + 100 + 24, "0.4 s")
	assert_vec_near(_combat_of(target).knockback, Vector2(0.0, -6.5), 0.01, "6 m/s + 0.5 m/s away from the rusher")
	assert_eq(target.health, 1000 - 50, "and its damage is unchanged")


func test_modifier_control_adds_accumulate_on_attacks() -> void:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var victim: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	# The third light attack staggers 0.3 s: two modifiers add 0.1 + 0.2 s and 1.0 + 1.5 m/s.
	_give_custom(attacker, [
		_modifier_attack(&"sword_light_3", {"stagger_add_s": 0.1, "knockback_add": 1.0}),
		_modifier_attack(&"sword_light_3", {"stagger_add_s": 0.2, "knockback_add": 1.5}),
	])
	CombatFixture.start_light_active(attacker, S, 2)
	_tick()
	assert_eq(victim.health, 1000 - 130, "the damage of the third light attack is unchanged")
	assert_eq(_combat_of(victim).action, CombatState.Action.STAGGER, "it staggers")
	assert_eq(_combat_of(victim).cc_until_tick, S + 36, "0.3 s + 0.1 s + 0.2 s")
	assert_vec_near(_combat_of(victim).knockback, Vector2(0.0, -2.5), 0.01, "1.0 + 1.5 m/s away from the attacker")
	# A stun add on a plain light attack stuns instead of staggering, and the stun wins over the stagger.
	var striker: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var stunned: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -1.5), PI)
	_give_custom(striker, [_modifier_attack(&"sword_light_1", {"stun_add_s": 0.1, "stagger_add_s": 0.5})])
	CombatFixture.start_light_active(striker, S + 100, 0)
	_tick(S + 100)
	assert_eq(_combat_of(stunned).action, CombatState.Action.STUN, "the added stun wins")
	assert_eq(_combat_of(stunned).cc_until_tick, S + 100 + 6, "0.1 s")


func test_full_charge_only_modifier_applies_at_maximum_charge() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var heavy: AttackTicks = CombatCatalog.attack(CombatCatalog.weapon(_combat_of(attacker).weapon_id).heavy_id)
	_director.modifiers.set_sets(attacker, [_tree_set([&"ss_s4_heavy_bleed"])])
	CombatFixture.start_heavy_active(attacker, S, heavy.charge_max_ticks)
	_tick()
	var effect: StatusSystem.ActiveEffect = _effect_of(victim, &"bleed")
	if assert_not_null(effect, "a fully charged heavy applies the bleed of Heavy"):
		assert_eq(effect.stacks, 2, "two stacks")
		assert_eq(effect.until_tick, S + 360, "for its own 6 s")
	assert_eq(victim.health, 1000 - roundi(180.0 * 1.7), "and the charged damage is unchanged")


func test_full_charge_only_modifiers_are_ignored_below_maximum_charge_and_on_abilities() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var heavy: AttackTicks = CombatCatalog.attack(CombatCatalog.weapon(_combat_of(attacker).weapon_id).heavy_id)
	_director.modifiers.set_sets(attacker, [_tree_set([&"ss_s4_heavy_bleed"])])
	CombatFixture.start_heavy_active(attacker, S, heavy.charge_min_ticks)
	_tick()
	assert_null(_effect_of(victim, &"bleed"), "a heavy below its maximum charge does not apply the bleed")
	assert_eq(victim.health, 1000 - 180, "and its damage is the uncharged one")
	# An ability's hit is never a heavy attack: the gate keeps the modifier out even when it carries it.
	var caster: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var marked: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -1.5), PI)
	var bash: AbilityTicks = _ability_ticks(&"shield_bash")
	_give_custom(caster, [_modifier_ability(&"shield_bash", {"stun_add_s": 0.2, "full_charge_only": true})])
	_start_ability(caster, &"shield_bash", S + 100 - bash.cast_ticks)
	_tick(S + 100)
	assert_eq(_combat_of(marked).action, CombatState.Action.STUN, "the bash still stuns")
	assert_eq(_combat_of(marked).cc_until_tick, S + 100 + 48, "for its 0.8 s: the full_charge_only modifier is ignored")


func test_modifier_status_adds_apply_to_the_hit_s_own_statuses() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var thrust: AbilityTicks = _ability_ticks(&"sword_rending_thrust")
	# Rending Thrust applies vulnerable (0.03 for 5 s): the real node adds 1 % and another modifier adds 2 s.
	_director.modifiers.set_sets(attacker, [
		_tree_set([&"ss_s2_thrust_vulnerable"]),
		_custom_set([_modifier_ability(&"sword_rending_thrust", {"status_duration_add_s": 2.0})]),
	])
	_start_ability(attacker, &"sword_rending_thrust", S - thrust.cast_ticks)
	_tick()
	var effect: StatusSystem.ActiveEffect = _effect_of(victim, &"vulnerable")
	if assert_not_null(effect, "the thrust applies vulnerable"):
		assert_near(effect.magnitude, 0.04, 0.0001, "0.03 + 0.01")
		assert_eq(effect.until_tick, S + 420, "5 s + 2 s")
	assert_eq(victim.health, 1000 - 90, "its damage is unchanged")


## The bow's nodes on its branch abilities (N7): with the two M nodes of the Tracker branch the poison of the real
## Poison Arrow lasts 1 s longer and its pulses deal 25 % more, and the node of Volley makes its arrows poison for 1 s.
func test_the_bow_nodes_lengthen_and_strengthen_the_poison_of_its_arrows() -> void:
	var duel: Array[Combatant] = _duel()
	var archer: Combatant = duel[0]
	var victim: Combatant = duel[1]
	_director.modifiers.set_sets(archer, [_bow_set([&"bw_t2_poison_duration", &"bw_t4_poison_pulse"])])
	var arrow: AbilityTicks = _ability_ticks(&"bow_poison_arrow")
	_start_ability(archer, &"bow_poison_arrow", S - arrow.cast_ticks)
	for tick: int in range(S, S + 6):
		_tick(tick)
	var effect: StatusSystem.ActiveEffect = _effect_of(victim, &"poisoned")
	if assert_not_null(effect, "Poison Arrow poisons its target"):
		assert_eq(effect.until_tick - effect.anchor_tick, 360, "5 s + 1 s")
		assert_near(effect.magnitude, 0.25, 0.0001, "its pulses deal 25 % more")
		assert_eq(victim.health, 1000 - 35, "the arrow's damage is unchanged")
		var health_before: int = victim.health
		_tick(effect.anchor_tick + 60)
		assert_eq(victim.health, health_before - 15, "the first pulse deals 12 + 25 % = 15")
	# Volley: aimed at the center of a target 10 m away, only the middle arrow of the fan hits, and it poisons for
	# the node's 1 s.
	var fan_archer: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var target: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -10.0), PI)
	_director.modifiers.set_sets(fan_archer, [_bow_set([&"bw_t3_volley_poison"])])
	var volley: AbilityTicks = _ability_ticks(&"bow_volley")
	_start_ability(fan_archer, &"bow_volley", S + 100 - volley.cast_ticks)
	_aim_at(fan_archer, S + 100, target.entity.get_position() + Vector3(0.0, 0.9, 0.0))
	for tick: int in range(S + 100, S + 130):
		_tick(tick)
	var poisoned: StatusSystem.ActiveEffect = _effect_of(target, &"poisoned")
	if assert_not_null(poisoned, "the arrow of Volley poisons its target"):
		assert_eq(poisoned.until_tick - poisoned.anchor_tick, 60, "for 1 s")
		assert_eq(poisoned.stacks, 1, "one stack")
	assert_eq(target.health, 1000 - 55, "and its damage is unchanged")


func test_modifier_target_status_is_applied_on_impact_after_the_hit_s_statuses() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	# The real node: the third light attack applies 1 stack of bleed for the status's own 6 s.
	_director.modifiers.set_sets(attacker, [_tree_set([&"ss_s0_final_slash"])])
	CombatFixture.start_light_active(attacker, S, 2)
	_tick()
	var bleed: StatusSystem.ActiveEffect = _effect_of(victim, &"bleed")
	if assert_not_null(bleed, "Final Slash applies bleed"):
		assert_eq(bleed.stacks, 1, "one stack")
		assert_eq(bleed.until_tick, S + 360, "the status's own 6 s")
	# A modifier's target status uses its own duration and stacks and ignores what the hit adds to its own statuses.
	var hitter: Combatant = _body(3, VARDHEIM, Vector3(20.0, 0.0, 0.0), 0.0)
	var marked: Combatant = _body(4, SOLMARCH, Vector3(20.0, 0.0, -1.5), PI)
	_give_custom(hitter, [_modifier_attack(&"sword_light_1", {"target_status": _status_definition(&"bleed"),
			"target_status_stacks": 2, "target_status_duration_s": 2.0, "status_duration_add_s": 5.0,
			"status_magnitude_add": 0.1})])
	CombatFixture.start_light_active(hitter, S + 100, 0)
	_tick(S + 100)
	var added: StatusSystem.ActiveEffect = _effect_of(marked, &"bleed")
	if assert_not_null(added, "the modifier's target status is applied on impact"):
		assert_eq(added.stacks, 2, "with its stacks")
		assert_eq(added.until_tick, S + 100 + 120, "with its own 2 s")
	assert_eq(marked.health, 1000 - 90, "the damage is unchanged")


func test_modifier_armor_penetration_adds_up_and_is_clamped() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	victim.armor_physical = 800
	# No penetration: 90 × 1393 / 1800 = 69.65 → 70.
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_eq(victim.health, 1000 - 70, "the armor takes its toll")
	# 0.5 of penetration: armor 800 → 400, 90 × 1393 / 1400 = 89.55 → 90.
	victim.health = 1000
	attacker.forget_swing()
	_give_custom(attacker, [_modifier_attack(&"sword_light_1", {"armor_penetration": 0.5})])
	CombatFixture.start_light_active(attacker, S + 60)
	_tick(S + 60)
	assert_eq(victim.health, 1000 - 90, "half of the armor is ignored")
	# Two adds over 1: the penetration is clamped to 1 (armor 0), 90 × 1393 / 1000 = 125.37 → 125.
	victim.health = 1000
	attacker.forget_swing()
	_give_custom(attacker, [
		_modifier_attack(&"sword_light_1", {"armor_penetration": 1.0}),
		_modifier_attack(&"sword_light_1", {"armor_penetration": 2.0}),
	])
	CombatFixture.start_light_active(attacker, S + 120)
	_tick(S + 120)
	assert_eq(victim.health, 1000 - 125, "the penetration is capped at 1")


# --- Commits ----------------------------------------------------------------------------------

func test_talent_challenge_magnitude_add_strengthens_the_fortified_it_gives() -> void:
	var duel: Array[Combatant] = _duel()
	var caster: Combatant = duel[0]
	var challenge: AbilityTicks = _ability_ticks(&"sword_challenge")
	_director.modifiers.set_sets(caster, [_tree_set([&"ss_b2_challenge_fortified"])])
	_start_ability(caster, &"sword_challenge", S - challenge.cast_ticks)
	_tick()
	var effect: StatusSystem.ActiveEffect = _effect_of(caster, &"fortified")
	if assert_not_null(effect, "Challenge fortifies its caster on commit"):
		assert_near(effect.magnitude, 0.20, 0.0001, "0.15 + 0.05")
		assert_eq(effect.until_tick, S + 240, "4 s")


func test_modifier_self_status_is_applied_to_the_caster_on_commit() -> void:
	var duel: Array[Combatant] = _duel()
	var caster: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var bash: AbilityTicks = _ability_ticks(&"shield_bash")
	_give_custom(caster, [_modifier_ability(&"shield_bash", {"self_status": _status_definition(&"fortified")})])
	_start_ability(caster, &"shield_bash", S - bash.cast_ticks)
	_tick()
	var effect: StatusSystem.ActiveEffect = _effect_of(caster, &"fortified")
	if assert_not_null(effect, "the caster gets the modifier's self status on commit"):
		assert_near(effect.magnitude, 0.15, 0.0001, "with the status's own magnitude")
		assert_eq(effect.until_tick, S + 360, "and its own 6 s")
	assert_null(_effect_of(victim, &"fortified"), "the victim does not get it")
	assert_eq(victim.health, 1000 - 60, "the bash still hits for 60")


# --- Shield wall and the untouched path -------------------------------------------------------

func test_talent_modifier_scales_the_shield_wall_cost_and_widens_its_box() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var defender: Combatant = duel[1]
	var wall: AbilityTicks = _ability_ticks(&"shield_wall")
	_director.modifiers.set_sets(defender, [_tree_set([&"ss_b3_wall_cost"])])
	_start_ability(defender, &"shield_wall", S - wall.cast_ticks - 10)
	var stamina_before: int = _combat_of(defender).stamina
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_true((defender.frozen.defense & ActionMachine.DEFENSE_WIDE_BLOCK) != 0, "the wall gives the wide block")
	assert_vec_near(defender.frozen.wall_half_extents, Vector3(1.7, 1.0, 0.15), 0.0001, "the box is 0.4 m wider")
	assert_eq(defender.health, 1000, "the wall still blocks")
	assert_eq(_combat_of(defender).stamina, stamina_before - 46, "90 × 0.6 × 0.85 = 45.9, rounded to 46")


func test_without_modifiers_the_shield_wall_costs_the_rules_cost_and_keeps_its_box() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var defender: Combatant = duel[1]
	var wall: AbilityTicks = _ability_ticks(&"shield_wall")
	_start_ability(defender, &"shield_wall", S - wall.cast_ticks - 10)
	var stamina_before: int = _combat_of(defender).stamina
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_vec_near(defender.frozen.wall_half_extents, Vector3(1.3, 1.0, 0.15), 0.0001, "the wall's own box")
	assert_eq(defender.health, 1000, "the wall blocks")
	assert_eq(_combat_of(defender).stamina, stamina_before - 54, "90 × 0.6 = 54")


func test_a_combatant_without_modifiers_keeps_the_base_numbers() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	assert_false(_director.modifiers.has(attacker.get_id()), "no modifiers")
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_eq(victim.health, 1000 - 90, "the light attack takes off 90")
	assert_null(_effect_of(victim, &"bleed"), "and applies no extra status")
	# Shield Bash: 60 damage and 0.8 s of stun.
	var bash: AbilityTicks = _ability_ticks(&"shield_bash")
	attacker.forget_swing()
	_start_ability(attacker, &"shield_bash", S + 100 - bash.cast_ticks)
	_tick(S + 100)
	assert_eq(victim.health, 1000 - 90 - 60, "Shield Bash takes off 60")
	assert_eq(_combat_of(victim).action, CombatState.Action.STUN, "and stuns")
	assert_eq(_combat_of(victim).cc_until_tick, S + 100 + 48, "for 0.8 s")
	# Challenge: fortified 0.15 for 4 s.
	var challenge: AbilityTicks = _ability_ticks(&"sword_challenge")
	_start_ability(attacker, &"sword_challenge", S + 200 - challenge.cast_ticks)
	_tick(S + 200)
	var effect: StatusSystem.ActiveEffect = _effect_of(attacker, &"fortified")
	if assert_not_null(effect, "Challenge fortifies its caster"):
		assert_near(effect.magnitude, 0.15, 0.0001, "its own 0.15")
		assert_eq(effect.until_tick, S + 200 + 240, "for 4 s")


func test_a_talent_set_without_modifiers_changes_nothing() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	var set: TalentSet = _tree_set([&"ss_b0_solid_guard"])
	assert_false(set.has_modifiers(), "the set has no modifiers")
	_director.modifiers.set_sets(attacker, [set])
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_eq(victim.health, 1000 - 90, "the light attack still takes off 90")
	assert_null(_effect_of(victim, &"bleed"), "and applies no status")
