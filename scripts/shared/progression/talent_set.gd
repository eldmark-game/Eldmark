class_name TalentSet
extends RefCounted
## What the nodes of a talent mask give, with the ids of the catalogs (PRG-19): the passives, the modifiers
## (each under the id of the ability or attack it improves), the abilities it opens and the variants it puts on
## the bar in place of their base. Built by [method TalentCatalog.build_set]; the server applies it.

## Family of the tree and the mask it was built from.
var family: StringName = &""
var mask: int = 0
## Names of the nodes, in wire order (what the record and the platform keep).
var node_ids: Array[StringName] = []
## Ids in the [PassiveCatalog].
var passive_ids: PackedInt32Array = PackedInt32Array()
## Ability id -> its [ActionModifier]s; attack id -> its [ActionModifier]s.
var ability_modifiers: Dictionary[int, Array] = {}
var attack_modifiers: Dictionary[int, Array] = {}
## Ids of the abilities the A nodes open.
var unlocked_ability_ids: PackedInt32Array = PackedInt32Array()
## Ids of the variants the V nodes put on the bar, and of the abilities they replace.
var variant_ids: PackedInt32Array = PackedInt32Array()
var variant_base_ids: PackedInt32Array = PackedInt32Array()


func has_modifiers() -> bool:
	return not ability_modifiers.is_empty() or not attack_modifiers.is_empty()


## The modifiers of ability [param ability_id] (empty when it has none).
func modifiers_of_ability(ability_id: int) -> Array:
	return ability_modifiers.get(ability_id, [])


## The modifiers of attack [param attack_id] (empty when it has none).
func modifiers_of_attack(attack_id: int) -> Array:
	return attack_modifiers.get(attack_id, [])
