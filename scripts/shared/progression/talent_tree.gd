class_name TalentTree
extends Resource
## The talent tree of a weapon family (PRG-19, docs/advancement.md section 7.1): two branches of six rows,
## 15 nodes each (2 + 3 + 3 + 3 + 3 + 1), 30 in all. The order of [member nodes] is frozen: the position of a
## node in it is its bit in the 30-bit mask that travels in BUILD_REQUEST and BUILD_STATE.

## Weapon family it belongs to ([member WeaponDefinition.family]).
@export var family: StringName
## The two branches, as English msgids ("Bulwark", "Steel").
@export var branch_names: PackedStringArray = PackedStringArray()
## The 30 nodes, in wire order.
@export var nodes: Array[TalentNode] = []


## The node named [param node_id], or null.
func node(node_id: StringName) -> TalentNode:
	for candidate: TalentNode in nodes:
		if candidate != null and candidate.id == node_id:
			return candidate
	return null


## Position of the node named [param node_id] in [member nodes] (its bit), or -1.
func index_of(node_id: StringName) -> int:
	for i: int in nodes.size():
		if nodes[i] != null and nodes[i].id == node_id:
			return i
	return -1


## Mask with the bits of [param node_ids] (the names that are not in the tree are ignored).
func mask_of(node_ids: Array) -> int:
	var mask: int = 0
	for node_id: Variant in node_ids:
		var index: int = index_of(node_id as StringName)
		if index >= 0:
			mask |= 1 << index
	return mask


## Names of the nodes of [param mask], in wire order.
func names_of(mask: int) -> Array[StringName]:
	var names: Array[StringName] = []
	for i: int in nodes.size():
		if (mask & (1 << i)) != 0 and nodes[i] != null:
			names.append(nodes[i].id)
	return names
