extends TestCase
## The passive system (CMB-55, docs/advancement.md section 7.3): the closed set of
## data/progression/passives (every condition and every event with its case, and the caps the catalog
## enforces) and [PassiveSystem] on the server: what each statistic adds to a real hit, which triggers fire
## on each event and that a trigger is never heard twice inside its internal cooldown.
## [br][br]
## There is no network or server: the director receives the bodies and is called tick by tick with
## [method CombatDirector.process_tick], as in test_combat_director.gd.

const VARDHEIM: int = NetProtocol.Realm.VARDHEIM
const SOLMARCH: int = NetProtocol.Realm.SOLMARCH
const ZONE_ID: StringName = &"test_world"
const S: int = 400
## Center of a body (above the feet), which is what an arrow is aimed at.
const CENTER: Vector3 = Vector3(0.0, 0.9, 0.0)
const Statistic = PassiveDefinition.Statistic
const Condition = PassiveDefinition.Condition
const Event = PassiveDefinition.Event
const Target = PassiveDefinition.EffectTarget
const Source = PassiveDefinition.Source
const TRIGGER: int = PassiveDefinition.Kind.TRIGGER
const EffectKind = PassiveDefinition.EffectKind

var _viewport: SubViewport
var _world: Node3D
var _history: StateHistory
var _director: CombatDirector
var _bodies: Array[Combatant] = []
var _made: int = 0


func before_each() -> void:
	_viewport = CombatFixture.make_world(tree.root)
	_world = NetHarness.get_world(_viewport)
	_history = StateHistory.new()
	_director = CombatDirector.new(_history, ZONE_ID, _world, SafeAreas.new(),
			CombatFixture.place, _pick_spawn)
	_bodies.clear()
	_made = 0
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
	var combatant: Combatant = _director.add(entity, CombatFixture.make_queue(yaw), null)
	_bodies.append(combatant)
	return combatant


## Attacker from Vardheim at the origin facing -Z and a victim from Solmarch 1.5 m in front, facing it.
func _duel() -> Array[Combatant]:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var victim: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	return [attacker, victim]


func _tick(s: int = S) -> void:
	_director.process_tick(s, _world.get_world_3d().direct_space_state)


func _run(from: int, to: int) -> void:
	for tick: int in range(from, to):
		_tick(tick)


func _combat_of(combatant: Combatant) -> CombatState:
	return combatant.get_character().combat


## Freezes every body, for the tests that ask the system directly instead of running ticks.
func _settle(s: int = S) -> void:
	for combatant: Combatant in _bodies:
		combatant.freeze(s)


## A [PassiveDefinition] named after the test with [param fields] set, such as
## [code]{"kind": 1, "event": 0, "effect": &"fortified"}[/code].
func _definition(fields: Dictionary) -> PassiveDefinition:
	_made += 1
	var definition := PassiveDefinition.new()
	definition.id = StringName("prueba_%d" % _made)
	for key: String in fields:
		definition.set(key, fields[key])
	return definition


## The [PassiveTicks] of [param definitions], which the catalog converts and validates.
func _ticks(definitions: Array[PassiveDefinition]) -> Array[PassiveTicks]:
	var built: Dictionary = PassiveCatalog.build_from_definitions(definitions)
	assert_eq(built["errors"], PackedStringArray(), "the passives of the test are valid")
	return built["passives"]


func _give(combatant: Combatant, names: Array[StringName]) -> void:
	var ids := PackedInt32Array()
	for passive_name: StringName in names:
		ids.append(PassiveCatalog.passive_id(passive_name))
	_director.passives.set_passives(combatant, ids)


func _give_made(combatant: Combatant, definitions: Array[PassiveDefinition]) -> void:
	_director.passives.set_passive_list(combatant, _ticks(definitions))


## The passives [param names] of the catalog plus the [param definitions] of the test.
func _give_all(combatant: Combatant, names: Array[StringName], definitions: Array[PassiveDefinition]) -> void:
	var list: Array[PassiveTicks] = []
	for passive_name: StringName in names:
		list.append(PassiveCatalog.passive(PassiveCatalog.passive_id(passive_name)))
	list.append_array(_ticks(definitions))
	_director.passives.set_passive_list(combatant, list)


func _has(combatant: Combatant, status_name: StringName) -> bool:
	return _director.status.find(combatant, CombatCatalog.status_id(status_name)) != null


func _effect_of(combatant: Combatant, status_name: StringName) -> StatusSystem.ActiveEffect:
	return _director.status.find(combatant, CombatCatalog.status_id(status_name))


func _triggers() -> int:
	return _director.passives.stats[&"triggers"]


func _has_error(errors: PackedStringArray, fragment: String) -> bool:
	for message: String in errors:
		if message.contains(fragment):
			return true
	return false


func _errors_of(fields: Dictionary) -> PackedStringArray:
	var built: Dictionary = PassiveCatalog.build_from_definitions([_definition(fields)])
	return built["errors"]


func _event_name(event: int) -> String:
	return String(PassiveDefinition.Event.keys()[event])


## Replaces the status system with a list of what would be applied: dictionaries with [code]target[/code],
## [code]status[/code], [code]source[/code], [code]tick[/code], [code]duration[/code], [code]stacks[/code] and
## [code]magnitude[/code].
func _record() -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	_director.passives.apply_status = func(target: Combatant, status_id: int, source_id: int, s: int,
			duration_ticks: int, applications: int, magnitude: float) -> bool:
		applied.append({"target": target, "status": status_id, "source": source_id, "tick": s,
				"duration": duration_ticks, "stacks": applications, "magnitude": magnitude})
		return true
	return applied


## Replaces the damage of the triggers with a list of what would be dealt: dictionaries with [code]target[/code],
## [code]amount[/code], [code]damage_type[/code], [code]source[/code] and [code]tick[/code].
func _record_damage() -> Array[Dictionary]:
	var dealt: Array[Dictionary] = []
	_director.passives.deal_damage = func(target: Combatant, amount: int, damage_type: int, source_id: int,
			s: int) -> bool:
		dealt.append({"target": target, "amount": amount, "damage_type": damage_type, "source": source_id, "tick": s})
		return true
	return dealt


## Leaves in [param fighter]'s queue the input simulated at [param s] with the camera toward [param point].
func _aim(fighter: Combatant, s: int, point: Vector3) -> void:
	var look: Vector2 = AimRay.look_for(fighter.entity.get_position(), point, false)
	var input := PlayerInput.new()
	input.tick = s
	input.look_yaw = look.x
	input.look_pitch = look.y
	fighter.queue.reset(s - 1, NetProtocol.neutral_input(s - 1, look.x))
	fighter.queue.push(input.quantized(), 0, s)
	fighter.queue.take(s)


## Puts [param shooter] with the bow at the commitment of attack [param attack_name] on tick [param s], aiming
## at [param point], with [param charge_ticks] of charge if it is the draw.
func _shoot(shooter: Combatant, attack_name: StringName, s: int, point: Vector3, charge_ticks: int = 0) -> void:
	var attack: AttackTicks = CombatCatalog.attack(CombatCatalog.attack_id(attack_name))
	var combat: CombatState = shooter.get_character().combat
	combat.weapon_id = CombatCatalog.weapon_id(&"bow")
	combat.action = CombatState.Action.HEAVY if attack.heavy else CombatState.Action.LIGHT
	combat.action_id = attack.id
	combat.action_tick = s - attack.windup_ticks
	combat.charge_ticks = charge_ticks
	_aim(shooter, s, point)


func _light_id() -> int:
	return CombatCatalog.weapon(CombatCatalog.weapon_id(CombatCatalog.DEFAULT_WEAPON)).light_ids[0]


## Applies to the gate [param target] a hit of [param attack] by [param attacker] at tick [param s], as the
## resolver would.
func _gate_hit(attacker: Combatant, attack: AttackTicks, target: StructureTarget, s: int) -> void:
	var hit := CombatResolver.Hit.new()
	hit.attacker = attacker
	hit.attack = attack
	hit.structure = target
	hit.outcome = CombatResolver.Outcome.STRUCTURE
	attacker.frozen.charge_ticks = 0
	_director._apply_hit(hit, s)


## Health that [param target] loses with one shot of [param attack_name] loosed at tick [param s] with
## [param charge_ticks] of charge.
func _shot_loss(shooter: Combatant, target: Combatant, attack_name: StringName, s: int, point: Vector3,
		charge_ticks: int) -> int:
	target.heal_full()
	_shoot(shooter, attack_name, s, point, charge_ticks)
	_run(s, s + 90)
	return target.max_health - target.health


func _context(changes: Dictionary = {}) -> PassiveContext:
	var context := PassiveContext.new()
	context.owner_family = &"sword_shield"
	context.owner_tags = WeaponDefinition.Tag.SHIELD
	context.owner_health = 0.4
	context.owner_still = true
	context.owner_blocking = true
	context.has_target = true
	context.target_health = 0.2
	context.target_status_ids = PackedInt32Array([CombatCatalog.status_id(&"slowed")])
	context.target_controlled = true
	context.range_m = 30.0
	context.from_behind = true
	for key: String in changes:
		context.set(key, changes[key])
	return context


# --- The closed set ----------------------------------------------------------------------------

func test_the_closed_set_loads_validates_and_numbers_its_passives() -> void:
	assert_eq(PassiveCatalog.errors(), PackedStringArray(), "every passive of the folder is valid")
	var all: Array[PassiveTicks] = PassiveCatalog.passives()
	assert_eq(all.size(), 47, "the closed set of today: the two trees' passives and the attribute thresholds'")
	var previous: String = ""
	for i: int in all.size():
		var passive: PassiveTicks = all[i]
		assert_eq(passive.id, i + 1, "%s is number %d" % [passive.name, i + 1])
		assert_eq(PassiveCatalog.passive_id(passive.name), i + 1, "and is found by name")
		assert_true(String(passive.name) > previous, "%s goes after %s" % [passive.name, previous])
		previous = String(passive.name)
	assert_null(PassiveCatalog.passive(0), "0 is none")
	assert_null(PassiveCatalog.passive(all.size() + 1), "and past the last one there is nothing")
	assert_eq(PassiveCatalog.passive_id(&"no_existe"), 0, "an unknown name has no id")
	var guard: PassiveTicks = PassiveCatalog.passive(PassiveCatalog.passive_id(&"solid_guard"))
	assert_eq(guard.statistic, Statistic.BLOCK_STAMINA, "Solid Guard: blocking costs less stamina")
	assert_near(guard.value, -0.1, 0.0001, "10 % less")
	assert_eq(guard.family, &"sword_shield", "and only with the sword and shield")
	var peak: PassiveTicks = PassiveCatalog.passive(PassiveCatalog.passive_id(&"unbreakable"))
	assert_true(peak.is_trigger() and peak.capstone, "Unbreakable is the capstone trigger of its branch")
	assert_eq(peak.event, Event.HEALTH_BELOW, "when a hit leaves it under its threshold")
	assert_near(peak.threshold, 0.3, 0.0001, "30 %")
	assert_eq(peak.icd_ticks, 2700, "with an ICD of 45 s")
	assert_eq(peak.effect_status_id, CombatCatalog.status_id(&"fortified"))
	var threshold: PassiveTicks = PassiveCatalog.passive(PassiveCatalog.passive_id(&"attr_int_100"))
	assert_true(threshold.icd_per_target, "the INT 100 threshold counts its ICD per target")
	assert_eq(threshold.source, Source.DAMAGE_TYPE, "and only listens to elemental hits")
	PassiveCatalog.reload()
	assert_eq(PassiveCatalog.passives().size(), 47, "reloading reads the folder again")


func test_the_catalog_rejects_what_breaks_the_caps_of_the_closed_set() -> void:
	# STAT: 5 % unconditional, 12 % conditional, 25 % a capstone.
	assert_eq(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.05}), PackedStringArray(), "5 % unconditional")
	assert_true(_has_error(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.06}), "supera el tope"),
			"6 % unconditional is not")
	assert_eq(_errors_of({"statistic": Statistic.MITIGATION, "value": -0.05}), PackedStringArray(),
			"the cap is on the magnitude")
	assert_true(_has_error(_errors_of({"statistic": Statistic.MITIGATION, "value": -0.06}), "supera el tope"),
			"also from below")
	var conditional: Dictionary = {"statistic": Statistic.DAMAGE, "value": 0.12, "condition": Condition.SELF_HEALTH_ABOVE,
			"threshold": 0.5}
	assert_eq(_errors_of(conditional), PackedStringArray(), "12 % conditional")
	assert_true(_has_error(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.13, "condition": Condition.BLOCKING}),
			"supera el tope"), "13 % conditional is not")
	assert_eq(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.06, "family": &"bow"}), PackedStringArray(),
			"a weapon family makes it conditional (up to 12 %)")
	assert_eq(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.2, "capstone": true}), PackedStringArray(),
			"a capstone may reach 25 %")
	assert_true(_has_error(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.26, "capstone": true}),
			"supera el tope"), "and no more")
	assert_eq(_errors_of({"statistic": Statistic.AREA_TARGETS, "value": 1.0}), PackedStringArray(), "one more target")
	assert_true(_has_error(_errors_of({"statistic": Statistic.AREA_TARGETS, "value": 2.0}), "AREA_TARGETS"),
			"two are not")
	# TRIGGER: ICD of 6 s (20 s a capstone), 20 % and 6 s of effect (25 % a capstone).
	var trigger: Dictionary = {"kind": TRIGGER, "event": Event.PARRY, "effect": &"fortified", "icd_s": 6.0,
			"effect_magnitude": 0.2, "effect_duration_s": 6.0}
	assert_eq(_errors_of(trigger), PackedStringArray(), "the limits of a trigger")
	assert_true(_has_error(_errors_of(_with(trigger, {"icd_s": 5.9})), "ICD"), "an ICD under 6 s is not")
	assert_true(_has_error(_errors_of(_with(trigger, {"icd_s": 0.0})), "ICD"), "and neither is none at all")
	assert_true(_has_error(_errors_of(_with(trigger, {"effect_magnitude": 0.21})), "supera el tope"),
			"more than 20 % is not")
	assert_true(_has_error(_errors_of(_with(trigger, {"effect_duration_s": 6.5})), "duración"),
			"nor more than 6 s")
	assert_true(_has_error(_errors_of(_with(trigger, {"capstone": true})), "ICD"),
			"a capstone asks for 20 s of ICD")
	assert_eq(_errors_of(_with(trigger, {"capstone": true, "icd_s": 20.0, "effect_magnitude": 0.25})),
			PackedStringArray(), "a capstone may reach 25 %")
	# What a passive must have and must not carry.
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.BLOCK, "effect": &"no_existe"}),
			"no existe"), "the effect must be a status of the catalog")
	assert_true(_has_error(_errors_of({"condition": Condition.WEAPON_ACTIVE}), "sin familia"),
			"WEAPON_ACTIVE needs a weapon family")
	assert_eq(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.05, "family": &"bow",
			"condition": Condition.BLOCKING}), PackedStringArray(), "a family may go with any other condition")
	assert_true(_has_error(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.01, "family": &"hacha"}),
			"no existe"), "an unknown weapon family is not one")
	assert_true(_has_error(_errors_of({"condition": Condition.WEAPON_TAG, "weapon_tag": 3}), "un solo bit"),
			"the weapon tag is a single bit")
	assert_true(_has_error(_errors_of({"statistic": Statistic.BLOCK_STAMINA, "value": -0.05, "full_draw_only": true}),
			"full_draw_only"), "full_draw_only belongs to DAMAGE and ARMOR_PENETRATION")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.PARRY, "effect": &"fortified",
			"source": Source.LIGHT}), "filtro de golpe"), "only HIT and DRAWN_SHOT_HIT carry what a hit is")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.DODGE, "effect": &"fortified",
			"condition": Condition.TARGET_CONTROLLED}), "necesita un objetivo"),
			"a dodge has no target to look at")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.BLOCK, "effect": &"fortified",
			"effect_stacks": 2}), "una sola vez"), "a percentage effect is applied once")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.BLOCK, "effect": &"fortified",
			"status_filter": &"slowed"}), "no lleva filtro de estado"), "a trigger carries no status filter")
	# The pieces the trees of PRG-19 added to the closed set.
	assert_eq(_errors_of({"statistic": Statistic.KNOCKBACK_TAKEN, "value": -0.5}), PackedStringArray(),
			"the knockback may be halved")
	assert_true(_has_error(_errors_of({"statistic": Statistic.KNOCKBACK_TAKEN, "value": -0.6}), "supera el tope"),
			"and no more")
	var stacked: Dictionary = {"statistic": Statistic.DAMAGE, "family": &"sword_shield", "stack_status": &"bleed",
			"stack_value": 0.02, "stack_cap": 3}
	assert_eq(_errors_of(stacked), PackedStringArray(), "6 % by stacks of bleed")
	assert_true(_has_error(_errors_of(_with(stacked, {"stack_value": 0.05})), "por acumulaciones"),
			"15 % by stacks is not")
	assert_true(_has_error(_errors_of(_with(stacked, {"stack_status": &"no_existe"})), "no existe"),
			"the stacked status must exist")
	assert_true(_has_error(_errors_of(_with(stacked, {"value": 0.02})), "value es 0"),
			"and it is the stacks that give the value")
	assert_eq(_errors_of({"statistic": Statistic.STATUS_DURATION_GIVEN, "status_filter": &"bleed",
			"duration_add_s": 2.0}), PackedStringArray(), "2 s more on a bleed")
	assert_true(_has_error(_errors_of({"statistic": Statistic.STATUS_DURATION_GIVEN, "status_filter": &"bleed",
			"duration_add_s": 2.5}), "duration_add_s"), "2.5 s more is not")
	assert_true(_has_error(_errors_of({"statistic": Statistic.STATUS_DURATION_GIVEN, "duration_add_s": 2.0}),
			"duration_add_s"), "and it needs a status to apply to")
	var damage_effect: Dictionary = {"kind": TRIGGER, "event": Event.BLOCK, "effect_kind": EffectKind.DAMAGE,
			"effect_damage": 30, "effect_damage_type": DamageFormula.DamageType.BLUNT, "effect_target": Target.TARGET,
			"icd_s": 6.0}
	assert_eq(_errors_of(damage_effect), PackedStringArray(), "a trigger may deal flat damage")
	assert_true(_has_error(_errors_of(_with(damage_effect, {"effect_damage": 0})), "daño del efecto"),
			"but not nothing")
	assert_true(_has_error(_errors_of(_with(damage_effect, {"effect_damage": 101})), "daño del efecto"),
			"nor more than 100")
	assert_true(_has_error(_errors_of(_with(damage_effect, {"effect": &"fortified"})), "no lleva estado"),
			"nor with a status")
	assert_true(_has_error(_errors_of(_with(damage_effect, {"effect_target": Target.SELF})), "objetivo del evento"),
			"nor to oneself")
	assert_true(_has_error(_errors_of({"condition": Condition.TARGET_HAS_STATUS, "status": &"no_existe"}),
			"no existe"), "TARGET_HAS_STATUS needs a status of the catalog")
	assert_true(_has_error(_errors_of({"condition": Condition.SELF_HEALTH_BELOW, "threshold": 1.0}), "umbral de vida"),
			"a health threshold is a fraction below 1")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.MULTI_HIT, "event_value": 1,
			"effect": &"fortified"}), "al menos 2"), "MULTI_HIT needs at least two targets")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.HEAL_GIVEN, "effect": &"fortified",
			"effect_target": Target.ALLIES_IN_RADIUS}), "necesita radio"), "an effect in a radius needs its radius")
	assert_true(_has_error(_errors_of({"statistic": Statistic.DAMAGE, "value": 0.01, "effect": &"fortified"}),
			"no lleva efecto"), "a STAT carries no effect")
	assert_true(_has_error(_errors_of({"kind": TRIGGER, "event": Event.BLOCK, "effect": &"fortified", "value": 0.1}),
			"no lleva valor"), "and a TRIGGER no value")
	assert_true(_has_error(_errors_of({"statistic": Statistic.BLOCK_STAMINA, "value": -0.1, "source": Source.LIGHT}),
			"solo vale para DAMAGE"), "the source filter belongs to DAMAGE")
	var first := PassiveDefinition.new()
	first.id = &"repetida"
	first.value = 0.01
	var second := PassiveDefinition.new()
	second.id = &"repetida"
	second.value = 0.02
	var repeated: Dictionary = PassiveCatalog.build_from_definitions([first, second])
	assert_true(_has_error(repeated["errors"], "repetida"), "a name cannot be repeated")
	assert_eq((repeated["passives"] as Array).size(), 1, "and only the first one is kept")


## [param base] with [param extra] on top.
func _with(base: Dictionary, extra: Dictionary) -> Dictionary:
	var result: Dictionary = base.duplicate()
	for key: String in extra:
		result[key] = extra[key]
	return result


func test_every_condition_is_evaluated() -> void:
	var cases: Array[Dictionary] = [
		{"fields": {"condition": Condition.ALWAYS}, "holds": {}},
		{"fields": {"condition": Condition.WEAPON_ACTIVE, "family": &"sword_shield"}, "holds": {},
				"fails": {"owner_family": &"bow"}},
		{"fields": {"condition": Condition.WEAPON_TAG, "weapon_tag": WeaponDefinition.Tag.SHIELD}, "holds": {},
				"fails": {"owner_tags": WeaponDefinition.Tag.RANGED}},
		{"fields": {"condition": Condition.TARGET_HEALTH_BELOW, "threshold": 0.3}, "holds": {},
				"fails": {"target_health": 0.3}},
		{"fields": {"condition": Condition.SELF_HEALTH_ABOVE, "threshold": 0.5}, "holds": {"owner_health": 0.6},
				"fails": {}},
		{"fields": {"condition": Condition.SELF_HEALTH_BELOW, "threshold": 0.5}, "holds": {},
				"fails": {"owner_health": 0.5}},
		{"fields": {"condition": Condition.TARGET_HAS_STATUS, "status": &"slowed"}, "holds": {},
				"fails": {"target_status_ids": PackedInt32Array([CombatCatalog.status_id(&"bleed")])}},
		{"fields": {"condition": Condition.TARGET_CONTROLLED}, "holds": {}, "fails": {"target_controlled": false}},
		{"fields": {"condition": Condition.RANGE_ABOVE, "threshold": 25.0}, "holds": {}, "fails": {"range_m": 25.0}},
		{"fields": {"condition": Condition.RANGE_BELOW, "threshold": 25.0}, "holds": {"range_m": 10.0}, "fails": {}},
		{"fields": {"condition": Condition.SELF_STILL}, "holds": {}, "fails": {"owner_still": false}},
		{"fields": {"condition": Condition.BLOCKING}, "holds": {}, "fails": {"owner_blocking": false}},
		{"fields": {"condition": Condition.FROM_BEHIND}, "holds": {}, "fails": {"from_behind": false}},
	]
	assert_eq(cases.size(), PassiveDefinition.Condition.size(), "every condition of the closed set has its case")
	for case: Dictionary in cases:
		var passive: PassiveTicks = _ticks([_definition(case["fields"])])[0]
		var label: String = String(PassiveDefinition.Condition.keys()[passive.condition])
		assert_true(PassiveRules.matches(passive, _context(case["holds"])), "%s holds in its case" % label)
		if case.has("fails"):
			assert_false(PassiveRules.matches(passive, _context(case["fails"])), "%s does not hold otherwise" % label)
		if passive.condition in [Condition.TARGET_HEALTH_BELOW, Condition.TARGET_HAS_STATUS, Condition.TARGET_CONTROLLED,
				Condition.RANGE_ABOVE, Condition.RANGE_BELOW]:
			assert_false(PassiveRules.matches(passive, _context({"has_target": false})),
					"%s needs a target" % label)


func test_the_source_filter_chooses_the_hits() -> void:
	var light: PassiveTicks = _ticks([_definition({"statistic": Statistic.DAMAGE, "value": 0.03, "source": Source.LIGHT})])[0]
	assert_true(light.accepts_source(Source.LIGHT, DamageFormula.DamageType.SLASH, false), "a light attack")
	assert_false(light.accepts_source(Source.HEAVY, DamageFormula.DamageType.SLASH, false), "not a heavy one")
	assert_false(light.accepts_source(Source.ABILITY, DamageFormula.DamageType.SLASH, false), "nor an ability")
	assert_false(light.accepts_source(Source.OVER_TIME, DamageFormula.DamageType.SLASH, false), "nor damage over time")
	var everything: PassiveTicks = _ticks([_definition({"statistic": Statistic.DAMAGE, "value": 0.03})])[0]
	for source: int in [Source.LIGHT, Source.HEAVY, Source.ABILITY, Source.OVER_TIME]:
		assert_true(everything.accepts_source(source, DamageFormula.DamageType.BLUNT, false), "ALL takes %d" % source)
	var elemental: PassiveTicks = _ticks([_definition({"statistic": Statistic.DAMAGE, "value": 0.03,
			"source": Source.DAMAGE_TYPE, "damage_type_mask": 56})])[0]
	for damage_type: int in [DamageFormula.DamageType.FIRE, DamageFormula.DamageType.FROST, DamageFormula.DamageType.LIGHT]:
		assert_true(elemental.accepts_source(Source.LIGHT, damage_type, false), "elemental %d" % damage_type)
	for damage_type: int in [DamageFormula.DamageType.SLASH, DamageFormula.DamageType.PIERCE, DamageFormula.DamageType.BLUNT]:
		assert_false(elemental.accepts_source(Source.LIGHT, damage_type, false), "physical %d" % damage_type)
	var arrows: PassiveTicks = _ticks([_definition({"statistic": Statistic.ARMOR_PENETRATION, "value": 0.1,
			"projectile_only": true, "condition": Condition.WEAPON_ACTIVE, "family": &"bow"})])[0]
	assert_true(arrows.accepts_source(Source.LIGHT, DamageFormula.DamageType.PIERCE, true), "an arrow")
	assert_false(arrows.accepts_source(Source.LIGHT, DamageFormula.DamageType.PIERCE, false), "not a sword")
	var drawn: PassiveTicks = _ticks([_definition({"statistic": Statistic.DAMAGE, "value": 0.05, "source": Source.HEAVY,
			"full_draw_only": true, "condition": Condition.WEAPON_ACTIVE, "family": &"bow"})])[0]
	assert_true(drawn.accepts_source(Source.HEAVY, DamageFormula.DamageType.PIERCE, true, true), "a fully drawn shot")
	assert_false(drawn.accepts_source(Source.HEAVY, DamageFormula.DamageType.PIERCE, true, false),
			"not one loosed early")
	assert_false(drawn.accepts_source(Source.LIGHT, DamageFormula.DamageType.PIERCE, true, true), "nor a quick shot")


# --- The system, asked directly ----------------------------------------------------------------

func test_statistics_of_the_same_kind_add_and_the_conditions_gate_them() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -10.0), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, target, S)), 0.0, 0.0001,
			"without passives nothing is added")
	_give(owner, [&"sharp_edge", &"finisher", &"attr_str_75", &"attr_str_25"])
	var context: PassiveContext = system.context_of(owner, target, S)
	context.source = Source.LIGHT
	assert_near(system.stat(owner, Statistic.DAMAGE, context), 0.005, 0.0001, "Sharp Edge: light attacks only")
	context.source = Source.HEAVY
	assert_near(system.stat(owner, Statistic.DAMAGE, context), 0.04, 0.0001, "STR 75: heavy attacks only")
	context.source = Source.LIGHT
	context.target_health = 0.2
	assert_near(system.stat(owner, Statistic.DAMAGE, context), 0.02, 0.0001,
			"Sharp Edge and Finisher add (the target is under 30 %)")
	assert_near(system.stat(owner, Statistic.STRUCTURE_DAMAGE, context), 0.05, 0.0001,
			"another statistic is counted apart")
	# With the bow in hand the sword's tree does not apply.
	_combat_of(owner).weapon_id = CombatCatalog.weapon_id(&"bow")
	_settle()
	context = system.context_of(owner, target, S)
	context.source = Source.LIGHT
	context.target_health = 0.2
	assert_near(system.stat(owner, Statistic.DAMAGE, context), 0.0, 0.0001,
			"Sharp Edge and Finisher need the sword and shield")
	assert_eq(system.passives_of(1).size(), 4, "the owner keeps its four passives")


func test_the_other_statistics_answer_what_their_consumers_ask() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var other: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	assert_eq(system.max_health_scale(owner), 1.0, "without passives, 1")
	assert_eq(system.area_targets(owner), 0, "and no extra targets")
	assert_eq(system.lifesteal_fraction(owner, S), 0.0, "no lifesteal")
	_give_all(owner, [&"attr_con_75", &"attr_foc_50", &"attr_con_25"],
			[_definition({"statistic": Statistic.LIFESTEAL, "value": 0.04}),
			_definition({"statistic": Statistic.AREA_TARGETS, "value": 1.0}),
			_definition({"statistic": Statistic.THREAT, "value": 0.05})])
	assert_near(system.max_health_scale(owner), 1.04, 0.0001, "CON 75: +4 % maximum health")
	assert_near(system.revived_health_scale(owner, other, S), 1.05, 0.0001, "FOC 50: +5 % on the revived one")
	assert_near(system.damage_taken_scale(owner, other, S), 0.98, 0.0001, "CON 25: 2 % less damage taken")
	assert_near(system.lifesteal_fraction(owner, S), 0.04, 0.0001, "4 % of the damage dealt")
	assert_eq(system.area_targets(owner), 1, "one more target in its areas")
	assert_near(system.threat_scale(owner, S), 1.05, 0.0001, "and 5 % more threat")
	# Healing: what the healer does and what the target receives multiply.
	_give(owner, [&"attr_foc_25"])
	_give_made(other, [_definition({"statistic": Statistic.HEALING_RECEIVED, "value": 0.1,
			"condition": Condition.WEAPON_ACTIVE, "family": &"sword_shield"})])
	assert_near(system.healing_scale(1, other, S), 1.03 * 1.1, 0.0001, "3 % done and 10 % received")
	assert_near(system.healing_scale(1, owner, S), 1.03, 0.0001, "healing oneself: only what one does")
	assert_eq(system.healing_scale(2, other, S), 1.1, "a healer without passives: only what the target receives")


func test_every_event_fires_its_trigger() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var other: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var applied: Array[Dictionary] = _record()
	var cases: Array[Dictionary] = [
		{"fields": {"kind": TRIGGER, "event": Event.PARRY, "effect": &"damage_up", "effect_magnitude": 0.15, "effect_duration_s": 2.0}},
		{"fields": {"kind": TRIGGER, "event": Event.BLOCK, "effect": &"fortified"}},
		{"fields": {"kind": TRIGGER, "event": Event.DODGE, "effect": &"damage_up"}},
		{"fields": {"kind": TRIGGER, "event": Event.KILL_OR_DOWN, "effect": &"damage_up"}},
		{"fields": {"kind": TRIGGER, "event": Event.HEAL_GIVEN, "effect": &"fortified"}},
		{"fields": {"kind": TRIGGER, "event": Event.HEALTH_BELOW, "effect": &"fortified", "threshold": 0.3}, "health": 0.2},
		{"fields": {"kind": TRIGGER, "event": Event.MULTI_HIT, "effect": &"damage_up", "event_value": 2}, "hits": 2},
		{"fields": {"kind": TRIGGER, "event": Event.DRAWN_SHOT_HIT, "effect": &"damage_up"}},
		{"fields": {"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable", "effect_target": Target.TARGET}},
	]
	assert_eq(cases.size(), PassiveDefinition.Event.size(), "every event of the closed set has its case")
	for index: int in cases.size():
		var case: Dictionary = cases[index]
		var passive: PassiveTicks = _ticks([_definition(case["fields"])])[0]
		var label: String = _event_name(passive.event)
		# Each passive of the test is the only one of its catalog, so they all carry id 1: far apart in time.
		var at: int = S + 1000 * index
		owner.health = roundi(float(owner.max_health) * float(case.get("health", 1.0)))
		_director.passives.set_passive_list(owner, [passive])
		applied.clear()
		var fired: int = _director.passives.fire(passive.event, owner, at, other, Source.ALL, 0, false,
				int(case.get("hits", 0)))
		assert_eq(fired, 1, "%s fires its trigger" % label)
		if assert_eq(applied.size(), 1, "%s applies its effect once" % label):
			assert_eq(applied[0]["status"], CombatCatalog.status_id(case["fields"]["effect"]), "the status")
			assert_eq(applied[0]["source"], 1, "set by the owner")
			assert_eq(applied[0]["tick"], at, "on the tick of the event")
		var another: int = (passive.event + 1) % PassiveDefinition.Event.size()
		assert_eq(_director.passives.fire(another, owner, at + 500, other), 0,
				"%s does not answer %s" % [label, _event_name(another)])


func test_a_trigger_is_never_heard_twice_inside_its_internal_cooldown() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var applied: Array[Dictionary] = _record()
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.PARRY, "effect": &"fortified",
			"icd_s": 6.0})]))
	assert_eq(system.fire(Event.PARRY, owner, S, target), 1, "the first time it fires")
	assert_eq(system.fire(Event.PARRY, owner, S + 1, target), 0, "one tick later it is on cooldown")
	assert_eq(system.fire(Event.PARRY, owner, S + 359, target), 0, "and still one tick before the ICD ends")
	assert_eq(system.fire(Event.PARRY, owner, S + 360, target), 1, "when the ICD ends it fires again")
	assert_eq(applied.size(), 2, "two applications in all")
	assert_eq(system.stats[&"triggers_on_cooldown"], 2, "the two attempts inside the ICD were counted")
	# Per target: each target has its own cooldown.
	var per_target: PassiveTicks = _ticks([_definition({"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable",
			"effect_target": Target.TARGET, "icd_s": 6.0, "icd_per_target": true})])[0]
	var third: Combatant = _body(3, SOLMARCH, Vector3(1.5, 0.0, 0.0), PI)
	_settle()
	system.set_passive_list(owner, [per_target])
	assert_eq(system.fire(Event.HIT, owner, S + 1000, target), 1, "the first target")
	assert_eq(system.fire(Event.HIT, owner, S + 1000, third), 1, "another target, another cooldown")
	assert_eq(system.fire(Event.HIT, owner, S + 1001, target), 0, "the first target is still on cooldown")
	assert_eq(system.fire(Event.HIT, owner, S + 1360, target), 1, "and fires again when its ICD ends")
	# The cooldown survives giving the owner other passives.
	system.set_passive_list(owner, [per_target, _ticks([_definition({"statistic": Statistic.DAMAGE,
			"value": 0.01})])[0]])
	assert_eq(system.fire(Event.HIT, owner, S + 1361, target), 0, "the ICD is not reset by a change of build")


func test_health_below_and_multi_hit_use_their_thresholds() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var other: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.HEALTH_BELOW,
			"effect": &"fortified", "threshold": 0.3, "icd_s": 6.0})]))
	owner.health = roundi(float(owner.max_health) * 0.4)
	assert_eq(system.fire(Event.HEALTH_BELOW, owner, S), 0, "at 40 % it does not fire")
	owner.health = roundi(float(owner.max_health) * 0.3)
	assert_eq(system.fire(Event.HEALTH_BELOW, owner, S), 0, "at exactly 30 % neither: it is not under it")
	owner.health = roundi(float(owner.max_health) * 0.25)
	assert_eq(system.fire(Event.HEALTH_BELOW, owner, S), 1, "under 30 % it does")
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.MULTI_HIT,
			"effect": &"damage_up", "event_value": 3, "icd_s": 6.0})]))
	assert_eq(system.fire(Event.MULTI_HIT, owner, S + 1000, null, Source.ALL, 0, false, 2), 0,
			"two targets are not three")
	assert_eq(system.fire(Event.MULTI_HIT, owner, S + 1000, null, Source.ALL, 0, false, 3), 1, "three are")
	assert_eq(system.fire(Event.MULTI_HIT, owner, S + 1001, null, Source.ALL, 0, false, 5), 0,
			"and a bigger blow inside the ICD does not fire it again")


func test_a_trigger_filters_the_hits_by_source_and_damage_type() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var other: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable",
			"effect_target": Target.TARGET, "source": Source.DAMAGE_TYPE, "damage_type_mask": 56, "icd_s": 6.0})]))
	assert_eq(system.fire(Event.HIT, owner, S, other, Source.LIGHT, DamageFormula.DamageType.SLASH), 0,
			"a physical hit does not fire it")
	assert_eq(system.fire(Event.HIT, owner, S, other, Source.HEAVY, DamageFormula.DamageType.BLUNT), 0,
			"nor a blunt one")
	assert_eq(system.fire(Event.HIT, owner, S, other, Source.LIGHT, DamageFormula.DamageType.FIRE), 1,
			"an elemental hit does")
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable",
			"effect_target": Target.TARGET, "source": Source.HEAVY, "icd_s": 6.0})]))
	assert_eq(system.fire(Event.HIT, owner, S + 1000, other, Source.LIGHT, DamageFormula.DamageType.SLASH), 0,
			"a trigger for heavy attacks ignores a light one")
	assert_eq(system.fire(Event.HIT, owner, S + 1000, other, Source.HEAVY, DamageFormula.DamageType.SLASH), 1,
			"and fires on a heavy one")


func test_the_effect_reaches_whoever_the_passive_says() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var ally: Combatant = _body(2, VARDHEIM, Vector3(2.0, 0.0, 0.0), 0.0)
	var enemy: Combatant = _body(3, SOLMARCH, Vector3(0.0, 0.0, -3.0), PI)
	var far_enemy: Combatant = _body(4, SOLMARCH, Vector3(0.0, 0.0, -30.0), PI)
	_settle()
	var applied: Array[Dictionary] = _record()
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.PARRY, "effect": &"fortified"})]))
	system.fire(Event.PARRY, owner, S, enemy)
	assert_eq(applied[0]["target"], owner, "SELF: the owner")
	applied.clear()
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable",
			"effect_target": Target.TARGET})]))
	system.fire(Event.HIT, owner, S + 1000, enemy)
	assert_eq(applied[0]["target"], enemy, "TARGET: the one hit")
	applied.clear()
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.HEAL_GIVEN, "effect": &"fortified",
			"effect_target": Target.ALLIES_IN_RADIUS, "radius_m": 5.0, "max_targets": 2})]))
	system.fire(Event.HEAL_GIVEN, owner, S + 2000, enemy)
	assert_eq(applied[0]["target"], ally, "ALLIES_IN_RADIUS: the ally within 5 m, not the owner")
	applied.clear()
	system.set_passive_list(owner, _ticks([_definition({"kind": TRIGGER, "event": Event.KILL_OR_DOWN,
			"effect": &"vulnerable", "effect_target": Target.ENEMIES_IN_RADIUS, "radius_m": 5.0, "max_targets": 1})]))
	system.fire(Event.KILL_OR_DOWN, owner, S + 3000)
	assert_eq(applied[0]["target"], enemy, "ENEMIES_IN_RADIUS: the enemy within 5 m, not the one 30 m away")
	applied.clear()
	far_enemy.health = 0
	system.fire(Event.KILL_OR_DOWN, owner, S + 4000)
	assert_eq(applied[0]["target"], enemy, "a dead enemy is not a target")
	# The radius is measured from the subject of the event when there is one.
	applied.clear()
	enemy.health = 0
	ally.entity.realm = SOLMARCH
	_settle()
	system.fire(Event.KILL_OR_DOWN, owner, S + 5000, enemy)
	assert_eq(applied.size(), 1, "the dead subject is skipped and its neighbours are reached")
	assert_eq(applied[0]["target"], ally, "the one within 5 m of where it fell")


func test_the_duration_of_an_effect_follows_the_giver_and_the_target() -> void:
	var giver: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	var slowed: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"slowed"))
	var bleed: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"bleed"))
	assert_eq(system.status_duration(1, target, slowed, slowed.duration_ticks, S), slowed.duration_ticks,
			"without passives, the status's own duration")
	_give(giver, [&"attr_dex_50"])
	assert_eq(system.status_duration(1, target, slowed, slowed.duration_ticks, S), roundi(slowed.duration_ticks * 1.05),
			"DEX 50: the slows it applies last 5 % longer")
	assert_eq(system.status_duration(1, target, bleed, bleed.duration_ticks, S), bleed.duration_ticks,
			"but not its bleeds")
	assert_eq(system.status_duration(2, target, slowed, slowed.duration_ticks, S), slowed.duration_ticks,
			"nor those applied by someone else")
	_give(target, [&"firmness"])
	assert_eq(system.status_duration(1, target, slowed, slowed.duration_ticks, S),
			roundi(float(slowed.duration_ticks) * 1.05 * 0.9), "and CC_TAKEN shortens the controls on the target")
	assert_eq(system.status_duration(1, target, bleed, bleed.duration_ticks, S), bleed.duration_ticks,
			"a bleed is not a control")
	assert_eq(system.status_duration(1, target, bleed, 30, S), 30,
			"and a duration that no passive touches is left alone, whole pulses or not")
	# A pulsing status keeps a whole number of pulses.
	_give_made(giver, [_definition({"statistic": Statistic.STATUS_DURATION_GIVEN, "value": 0.1,
			"condition": Condition.SELF_HEALTH_ABOVE, "threshold": 0.5})])
	var stretched: int = system.status_duration(1, target, bleed, bleed.duration_ticks, S)
	assert_eq(stretched, 360, "+10 % of 6 s is 6.6 s, which keeps six whole pulses")
	assert_eq(stretched % bleed.pulse_ticks, 0, "a whole number of pulses")
	assert_eq(system.status_duration(1, target, bleed, 400, S), 420,
			"and 400 ticks stretched by 10 % keep seven")


func test_a_trigger_can_deal_flat_damage_to_the_subject() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var other: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var dealt: Array[Dictionary] = _record_damage()
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, [PassiveCatalog.passive(PassiveCatalog.passive_id(&"reprisal"))])
	assert_eq(system.fire(Event.BLOCK, owner, S, other), 1, "Reprisal fires on a block")
	if assert_eq(dealt.size(), 1, "it deals its damage once"):
		assert_eq(dealt[0]["target"], other, "to whoever hit the block")
		assert_eq(dealt[0]["amount"], 30, "30")
		assert_eq(dealt[0]["damage_type"], DamageFormula.DamageType.BLUNT, "blunt")
		assert_eq(dealt[0]["source"], 1, "from the owner")
	assert_eq(system.fire(Event.BLOCK, owner, S + 1, other), 0, "and not again inside its ICD")
	assert_eq(system.fire(Event.BLOCK, owner, S + 360, other), 1, "until the ICD ends")
	assert_eq(dealt.size(), 2, "two blows returned in all")


func test_a_passive_can_count_the_stacks_of_a_status_on_the_target() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	_give(owner, [&"ruthless"])
	var bleed: int = CombatCatalog.status_id(&"bleed")
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, target, S)), 0.0, 0.0001,
			"no bleed on the target, nothing")
	_director.status.apply(target, bleed, 1, S)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, target, S)), 0.005, 0.0001,
			"one stack: 0.5 %")
	_director.status.apply(target, bleed, 1, S, 0, 2)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, target, S)), 0.01, 0.0001,
			"two stacks: 1 % (the bleed takes no more)")
	_director.status.apply(target, bleed, 1, S, 0, 2)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, target, S)), 0.01, 0.0001,
			"more stacks do not go past 1 %")
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, null, S)), 0.0, 0.0001,
			"and without a target there are no stacks")


func test_a_passive_can_add_seconds_to_the_duration_of_a_status() -> void:
	var giver: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var system: PassiveSystem = _director.passives
	var bleed: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"bleed"))
	var slowed: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"slowed"))
	_give(giver, [&"haemorrhage"])
	assert_eq(system.status_duration_add(1, target, bleed, S), 120, "Haemorrhage adds 2 s to a bleed")
	assert_eq(system.status_duration(1, target, bleed, bleed.duration_ticks, S), bleed.duration_ticks + 120,
			"which takes it from 6 to 8 s (eight whole pulses)")
	assert_eq(system.status_duration_add(1, target, slowed, S), 0, "a slow is not a bleed")
	assert_eq(system.status_duration_add(2, target, bleed, S), 0, "nor someone else's bleed")


func test_being_still_for_a_second_turns_self_still_on() -> void:
	var owner: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var system: PassiveSystem = _director.passives
	system.set_passive_list(owner, _ticks([_definition({"statistic": Statistic.DAMAGE, "value": 0.06,
			"condition": Condition.SELF_STILL})]))
	for tick: int in range(S, S + 60):
		owner.freeze(tick)
		system.note_motion(owner, tick)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, null, S + 59)), 0.0, 0.0001,
			"59 ticks without moving is not a second")
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, null, S + 60)), 0.06, 0.0001,
			"60 ticks are")
	CombatFixture.place(owner.entity, Vector3(1.0, 0.0, 0.0), 0.0)
	owner.freeze(S + 61)
	system.note_motion(owner, S + 61)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, null, S + 61)), 0.0, 0.0001,
			"moving starts the count again")
	for tick: int in range(S + 62, S + 122):
		owner.freeze(tick)
		system.note_motion(owner, tick)
	assert_near(system.stat(owner, Statistic.DAMAGE, system.context_of(owner, null, S + 121)), 0.06, 0.0001,
			"and another second without moving turns it on again")


func test_passives_are_given_and_forgotten_with_their_owner() -> void:
	var duel: Array[Combatant] = _duel()
	var system: PassiveSystem = _director.passives
	assert_false(system.has_passives(1), "nobody has passives at the start")
	_give(duel[0], [&"sharp_edge", &"no_existe"])
	assert_eq(system.passives_of(1).size(), 1, "an id that is not in the closed set is ignored")
	_give(duel[0], [])
	assert_false(system.has_passives(1), "an empty list takes them away")
	_give(duel[0], [&"sharp_edge", &"finisher"])
	_director.remove(1, S)
	assert_false(system.has_passives(1), "leaving the zone forgets them")
	assert_eq(system.passives_of(1).size(), 0, "and nothing is left of them")


# --- The system, in real hits ------------------------------------------------------------------

func test_the_statistics_change_a_real_hit() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_eq(victim.health, 1000 - 90, "the light attack takes off 90")
	# Passives of the test with figures large enough to be seen in a hit of 90 (the tree's own are now small).
	_give_made(attacker, [_definition({"statistic": Statistic.DAMAGE, "value": 0.1, "source": Source.LIGHT,
			"condition": Condition.WEAPON_ACTIVE, "family": &"sword_shield"})])
	victim.heal_full()
	CombatFixture.start_light_active(attacker, S + 100)
	_tick(S + 100)
	assert_eq(victim.health, 1000 - 99, "+10 % of light attacks: 99")
	_give_made(victim, [_definition({"statistic": Statistic.MITIGATION, "value": 0.06,
			"condition": Condition.SELF_HEALTH_ABOVE, "threshold": 0.5, "family": &"sword_shield"})])
	victim.heal_full()
	CombatFixture.start_light_active(attacker, S + 200)
	_tick(S + 200)
	assert_eq(victim.health, 1000 - roundi(99.0 * 0.94), "and 6 % less damage taken (above 50 % health)")
	# The mitigation needs the condition: under half health it does not apply.
	victim.health = 400
	CombatFixture.start_light_active(attacker, S + 300)
	_tick(S + 300)
	assert_eq(victim.health, 400 - 99, "under 50 % health it does not apply")
	# Armor penetration: the victim's armor is 500 above the reference and the attacker ignores 10 % of it.
	var rules: CombatRules = CombatCatalog.rules()
	_give(victim, [])
	_give(attacker, [])
	victim.armor_physical = rules.armor_ref_for(DamageFormula.DamageType.SLASH) + 500
	victim.heal_full()
	CombatFixture.start_light_active(attacker, S + 400)
	_tick(S + 400)
	var with_armor: int = victim.health
	victim.heal_full()
	_give_made(attacker, [_definition({"statistic": Statistic.ARMOR_PENETRATION, "value": 0.1,
			"condition": Condition.WEAPON_ACTIVE, "family": &"sword_shield"})])
	CombatFixture.start_light_active(attacker, S + 500)
	_tick(S + 500)
	var expected: int = DamageFormula.compute(90, 0, 0, 0, 1.0, false, false, 0.0, 0.0, 0,
			roundi(float(victim.armor_physical) * 0.9), rules.crit_multiplier, 1.0, 0.0,
			rules.armor_ref_for(DamageFormula.DamageType.SLASH), 0).damage
	assert_eq(victim.health, 1000 - expected, "ignoring 10 % of the armor is the formula with the reduced armor")
	assert_true(expected > 1000 - with_armor, "and it hurts more than with the whole armor")


func test_backstab_and_block_stamina_follow_the_passives() -> void:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var victim: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), 0.0)
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_eq(victim.health, 1000 - 135, "from behind: 90 × 1.5")
	_give(attacker, [&"from_behind"])
	victim.heal_full()
	CombatFixture.start_light_active(attacker, S + 100)
	_tick(S + 100)
	assert_eq(victim.health, 1000 - roundi(90.0 * 1.5 * 1.012), "From Behind: the backstab multiplier is 1.2 % higher")
	# Blocking: Solid Guard makes the block 10 % cheaper.
	var blocker: Combatant = _body(3, VARDHEIM, Vector3(50.0, 0.0, 0.0), 0.0)
	var shield: Combatant = _body(4, SOLMARCH, Vector3(50.0, 0.0, -1.5), PI)
	CombatFixture.start_light_active(blocker, S + 200)
	CombatFixture.start_block(shield, S + 170)
	var stamina_before: int = _combat_of(shield).stamina
	_tick(S + 200)
	assert_eq(_combat_of(shield).stamina, stamina_before - 90, "1 stamina per point absorbed")
	_give(shield, [&"solid_guard"])
	CombatFixture.start_light_active(blocker, S + 300)
	CombatFixture.start_block(shield, S + 270)
	stamina_before = _combat_of(shield).stamina
	_tick(S + 300)
	assert_eq(_combat_of(shield).stamina, stamina_before - 81, "with Solid Guard, 10 % less")


func test_controls_on_whoever_has_firmness_last_less() -> void:
	var duel: Array[Combatant] = _duel()
	CombatFixture.start_heavy_active(duel[0], S)
	_tick()
	assert_eq(_combat_of(duel[1]).cc_until_tick, S + 30, "the heavy attack staggers for 0.5 s")
	_give(duel[1], [&"firmness"])
	CombatFixture.start_heavy_active(duel[0], S + 100)
	_tick(S + 100)
	assert_eq(_combat_of(duel[1]).cc_until_tick, S + 100 + 27, "with Firmness, 10 % less")
	# A parry's stagger on the attacker follows the attacker's CC_TAKEN.
	var other_attacker: Combatant = _body(3, VARDHEIM, Vector3(50.0, 0.0, 0.0), 0.0)
	var other_victim: Combatant = _body(4, SOLMARCH, Vector3(50.0, 0.0, -1.5), PI)
	_give(other_attacker, [&"firmness"])
	CombatFixture.start_light_active(other_attacker, S + 200)
	CombatFixture.start_block(other_victim, S + 198, true)
	_tick(S + 200)
	assert_eq(_combat_of(other_attacker).cc_until_tick, S + 200 + roundi(36.0 * 0.9),
			"and the parried attacker staggers less")


func test_a_parry_fires_its_trigger_once_per_internal_cooldown() -> void:
	var duel: Array[Combatant] = _duel()
	var attacker: Combatant = duel[0]
	var victim: Combatant = duel[1]
	_give(victim, [&"repression"])
	CombatFixture.start_light_active(attacker, S)
	CombatFixture.start_block(victim, S - 2, true)
	_tick()
	assert_true(_has(victim, &"damage_up"), "a parry fires Repression")
	var effect: StatusSystem.ActiveEffect = _effect_of(victim, &"damage_up")
	assert_near(effect.magnitude, 0.06, 0.0001, "+6 % damage")
	assert_eq(effect.until_tick, S + 120, "for 2 s")
	CombatFixture.start_light_active(attacker, S + 100)
	CombatFixture.start_block(victim, S + 98, true)
	_tick(S + 100)
	assert_eq(_triggers(), 1, "a second parry inside the ICD of 6 s does not fire it")
	CombatFixture.start_light_active(attacker, S + 400)
	CombatFixture.start_block(victim, S + 398, true)
	_tick(S + 400)
	assert_eq(_triggers(), 2, "after the ICD it does")


func test_a_block_fires_the_trigger_of_whoever_blocks() -> void:
	var duel: Array[Combatant] = _duel()
	_give_made(duel[1], [_definition({"kind": TRIGGER, "event": Event.BLOCK, "effect": &"fortified",
			"effect_magnitude": 0.1, "effect_duration_s": 3.0, "icd_s": 6.0})])
	CombatFixture.start_light_active(duel[0], S)
	CombatFixture.start_block(duel[1], S - 30)
	_tick()
	assert_eq(duel[1].health, 1000, "the shield stops it")
	assert_true(_has(duel[1], &"fortified"), "and blocking fires the trigger")
	assert_eq(_effect_of(duel[1], &"fortified").until_tick, S + 180, "for 3 s")
	assert_false(_has(duel[0], &"fortified"), "not on the attacker")
	# An impact (no block) does not fire it.
	CombatFixture.start_light_active(duel[0], S + 100)
	_combat_of(duel[1]).action = CombatState.Action.NONE
	_tick(S + 100)
	assert_eq(_triggers(), 1, "an impact is not a block")


func test_starting_a_dodge_fires_the_trigger() -> void:
	var duel: Array[Combatant] = _duel()
	_give(duel[1], [&"momentum"])
	CombatFixture.start_dodge(duel[1], S)
	_tick()
	assert_true(_has(duel[1], &"damage_up"), "starting a dodge fires Momentum")
	assert_near(_effect_of(duel[1], &"damage_up").magnitude, 0.03, 0.0001, "+3 % damage")
	_tick(S + 1)
	assert_eq(_triggers(), 1, "only the tick on which the dodge starts counts")
	CombatFixture.start_dodge(duel[1], S + 60)
	_tick(S + 60)
	assert_eq(_triggers(), 1, "inside the ICD of 8 s it does not fire again")
	CombatFixture.start_dodge(duel[1], S + 540)
	_tick(S + 540)
	assert_eq(_triggers(), 2, "after the ICD it does")


func test_killing_fires_the_trigger_of_the_attacker() -> void:
	var duel: Array[Combatant] = _duel()
	duel[0].entity.kind = NetProtocol.EntityKind.NPC
	duel[1].entity.kind = NetProtocol.EntityKind.NPC
	_give(duel[0], [&"thirst_for_steel"])
	duel[1].health = 10
	CombatFixture.start_light_active(duel[0], S)
	_tick()
	assert_true(duel[1].is_dead(), "the victim dies")
	assert_true(_has(duel[0], &"damage_up"), "and killing it fires Thirst for Steel")
	assert_near(_effect_of(duel[0], &"damage_up").magnitude, 0.06, 0.0001, "+6 % damage")
	assert_eq(_effect_of(duel[0], &"damage_up").until_tick, S + 360, "for 6 s")


func test_healing_someone_else_fires_the_trigger_of_the_healer() -> void:
	var duel: Array[Combatant] = _duel()
	_give_made(duel[0], [_definition({"kind": TRIGGER, "event": Event.HEAL_GIVEN, "effect": &"fortified",
			"icd_s": 6.0})])
	duel[1].health = 500
	duel[0].health = 500
	assert_eq(_director.status.heal(duel[1], 1, 100, CombatSource.NONE, S), 100, "it heals 100")
	assert_true(_has(duel[0], &"fortified"), "and the healer's trigger fires")
	_director.status.heal(duel[0], 1, 100, CombatSource.NONE, S + 1)
	assert_eq(_triggers(), 1, "healing oneself is not healing someone else")


func test_dropping_under_a_health_threshold_fires_the_trigger_once_per_cooldown() -> void:
	var duel: Array[Combatant] = _duel()
	var victim: Combatant = duel[1]
	_give(victim, [&"attr_con_100"])
	victim.health = 400
	CombatFixture.start_light_active(duel[0], S)
	_tick()
	assert_eq(victim.health, 310, "at 31 %")
	assert_false(_has(victim, &"fortified"), "nothing happens yet")
	victim.health = 350
	CombatFixture.start_light_active(duel[0], S + 100)
	_tick(S + 100)
	assert_eq(victim.health, 260, "26 %")
	assert_true(_has(victim, &"fortified"), "under 30 % it fires")
	var effect: StatusSystem.ActiveEffect = _effect_of(victim, &"fortified")
	assert_near(effect.magnitude, 0.1, 0.0001, "10 % less damage taken")
	assert_eq(effect.until_tick, S + 100 + 240, "for 4 s")
	victim.health = 300
	CombatFixture.start_light_active(duel[0], S + 200)
	_tick(S + 200)
	assert_eq(_triggers(), 1, "another hit under the threshold inside the ICD of 30 s does not fire it again")


func test_an_impact_fires_hit_and_applies_its_effect_to_the_target() -> void:
	var duel: Array[Combatant] = _duel()
	_give_made(duel[0], [_definition({"kind": TRIGGER, "event": Event.HIT, "effect": &"vulnerable",
			"effect_target": Target.TARGET, "icd_s": 6.0, "icd_per_target": true})])
	CombatFixture.start_light_active(duel[0], S)
	_tick()
	assert_true(_has(duel[1], &"vulnerable"), "the impact applies the trigger's effect to the target")
	CombatFixture.start_heavy_active(duel[0], S + 100)
	_tick(S + 100)
	assert_eq(_triggers(), 1, "the same target inside the ICD: nothing")
	var third: Combatant = _body(3, SOLMARCH, Vector3(0.0, 0.0, -2.5), PI)
	CombatFixture.start_light_active(duel[0], S + 200)
	_tick(S + 200)
	assert_true(_has(third, &"vulnerable"), "another target has its own cooldown")
	assert_eq(_triggers(), 2, "two targets, two firings")


func test_tainted_tip_poisons_the_target_of_a_quick_shot() -> void:
	var shooter: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -10.0), PI)
	_give(shooter, [&"tainted_tip"])
	var point: Vector3 = target.entity.get_position() + CENTER
	_shoot(shooter, &"bow_quick", S, point)
	_run(S, S + 90)
	assert_true(target.health < 1000, "the quick shot lands")
	assert_true(_has(target, &"poisoned"), "and Tainted Tip poisons its target")
	assert_false(_has(shooter, &"poisoned"), "not the shooter")
	assert_eq(_triggers(), 1, "one firing")
	target.heal_full()
	_shoot(shooter, &"bow_quick", S + 200, point)
	_run(S + 200, S + 290)
	assert_true(target.health < 1000, "the second quick shot lands")
	assert_eq(_triggers(), 1, "the same target inside the 6 s: nothing")


func test_a_fully_drawn_shot_fires_its_trigger_and_a_quick_one_does_not() -> void:
	var shooter: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -10.0), PI)
	_give_made(shooter, [_definition({"kind": TRIGGER, "event": Event.DRAWN_SHOT_HIT, "effect": &"fortified",
			"icd_s": 6.0})])
	var point: Vector3 = target.entity.get_position() + CENTER
	_shoot(shooter, &"bow_quick", S, point)
	_run(S, S + 90)
	assert_true(target.health < 1000, "the quick shot lands")
	assert_eq(_triggers(), 0, "but it is not a drawn one")
	var drawn: AttackTicks = CombatCatalog.attack(CombatCatalog.attack_id(&"bow_drawn"))
	target.heal_full()
	_shoot(shooter, &"bow_drawn", S + 200, point, drawn.charge_max_ticks)
	_run(S + 200, S + 290)
	assert_true(target.health < 1000, "the drawn shot lands")
	assert_eq(_triggers(), 1, "and fires the trigger")
	target.heal_full()
	_shoot(shooter, &"bow_drawn", S + 600, point, drawn.charge_min_ticks)
	_run(S + 600, S + 690)
	assert_eq(_triggers(), 1, "a shot that is not fully drawn does not")


func test_a_blow_that_hits_several_targets_fires_multi_hit() -> void:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var first: Combatant = _body(2, SOLMARCH, Vector3(-0.6, 0.0, -1.4), PI)
	var second: Combatant = _body(3, SOLMARCH, Vector3(0.6, 0.0, -1.4), PI)
	# Both in the same catalog, so that they do not share the internal cooldown.
	var both: Array[PassiveTicks] = _ticks([
			_definition({"kind": TRIGGER, "event": Event.MULTI_HIT, "event_value": 2, "effect": &"damage_up",
					"icd_s": 6.0}),
			_definition({"kind": TRIGGER, "event": Event.MULTI_HIT, "event_value": 3, "effect": &"damage_up",
					"icd_s": 6.0})])
	_director.passives.set_passive_list(attacker, [both[0]])
	CombatFixture.start_light_active(attacker, S)
	_tick()
	assert_true(first.health < 1000 and second.health < 1000, "the blow reaches both")
	assert_true(_has(attacker, &"damage_up"), "two targets in one blow fire MULTI_HIT(2)")
	_director.status.clear(attacker)
	_director.passives.set_passive_list(attacker, [both[1]])
	first.heal_full()
	second.heal_full()
	CombatFixture.start_light_active(attacker, S + 100)
	_tick(S + 100)
	assert_true(first.health < 1000 and second.health < 1000, "again both")
	assert_false(_has(attacker, &"damage_up"), "two are not the three it asks for")
	# A blow on a single target is not a multi-hit, and whoever died earlier in the tick is not counted.
	second.health = 0
	second.mark_dead(S + 200, 0, 0)
	first.heal_full()
	_director.passives.set_passive_list(attacker, [both[0]])
	CombatFixture.start_light_active(attacker, S + 400)
	_tick(S + 400)
	assert_true(first.health < 1000, "only the first one is hit")
	assert_false(_has(attacker, &"damage_up"), "one target is not a multi-hit")
	assert_eq(_triggers(), 1, "and nothing fires")


func test_lifesteal_heals_the_attacker_for_its_share_of_the_damage() -> void:
	var duel: Array[Combatant] = _duel()
	duel[0].health = 500
	_give_made(duel[0], [_definition({"statistic": Statistic.LIFESTEAL, "value": 0.04})])
	CombatFixture.start_light_active(duel[0], S)
	_tick()
	assert_eq(duel[1].health, 1000 - 90, "the light attack takes off 90")
	assert_eq(duel[0].health, 500 + 4, "and 4 % of it (3.6, rounded) heals the attacker")


func test_structure_damage_adds_to_the_hits_on_a_gate() -> void:
	FortressFixture.add_fortress(_world, FortressFixture.make_definition())
	var controller := FortressController.new()
	controller.setup(_world, NetEntityRegistry.new(), 0)
	_director.set_structure_targets(controller.get_structure_targets())
	_director.structure_hit.connect(controller.on_structure_hit)
	_director.event_emitted.connect(controller.on_combat_event)
	await wait_physics_frames(2)
	var attacker: Combatant = _body(1, VARDHEIM, Vector3(77.5, 0.0, 0.0), -PI * 0.5)
	_settle()
	var target: StructureTarget = controller.get_structure_targets()[0]
	var attack: AttackTicks = CombatCatalog.attack(_light_id())
	var before: int = target.state.gate_health
	_gate_hit(attacker, attack, target, S)
	var plain: int = before - target.state.gate_health
	assert_true(plain > 0, "the gate takes damage")
	_give(attacker, [&"attr_str_25"])
	before = target.state.gate_health
	_gate_hit(attacker, attack, target, S + 10)
	var rules: CombatRules = CombatCatalog.rules()
	var expected: int = roundi(float(DamageFormula.compute(attack.base_damage, 0, 0, 0, 1.0, false, false, 0.0,
			0.0, 0, 0, rules.crit_multiplier).damage) * rules.structure_multiplier(attack.damage_type) * 1.05)
	assert_eq(before - target.state.gate_health, expected, "STR 25: 5 % more")


func test_only_a_fully_drawn_shot_gets_the_drawn_shot_passives() -> void:
	var shooter: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -10.0), PI)
	var point: Vector3 = target.entity.get_position() + CENTER
	var drawn: AttackTicks = CombatCatalog.attack(CombatCatalog.attack_id(&"bow_drawn"))
	var full_plain: int = _shot_loss(shooter, target, &"bow_drawn", S, point, drawn.charge_max_ticks)
	var loose_plain: int = _shot_loss(shooter, target, &"bow_drawn", S + 200, point, drawn.charge_min_ticks)
	assert_true(full_plain > loose_plain, "the fully drawn shot hurts more")
	_give(shooter, [&"taut_string"])
	var full_taut: int = _shot_loss(shooter, target, &"bow_drawn", S + 400, point, drawn.charge_max_ticks)
	var loose_taut: int = _shot_loss(shooter, target, &"bow_drawn", S + 600, point, drawn.charge_min_ticks)
	assert_eq(loose_taut, loose_plain, "a shot loosed early gets nothing from Taut String")
	assert_true(full_taut > full_plain and full_taut <= full_plain + roundi(float(full_plain) * 0.05) + 1,
			"the fully drawn one gets 5 %% more (%d -> %d)" % [full_plain, full_taut])


func test_healing_and_durations_follow_the_passives_in_the_status_system() -> void:
	var duel: Array[Combatant] = _duel()
	var healer: Combatant = duel[0]
	var target: Combatant = duel[1]
	target.health = 500
	_give(healer, [&"attr_foc_25"])
	assert_eq(_director.status.heal(target, 1, 100, CombatSource.NONE, S), 103, "FOC 25: 3 % more healing done")
	_give_made(target, [_definition({"statistic": Statistic.HEALING_RECEIVED, "value": 0.1,
			"condition": Condition.WEAPON_ACTIVE, "family": &"sword_shield"})])
	target.health = 500
	assert_eq(_director.status.heal(target, 1, 100, CombatSource.NONE, S), roundi(100.0 * 1.03 * 1.1),
			"and 10 % more received")
	target.health = 500
	assert_eq(_director.status.heal(target, 2, 100, CombatSource.NONE, S), 110, "a healer without passives: only the target's")
	# The slow the healer applies lasts 5 % longer (DEX 50).
	_give(healer, [&"attr_dex_50"])
	_director.status.apply(target, CombatCatalog.status_id(&"slowed"), 1, S)
	assert_eq(_effect_of(target, &"slowed").until_tick, S + roundi(180.0 * 1.05), "3.15 s instead of 3 s")
	_director.status.apply(target, CombatCatalog.status_id(&"bleed"), 1, S)
	var bleed: StatusTicks = CombatCatalog.status(CombatCatalog.status_id(&"bleed"))
	assert_eq(_effect_of(target, &"bleed").until_tick, S + bleed.duration_ticks, "a bleed is not a slow")


func test_the_revived_one_returns_with_more_health_with_foc_50() -> void:
	var reviver: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var target: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), PI)
	_settle()
	var revived: int = CombatCatalog.rules().revived_health
	assert_eq(_director.downed.passives, _director.passives, "the downed system shares the zone's passives")
	_director.downed.down(target, 0, CombatSource.NONE, S)
	assert_true(target.is_downed(), "knocked down")
	reviver.interact_action = CombatState.Action.REVIVE
	_director.downed._complete(reviver, target, S, CombatCatalog.tables())
	assert_false(target.is_downed(), "revived")
	assert_eq(target.health, revived, "with the health of the rules")
	_give(reviver, [&"attr_foc_50"])
	_director.downed.down(target, 0, CombatSource.NONE, S + 10)
	reviver.interact_action = CombatState.Action.REVIVE
	_director.downed._complete(reviver, target, S + 10, CombatCatalog.tables())
	assert_eq(target.health, roundi(float(revived) * 1.05), "with FOC 50, 5 % more")


func test_reprisal_returns_the_blow_to_whoever_hits_the_block() -> void:
	var duel: Array[Combatant] = _duel()
	_give(duel[1], [&"reprisal"])
	CombatFixture.start_light_active(duel[0], S)
	CombatFixture.start_block(duel[1], S - 30)
	_tick()
	assert_eq(duel[1].health, 1000, "the shield stops it")
	assert_eq(duel[0].health, 1000 - 30, "and the attacker takes the 30 blunt damage back")
	CombatFixture.start_light_active(duel[0], S + 100)
	CombatFixture.start_block(duel[1], S + 98, true)
	_tick(S + 100)
	assert_eq(duel[0].health, 970, "a parry is not a block: nothing comes back")


func test_knockback_taken_is_halved_while_blocking_with_firm_footing() -> void:
	var attacker: Combatant = _body(1, VARDHEIM, Vector3.ZERO, 0.0)
	var victim: Combatant = _body(2, SOLMARCH, Vector3(0.0, 0.0, -1.5), 0.0)
	CombatFixture.start_heavy_active(attacker, S)
	_tick()
	assert_vec_near(_combat_of(victim).knockback, Vector2(0.0, -4.0), 0.01, "the heavy attack pushes 4 m/s")
	_give(victim, [&"firm_footing"])
	CombatFixture.start_heavy_active(attacker, S + 100)
	CombatFixture.start_block(victim, S + 70)
	_tick(S + 100)
	assert_vec_near(_combat_of(victim).knockback, Vector2(0.0, -2.0), 0.01,
			"Firm Footing: half as far while blocking (the blow comes from behind, so it lands)")


func test_haemorrhage_makes_the_bleed_last_two_seconds_longer() -> void:
	var duel: Array[Combatant] = _duel()
	_give(duel[0], [&"haemorrhage"])
	_director.status.apply(duel[1], CombatCatalog.status_id(&"bleed"), 1, S)
	assert_eq(_effect_of(duel[1], &"bleed").until_tick, S + 480, "6 s and 2 s more")
	_director.status.apply(duel[1], CombatCatalog.status_id(&"slowed"), 1, S)
	assert_eq(_effect_of(duel[1], &"slowed").until_tick, S + 180, "a slow is not a bleed")


func test_passives_leave_the_predicted_state_alone() -> void:
	var duel: Array[Combatant] = _duel()
	_give(duel[0], [&"sharp_edge", &"from_behind", &"attr_con_100"])
	_give(duel[1], [&"bastion", &"firmness", &"solid_guard", &"repression"])
	var before: PackedByteArray = duel[1].get_character().get_state().encode()
	_tick()
	assert_eq(duel[1].get_character().get_state().encode(), before,
			"a tick with passives and no hits changes nothing in what the client predicts")
	var attacker_before: PackedByteArray = duel[0].get_character().get_state().encode()
	_tick(S + 1)
	assert_eq(duel[0].get_character().get_state().encode(), attacker_before, "nor in the attacker's state")
