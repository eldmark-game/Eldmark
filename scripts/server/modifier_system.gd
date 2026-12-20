class_name ModifierSystem
extends RefCounted
## The talent modifiers ([ActionModifier]) that [CombatDirector] applies to each combatant (PRG-19,
## docs/advancement.md §7.1). Server only: no clock. The director owns one and asks it by the id of the
## ability or the attack of each hit, so a combatant without talents never touches the modifier path.
## [br][br]
## The modifiers are grouped in the [TalentSet]s built by [TalentCatalog.build_set] for each family's
## mask. Not every field of an [ActionModifier] has a consumer yet: [member ActionModifier.radius_add_m]
## (no ability has a radius), [member ActionModifier.taunt_add_s] (threat is not simulated yet) and
## [member ActionModifier.hyper_armor_in_recovery] (no ability has a recovery phase) are kept in the sets
## and ignored by the director for now.

## net_id → Array of [TalentSet] (one per family with talents).
var _sets: Dictionary[int, Array] = {}


## Replaces the talent sets of [param combatant] with [param sets]; an empty list (or a null combatant)
## clears them.
func set_sets(combatant: Combatant, sets: Array) -> void:
	if combatant == null:
		return
	var net_id: int = combatant.get_id()
	if sets.is_empty():
		_sets.erase(net_id)
		return
	var copy: Array = []
	for value: Variant in sets:
		if value is TalentSet:
			copy.append(value)
	if copy.is_empty():
		_sets.erase(net_id)
	else:
		_sets[net_id] = copy


## Forgets the talent sets of [param net_id] (on removal and on death/despawn of the body).
func clear(net_id: int) -> void:
	_sets.erase(net_id)


## Forgets every talent set (on clearing the zone).
func clear_all() -> void:
	_sets.clear()


## true if [param net_id] has any talent set (and so the director has to look at modifiers).
func has(net_id: int) -> bool:
	return _sets.has(net_id)


## The [TalentSet]s of [param combatant] (empty when it has no talents).
func sets_of(combatant: Combatant) -> Array:
	if combatant == null:
		return []
	return _sets.get(combatant.get_id(), [])


## The [ActionModifier]s of ability [param ability_id] for [param combatant], in the order of its talent
## sets and of the tree nodes (empty when it has none).
func of_ability(combatant: Combatant, ability_id: int) -> Array:
	if combatant == null or ability_id <= 0:
		return []
	var sets: Array = _sets.get(combatant.get_id(), [])
	if sets.is_empty():
		return []
	var result: Array = []
	for set_value: Variant in sets:
		var set: TalentSet = set_value
		for modifier: Variant in set.modifiers_of_ability(ability_id):
			if modifier is ActionModifier:
				result.append(modifier)
	return result


## The [ActionModifier]s of attack [param attack_id] for [param combatant], in the order of its talent
## sets and of the tree nodes (empty when it has none).
func of_attack(combatant: Combatant, attack_id: int) -> Array:
	if combatant == null or attack_id <= 0:
		return []
	var sets: Array = _sets.get(combatant.get_id(), [])
	if sets.is_empty():
		return []
	var result: Array = []
	for set_value: Variant in sets:
		var set: TalentSet = set_value
		for modifier: Variant in set.modifiers_of_attack(attack_id):
			if modifier is ActionModifier:
				result.append(modifier)
	return result
