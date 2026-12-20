class_name PassiveSystem
extends RefCounted
## Passives of the closed set on the server (CMB-55, docs/advancement.md section 7.3): which passives each
## combatant has, what they add to each server-side statistic in a given situation and which triggers fire.
## [br][br]
## [b]Statistics[/b]: [method stat] adds the values of the STAT passives whose condition holds in the
## [PassiveContext] of the moment; the helpers of this class build that context and return the multiplier
## ([code]1 + Σ[/code]) the [CombatDirector] and the [StatusSystem] apply. Percentages of the same statistic
## add; those of different statistics multiply. With no passives every helper answers 1 (or 0) without
## looking at anything else.
## [br][br]
## [b]Triggers[/b]: [method fire] is called when an event happens. A trigger whose event matches, whose
## condition holds and whose internal cooldown has expired applies its status through [member apply_status]
## and is not heard again until its ICD ends: one per character, or one per target when the passive says so.
## There is no randomness anywhere: the same events give the same effects.
## [br][br]
## It holds no clock and no nodes: the tick is always given. A combatant that leaves must be cleared
## ([method clear]) so that nothing keeps it alive.

## Applies a status: [code](target: Combatant, status_id: int, source_id: int, s: int, duration_ticks: int,
## applications: int, magnitude: float) -> bool[/code]. The director sets it to its [method StatusSystem.apply].
var apply_status: Callable = Callable()
## Deals flat damage: [code](target: Combatant, amount: int, damage_type: int, source_id: int, s: int) -> bool[/code].
## The director sets it to its own; a trigger whose effect is damage counts as fired without it.
var deal_damage: Callable = Callable()
## Every combatant of the zone, by net_id: [code]() -> Array[Combatant][/code] (for the effects in a radius).
var combatants_of: Callable = Callable()

## Ticks without moving that count as being still (SELF_STILL), and how far counts as moving (m).
const STILL_TICKS: int = 60
const STILL_EPSILON_SQ: float = 0.0025

## Counters for the run (for the server report).
var stats: Dictionary[StringName, int] = {
	&"triggers": 0, &"triggers_on_cooldown": 0,
}

var _owners: Dictionary[int, Array] = {}
var _combatants: Dictionary[int, Combatant] = {}
# net_id -> { internal cooldown key -> first tick on which the trigger may fire again }
var _ready: Dictionary[int, Dictionary] = {}
var _still_anchor: Dictionary[int, Vector3] = {}
var _still_since: Dictionary[int, int] = {}
var _any_multi_hit: bool = false


# --- Who has what --------------------------------------------------------------------------------

## Gives [param combatant] the passives [param ids] of the [PassiveCatalog] (the ids that do not exist are
## ignored), replacing the ones it had. Internal cooldowns already running are kept.
func set_passives(combatant: Combatant, ids: PackedInt32Array) -> void:
	var list: Array[PassiveTicks] = []
	for id: int in ids:
		var passive: PassiveTicks = PassiveCatalog.passive(id)
		if passive != null:
			list.append(passive)
	set_passive_list(combatant, list)


## Like [method set_passives], with the passives already converted (the tests build them by hand).
func set_passive_list(combatant: Combatant, list: Array[PassiveTicks]) -> void:
	if combatant == null:
		return
	var net_id: int = combatant.get_id()
	if list.is_empty():
		clear(net_id)
		return
	_owners[net_id] = list
	_combatants[net_id] = combatant
	if not _ready.has(net_id):
		var empty: Dictionary = {}
		_ready[net_id] = empty
	_any_multi_hit = _any_multi_hit or _has_event(list, PassiveDefinition.Event.MULTI_HIT)


## Forgets [param net_id] (it left the zone).
func clear(net_id: int) -> void:
	_owners.erase(net_id)
	_combatants.erase(net_id)
	_ready.erase(net_id)
	_still_anchor.erase(net_id)
	_still_since.erase(net_id)
	_any_multi_hit = _any_multi_hit and _still_has_multi_hit()


## Forgets everyone (server shutdown).
func clear_all() -> void:
	_owners.clear()
	_combatants.clear()
	_ready.clear()
	_still_anchor.clear()
	_still_since.clear()
	_any_multi_hit = false


func has_passives(net_id: int) -> bool:
	return _owners.has(net_id)


## The passives of [param net_id] (empty if it has none).
func passives_of(net_id: int) -> Array[PassiveTicks]:
	var result: Array[PassiveTicks] = []
	for passive: PassiveTicks in _owners.get(net_id, []):
		result.append(passive)
	return result


# --- Statistics ---------------------------------------------------------------------------------

## What the passives of [param owner] add to [param statistic] ([enum PassiveDefinition.Statistic]) in
## [param context]; 0 when it has none or none applies.
func stat(owner: Combatant, statistic: int, context: PassiveContext) -> float:
	if owner == null:
		return 0.0
	var list: Array = _owners.get(owner.get_id(), [])
	var total: float = 0.0
	for passive: PassiveTicks in list:
		if not passive.is_stat() or passive.statistic != statistic:
			continue
		if not _accepts(passive, context):
			continue
		if PassiveRules.matches(passive, context):
			total += _value_of(passive, context)
	return total


## The facts about [param owner] (and [param subject], when there is one) at tick [param s].
func context_of(owner: Combatant, subject: Combatant, s: int) -> PassiveContext:
	var context := PassiveContext.new()
	if owner == null:
		return context
	var character: PlayerCharacter = owner.get_character()
	if character != null:
		var weapon: WeaponTicks = CombatCatalog.tables().weapon(character.combat.weapon_id)
		if weapon != null:
			context.owner_family = weapon.family
			context.owner_tags = weapon.tags
	context.owner_health = _health_fraction(owner)
	context.owner_blocking = (owner.frozen.defense & ActionMachine.DEFENSE_BLOCKING) != 0
	context.owner_still = _is_still(owner, s)
	if subject != null:
		context.has_target = true
		context.target_health = _health_fraction(subject)
		context.target_controlled = _is_controlled(subject)
		context.range_m = owner.frozen.position.distance_to(subject.frozen.position)
		for effect: StatusSystem.ActiveEffect in subject.effects:
			context.target_status_ids.append(effect.status_id)
			context.target_stacks[effect.status_id] = effect.stacks
	return context


## [code]1 + Σ DAMAGE[/code] of [param attacker] for a hit of kind [param source] and damage type
## [param damage_type] against [param victim]: [param from_behind], [param is_projectile] and [param full_draw]
## are what the conditions and the filters of its passives look at.
func damage_scale(attacker: Combatant, victim: Combatant, source: int, damage_type: int, s: int,
		from_behind: bool = false, is_projectile: bool = false, full_draw: bool = false) -> float:
	if attacker == null or not _owners.has(attacker.get_id()):
		return 1.0
	var context: PassiveContext = context_of(attacker, victim, s)
	context.source = source
	context.damage_type = damage_type
	context.from_behind = from_behind
	context.is_projectile = is_projectile
	context.full_draw = full_draw
	return 1.0 + stat(attacker, PassiveDefinition.Statistic.DAMAGE, context)


## [code]1 − Σ MITIGATION[/code] of [param victim] against [param attacker] (never below 0).
func damage_taken_scale(victim: Combatant, attacker: Combatant, s: int) -> float:
	if victim == null or not _owners.has(victim.get_id()):
		return 1.0
	var context: PassiveContext = context_of(victim, attacker, s)
	return maxf(1.0 - stat(victim, PassiveDefinition.Statistic.MITIGATION, context), 0.0)


## [code]1 + Σ STRUCTURE_DAMAGE[/code] of [param attacker] against a gate.
func structure_scale(attacker: Combatant, s: int) -> float:
	if attacker == null or not _owners.has(attacker.get_id()):
		return 1.0
	return 1.0 + stat(attacker, PassiveDefinition.Statistic.STRUCTURE_DAMAGE, context_of(attacker, null, s))


## [code]1 + Σ BACKSTAB[/code] of [param attacker]: what its blows from behind multiply by.
func backstab_scale(attacker: Combatant, s: int) -> float:
	if attacker == null or not _owners.has(attacker.get_id()):
		return 1.0
	return 1.0 + stat(attacker, PassiveDefinition.Statistic.BACKSTAB, context_of(attacker, null, s))


## Fraction of the victim's armor that [param attacker] ignores (Σ ARMOR_PENETRATION, at most 1).
func armor_penetration(attacker: Combatant, victim: Combatant, source: int, damage_type: int, s: int,
		is_projectile: bool = false, full_draw: bool = false) -> float:
	if attacker == null or not _owners.has(attacker.get_id()):
		return 0.0
	var context: PassiveContext = context_of(attacker, victim, s)
	context.source = source
	context.damage_type = damage_type
	context.is_projectile = is_projectile
	context.full_draw = full_draw
	return clampf(stat(attacker, PassiveDefinition.Statistic.ARMOR_PENETRATION, context), 0.0, 1.0)


## [code]1 + Σ BLOCK_STAMINA[/code] of [param blocker]: what blocking a point of damage costs it.
func block_stamina_scale(blocker: Combatant, s: int) -> float:
	if blocker == null or not _owners.has(blocker.get_id()):
		return 1.0
	return maxf(1.0 + stat(blocker, PassiveDefinition.Statistic.BLOCK_STAMINA, context_of(blocker, null, s)), 0.0)


## [code]1 + Σ CC_TAKEN[/code] of [param victim]: how long the controls imposed on it last.
func control_scale(victim: Combatant, s: int) -> float:
	if victim == null or not _owners.has(victim.get_id()):
		return 1.0
	return maxf(1.0 + stat(victim, PassiveDefinition.Statistic.CC_TAKEN, context_of(victim, null, s)), 0.0)


## [code]1 + Σ KNOCKBACK_TAKEN[/code] of [param victim]: how far the knockback of a hit pushes it.
func knockback_scale(victim: Combatant, s: int) -> float:
	if victim == null or not _owners.has(victim.get_id()):
		return 1.0
	return maxf(1.0 + stat(victim, PassiveDefinition.Statistic.KNOCKBACK_TAKEN, context_of(victim, null, s)), 0.0)


## Fraction of the damage it deals that [param attacker] heals (Σ LIFESTEAL).
func lifesteal_fraction(attacker: Combatant, s: int) -> float:
	if attacker == null or not _owners.has(attacker.get_id()):
		return 0.0
	return maxf(stat(attacker, PassiveDefinition.Statistic.LIFESTEAL, context_of(attacker, null, s)), 0.0)


## [code]1 + Σ MAX_HEALTH[/code] of [param combatant].
func max_health_scale(combatant: Combatant) -> float:
	if combatant == null or not _owners.has(combatant.get_id()):
		return 1.0
	return maxf(1.0 + stat(combatant, PassiveDefinition.Statistic.MAX_HEALTH, context_of(combatant, null, 0)), 0.0)


## [code]1 + Σ REVIVED_HEALTH[/code] of [param reviver] for [param target].
func revived_health_scale(reviver: Combatant, target: Combatant, s: int) -> float:
	if reviver == null or not _owners.has(reviver.get_id()):
		return 1.0
	return maxf(1.0 + stat(reviver, PassiveDefinition.Statistic.REVIVED_HEALTH, context_of(reviver, target, s)), 0.0)


## [code]1 + Σ THREAT[/code] of [param owner] (for when there is a threat table).
func threat_scale(owner: Combatant, s: int) -> float:
	if owner == null or not _owners.has(owner.get_id()):
		return 1.0
	return maxf(1.0 + stat(owner, PassiveDefinition.Statistic.THREAT, context_of(owner, null, s)), 0.0)


## Targets that [param owner]'s areas add (Σ AREA_TARGETS).
func area_targets(owner: Combatant) -> int:
	if owner == null or not _owners.has(owner.get_id()):
		return 0
	return roundi(stat(owner, PassiveDefinition.Statistic.AREA_TARGETS, context_of(owner, null, 0)))


## [code](1 + Σ HEALING_DONE[/code] of the healer[code]) × (1 + Σ HEALING_RECEIVED[/code] of the target[code])[/code].
## Healing oneself counts the healer's own HEALING_DONE and HEALING_RECEIVED, but no condition about an ally.
func healing_scale(healer_id: int, target: Combatant, s: int) -> float:
	var scale: float = 1.0
	var healer: Combatant = _combatants.get(healer_id)
	var on_self: bool = healer != null and healer == target
	if healer != null:
		scale *= 1.0 + stat(healer, PassiveDefinition.Statistic.HEALING_DONE,
				context_of(healer, null if on_self else target, s))
	if target != null and _owners.has(target.get_id()):
		scale *= 1.0 + stat(target, PassiveDefinition.Statistic.HEALING_RECEIVED,
				context_of(target, null if on_self or healer == null else healer, s))
	return maxf(scale, 0.0)


## How long the status [param status] applied by [param source_id] to [param target] lasts, starting from
## [param duration] ticks: what the giver's STATUS_DURATION_GIVEN (a percentage and the seconds it adds flat)
## and the target's CC_TAKEN (a slow or a root) add. Nothing changes when no passive touches it; when one does,
## a pulsing status keeps a whole number of pulses.
func status_duration(source_id: int, target: Combatant, status: StatusTicks, duration: int, s: int) -> int:
	if status == null or duration <= 0 or _owners.is_empty():
		return duration
	var result: float = float(duration)
	var source: Combatant = _combatants.get(source_id)
	if source != null and _owners.has(source_id):
		var context: PassiveContext = context_of(source, null if source == target else target, s)
		context.status_id = status.id
		result *= 1.0 + stat(source, PassiveDefinition.Statistic.STATUS_DURATION_GIVEN, context)
		result += float(status_duration_add(source_id, target, status, s))
	if target != null and _owners.has(target.get_id()) and status.is_movement():
		result *= 1.0 + stat(target, PassiveDefinition.Statistic.CC_TAKEN, context_of(target, source, s))
	var ticks: int = roundi(result)
	if ticks == duration:
		return duration
	if status.has_pulses() and status.pulse_ticks > 0:
		@warning_ignore("integer_division")
		ticks = (ticks / status.pulse_ticks) * status.pulse_ticks
	return maxi(ticks, 1)


## Ticks that the passives of [param source_id] add, flat, to the duration of [param status] on [param target].
func status_duration_add(source_id: int, target: Combatant, status: StatusTicks, s: int) -> int:
	var source: Combatant = _combatants.get(source_id)
	if source == null or status == null or not _owners.has(source_id):
		return 0
	var context: PassiveContext = context_of(source, null if source == target else target, s)
	context.status_id = status.id
	var total: int = 0
	for passive: PassiveTicks in _owners[source_id]:
		if passive.is_stat() and passive.statistic == PassiveDefinition.Statistic.STATUS_DURATION_GIVEN \
				and passive.duration_add_ticks > 0 and _accepts(passive, context) \
				and PassiveRules.matches(passive, context):
			total += passive.duration_add_ticks
	return total


# --- Triggers -----------------------------------------------------------------------------------

## [param event] ([enum PassiveDefinition.Event]) happened to [param owner] at tick [param s], with
## [param subject] when there is one (the attacker it parried, the one it healed, the one it killed...).
## [param source], [param damage_type], [param is_projectile] and [param full_draw] describe the hit for the
## triggers that filter them, and [param event_value] is how many targets a blow hit. A trigger counts as
## fired, and starts its internal cooldown, when its effect was applied (or when there is no status system to
## apply it with). Returns how many triggers fired.
func fire(event: int, owner: Combatant, s: int, subject: Combatant = null,
		source: int = PassiveDefinition.Source.ALL, damage_type: int = 0, is_projectile: bool = false,
		event_value: int = 0, full_draw: bool = false) -> int:
	if owner == null:
		return 0
	var list: Array = _owners.get(owner.get_id(), [])
	if list.is_empty():
		return 0
	var context: PassiveContext = context_of(owner, subject, s)
	context.source = source
	context.damage_type = damage_type
	context.is_projectile = is_projectile
	context.full_draw = full_draw
	context.event_value = event_value
	var ready: Dictionary = _ready[owner.get_id()]
	var fired: int = 0
	for passive: PassiveTicks in list:
		if not passive.is_trigger() or passive.event != event:
			continue
		if event == PassiveDefinition.Event.MULTI_HIT and event_value < passive.event_value:
			continue
		if event == PassiveDefinition.Event.HEALTH_BELOW and not context.owner_health < passive.threshold:
			continue
		if not passive.accepts_source(source, damage_type, is_projectile, full_draw):
			continue
		if not PassiveRules.matches(passive, context):
			continue
		var targets: Array[Combatant] = _effect_targets(passive, owner, subject)
		if targets.is_empty():
			continue
		var key: int = passive.icd_key(subject.get_id() if subject != null else 0)
		if ready.has(key) and s < int(ready[key]):
			stats[&"triggers_on_cooldown"] += 1
			continue
		var applied: bool = not apply_status.is_valid() and not deal_damage.is_valid()
		var damage: bool = passive.effect_kind == PassiveDefinition.EffectKind.DAMAGE
		for target: Combatant in targets:
			if damage:
				if deal_damage.is_valid() and bool(deal_damage.call(target, passive.effect_damage,
						passive.effect_damage_type, owner.get_id(), s)):
					applied = true
			elif apply_status.is_valid() and bool(apply_status.call(target, passive.effect_status_id, owner.get_id(), s,
					passive.effect_duration_ticks, passive.effect_stacks, maxf(passive.effect_magnitude, 0.0))):
				applied = true
		if not applied:
			continue
		ready[key] = s + passive.icd_ticks
		stats[&"triggers"] += 1
		fired += 1
	return fired


## Called once per tick with the hits that were applied (an impact or a block on a living victim; not a parry,
## a miss, a gate or a hit on someone who died earlier in the tick): fires MULTI_HIT for the blows that reached
## enough different targets.
func after_hits(hits: Array[CombatResolver.Hit], s: int) -> void:
	if not _any_multi_hit or hits.is_empty():
		return
	var victims: Dictionary[int, Array] = {}
	for hit: CombatResolver.Hit in hits:
		if hit.attacker == null or hit.victim == null:
			continue
		var attacker_id: int = hit.attacker.get_id()
		if not _owners.has(attacker_id):
			continue
		if not victims.has(attacker_id):
			victims[attacker_id] = []
		var list: Array = victims[attacker_id]
		if not list.has(hit.victim.get_id()):
			list.append(hit.victim.get_id())
	for attacker_id: int in victims:
		var count: int = (victims[attacker_id] as Array).size()
		if count >= 2:
			fire(PassiveDefinition.Event.MULTI_HIT, _combatants.get(attacker_id), s, null,
					PassiveDefinition.Source.ALL, 0, false, count)


## Called every tick for each combatant, after freezing it: remembers whether it has been still long enough
## for SELF_STILL.
func note_motion(combatant: Combatant, s: int) -> void:
	var net_id: int = combatant.get_id()
	if not _owners.has(net_id):
		return
	var position: Vector3 = combatant.frozen.position
	if not _still_anchor.has(net_id):
		_still_anchor[net_id] = position
		_still_since[net_id] = s
		return
	if _still_anchor[net_id].distance_squared_to(position) > STILL_EPSILON_SQ:
		_still_anchor[net_id] = position
		_still_since[net_id] = s


# --- Internals ----------------------------------------------------------------------------------

static func _accepts(passive: PassiveTicks, context: PassiveContext) -> bool:
	if passive.statistic == PassiveDefinition.Statistic.DAMAGE \
			or passive.statistic == PassiveDefinition.Statistic.ARMOR_PENETRATION:
		if not passive.accepts_source(context.source, context.damage_type, context.is_projectile, context.full_draw):
			return false
	if passive.statistic == PassiveDefinition.Statistic.STATUS_DURATION_GIVEN \
			and passive.status_filter_id != 0 and passive.status_filter_id != context.status_id:
		return false
	return true


# What [param passive] adds in [param context]: its value, or what the stacks of its status on the target give.
static func _value_of(passive: PassiveTicks, context: PassiveContext) -> float:
	if passive.stack_status_id == 0:
		return passive.value
	var stacks: int = int(context.target_stacks.get(passive.stack_status_id, 0))
	return minf(float(stacks), float(passive.stack_cap)) * passive.stack_value


static func _health_fraction(combatant: Combatant) -> float:
	if combatant.max_health <= 0:
		return 0.0
	return clampf(float(combatant.health) / float(combatant.max_health), 0.0, 1.0)


# Staggered or stunned (the control of a hit or of a parry), as the Punish node of the sword's tree says.
static func _is_controlled(combatant: Combatant) -> bool:
	var action: int = combatant.frozen.action
	return action == CombatState.Action.STAGGER or action == CombatState.Action.STUN


func _is_still(combatant: Combatant, s: int) -> bool:
	var net_id: int = combatant.get_id()
	if not _still_since.has(net_id):
		return false
	return s - _still_since[net_id] >= STILL_TICKS


# Who receives the effect of [param passive]: its owner, the subject of the event, or the first allies or enemies
# of the subject (or of the owner, without a subject) within its radius, by net_id, up to its maximum.
func _effect_targets(passive: PassiveTicks, owner: Combatant, subject: Combatant) -> Array[Combatant]:
	var targets: Array[Combatant] = []
	match passive.effect_target:
		PassiveDefinition.EffectTarget.SELF:
			targets.append(owner)
			return targets
		PassiveDefinition.EffectTarget.TARGET:
			if subject != null:
				targets.append(subject)
			return targets
	if not combatants_of.is_valid():
		return targets
	var center: Combatant = subject if subject != null else owner
	var origin: Vector3 = center.frozen.position
	var allies: bool = passive.effect_target == PassiveDefinition.EffectTarget.ALLIES_IN_RADIUS
	var radius_sq: float = passive.radius_m * passive.radius_m
	var all: Array = combatants_of.call()
	for other: Combatant in all:
		if other == null or other == owner or not other.is_alive():
			continue
		if (other.get_realm() == owner.get_realm()) != allies:
			continue
		if other.frozen.position.distance_squared_to(origin) > radius_sq:
			continue
		targets.append(other)
		if targets.size() >= passive.max_targets:
			break
	return targets


static func _has_event(list: Array[PassiveTicks], event: int) -> bool:
	for passive: PassiveTicks in list:
		if passive.is_trigger() and passive.event == event:
			return true
	return false


func _still_has_multi_hit() -> bool:
	for list: Array in _owners.values():
		if _has_event(list, PassiveDefinition.Event.MULTI_HIT):
			return true
	return false
