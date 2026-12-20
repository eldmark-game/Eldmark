class_name TalentRules
extends RefCounted
## Rules of the talent trees (PRG-19, docs/advancement.md section 7.1): the shape of a tree, when a node can be
## taken and what a set of nodes gives. Shared: no clock and no randomness. The messages of
## [method errors_of_mask] follow the catalog's style (Spanish, for the server log; never shown to a player).

## Branches, rows, nodes per branch and nodes per tree.
const BRANCHES: int = 2
const TIERS: int = 6
const NODES_PER_BRANCH: int = 15
const NODES: int = 30
## Nodes of each row (2 + 3 + 3 + 3 + 3 + 1 = 15).
const NODES_PER_TIER: Array = [2, 3, 3, 3, 3, 1]
## Points in the branch that open each row, and the character level that opens it.
const TIER_POINTS: Array = [0, 2, 4, 6, 8, 10]
const TIER_LEVELS: Array = [1, 1, 8, 14, 20, 25]
## The most points a tree can hold: one per mastery level of the family.
const MAX_POINTS: int = 20
## What resetting a tree costs in gold per character level and per mastery level, and when it is free.
const RESET_COST_PER_LEVEL: int = 4
const RESET_COST_PER_MASTERY: int = 10
const FREE_RESET_MASTERY: int = 5
const FREE_RESET_LEVEL: int = 15


## Points in a branch that open row [param tier] (0 to 5) and the level it asks for.
static func tier_points(tier: int) -> int:
	return int(TIER_POINTS[clampi(tier, 0, TIERS - 1)])


static func tier_level(tier: int) -> int:
	return int(TIER_LEVELS[clampi(tier, 0, TIERS - 1)])


## Number of nodes in [param mask].
static func count(mask: int) -> int:
	var total: int = 0
	for i: int in NODES:
		if (mask & (1 << i)) != 0:
			total += 1
	return total


## Points that [param mask] has in [param branch] of [param tree].
static func branch_points(tree: TalentTree, mask: int, branch: int) -> int:
	var total: int = 0
	for i: int in tree.nodes.size():
		if (mask & (1 << i)) != 0 and tree.nodes[i] != null and tree.nodes[i].branch == branch:
			total += 1
	return total


## Points that [param mask] has in [param branch] in the rows under [param tier]: the ones that open it.
static func branch_points_below(tree: TalentTree, mask: int, branch: int, tier: int) -> int:
	var total: int = 0
	for i: int in tree.nodes.size():
		var node: TalentNode = tree.nodes[i]
		if (mask & (1 << i)) != 0 and node != null and node.branch == branch and node.tier < tier:
			total += 1
	return total


## The nodes of [param mask], in wire order.
static func nodes_of(tree: TalentTree, mask: int) -> Array[TalentNode]:
	var result: Array[TalentNode] = []
	for i: int in tree.nodes.size():
		if (mask & (1 << i)) != 0 and tree.nodes[i] != null:
			result.append(tree.nodes[i])
	return result


## What is wrong with [param mask] in [param tree] for a character with [param points] points (its mastery
## level in the family) and level [param level]; empty when it can be held. Every node's row must be open (the
## points its branch has in the rows under it, and the level) and its requirement in; there are no more nodes
## than points and no more than one capstone. Bits past the tree's nodes count as an error.
static func errors_of_mask(tree: TalentTree, mask: int, points: int, level: int) -> PackedStringArray:
	var errors := PackedStringArray()
	if tree == null:
		errors.append("árbol de talentos nulo")
		return errors
	var nodes: Array[TalentNode] = tree.nodes
	if (mask >> nodes.size()) != 0:
		errors.append("máscara de talentos con nodos que no existen")
	var taken: int = count(mask & ((1 << nodes.size()) - 1))
	if taken > points:
		errors.append("la máscara de talentos gasta %d puntos y hay %d" % [taken, points])
	var capstones: int = 0
	var in_mask: Dictionary[StringName, bool] = {}
	for i: int in nodes.size():
		if (mask & (1 << i)) != 0 and nodes[i] != null:
			in_mask[nodes[i].id] = true
	for i: int in nodes.size():
		if (mask & (1 << i)) == 0 or nodes[i] == null:
			continue
		var node: TalentNode = nodes[i]
		var label: String = "nodo %s" % node.id
		if node.tier < 0 or node.tier >= TIERS or node.branch < 0 or node.branch >= BRANCHES:
			errors.append("%s: fila o rama fuera de rango" % label)
			continue
		if branch_points_below(tree, mask, node.branch, node.tier) < tier_points(node.tier):
			errors.append("%s: la fila %d pide %d puntos en la rama" % [label, node.tier, tier_points(node.tier)])
		if level < tier_level(node.tier):
			errors.append("%s: la fila %d pide nivel %d" % [label, node.tier, tier_level(node.tier)])
		if not node.requires.is_empty() and not in_mask.has(node.requires):
			errors.append("%s: pide el nodo %s" % [label, node.requires])
		if node.capstone:
			capstones += 1
	if capstones > 1:
		errors.append("dos capstone en la misma máscara de talentos")
	return errors


## true if [param mask] can be held (see [method errors_of_mask]).
static func is_valid_mask(tree: TalentTree, mask: int, points: int, level: int) -> bool:
	return errors_of_mask(tree, mask, points, level).is_empty()


## true if [param next] keeps every node of [param current] (talents are changed by adding nodes; taking one
## away is a reset).
static func only_adds(current: int, next: int) -> bool:
	return (current & ~next) == 0


## Gold that resetting the tree costs at character level [param level] with [param mastery] in the family;
## 0 when it is free (mastery under 5 or level under 15).
static func reset_cost(level: int, mastery: int) -> int:
	if mastery < FREE_RESET_MASTERY or level < FREE_RESET_LEVEL:
		return 0
	return RESET_COST_PER_LEVEL * maxi(level, 0) + RESET_COST_PER_MASTERY * maxi(mastery, 0)


## The passives of the nodes of [param mask].
static func passives_of(tree: TalentTree, mask: int) -> Array[PassiveDefinition]:
	var result: Array[PassiveDefinition] = []
	for node: TalentNode in nodes_of(tree, mask):
		for passive: PassiveDefinition in node.passives:
			if passive != null:
				result.append(passive)
	return result


## The modifiers of the nodes of [param mask].
static func modifiers_of(tree: TalentTree, mask: int) -> Array[ActionModifier]:
	var result: Array[ActionModifier] = []
	for node: TalentNode in nodes_of(tree, mask):
		for modifier: ActionModifier in node.modifiers:
			if modifier != null:
				result.append(modifier)
	return result


## The abilities that the A nodes of [param mask] open.
static func unlocked_abilities(tree: TalentTree, mask: int) -> Array[AbilityDefinition]:
	var result: Array[AbilityDefinition] = []
	for node: TalentNode in nodes_of(tree, mask):
		if node.unlock_ability != null:
			result.append(node.unlock_ability)
	return result


## The catalog variants that the V nodes of [param mask] put on the bar in place of their base.
static func variants_of(tree: TalentTree, mask: int) -> Array[AbilityDefinition]:
	var result: Array[AbilityDefinition] = []
	for node: TalentNode in nodes_of(tree, mask):
		if node.variant != null:
			result.append(node.variant)
	return result
