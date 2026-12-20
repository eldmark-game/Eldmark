class_name TalentCatalog
extends RefCounted
## The talent trees (PRG-19, docs/advancement.md section 7.1): the [TalentTree] resources of
## data/progression/talents, one per weapon family, validated here. Nothing in a tree is predicted: talents only
## change server values.

const DIRECTORY: String = "res://data/progression/talents"

static var _loaded: bool = false
static var _trees: Dictionary[StringName, TalentTree] = {}
static var _errors: PackedStringArray = PackedStringArray()


## Every tree by family.
static func trees() -> Dictionary[StringName, TalentTree]:
	_load()
	return _trees


## The tree of [param family], or null when it has none.
static func tree(family: StringName) -> TalentTree:
	_load()
	return _trees.get(family)


## What the catalog found wrong with the data (empty when every tree is valid).
static func errors() -> PackedStringArray:
	_load()
	return _errors


## Forgets the loaded data so that the next query reads the folder again.
static func reload() -> void:
	_loaded = false
	_load()


## Reads every [code].tres[/code] of [param directory] and its subfolders and validates the trees (see
## [method build_from_trees]). A file that cannot be loaded counts as an error.
static func build_from_directory(directory: String = DIRECTORY) -> Dictionary:
	var list: Array[TalentTree] = []
	var load_errors := PackedStringArray()
	for path: String in _list_resources(directory):
		var resource: Resource = ResourceLoader.load(path)
		if resource == null:
			load_errors.append("no se pudo cargar %s" % path)
		elif resource is TalentTree:
			list.append(resource as TalentTree)
		else:
			load_errors.append("%s no es un TalentTree" % path)
	var built: Dictionary = build_from_trees(list)
	if not load_errors.is_empty():
		var all_errors := PackedStringArray(load_errors)
		all_errors.append_array(built["errors"])
		built["errors"] = all_errors
	return built


## Validates [param list] (a repeated family is an error). Returns a dictionary with the trees by family
## ([code]trees[/code]) and the errors ([code]errors[/code]).
static func build_from_trees(list: Array[TalentTree]) -> Dictionary:
	var errors := PackedStringArray()
	var trees: Dictionary[StringName, TalentTree] = {}
	for tree: TalentTree in list:
		if tree == null:
			errors.append("árbol de talentos nulo")
			continue
		errors.append_array(errors_of_tree(tree))
		if tree.family.is_empty():
			continue
		if trees.has(tree.family):
			errors.append("árbol de talentos repetido: %s" % tree.family)
			continue
		trees[tree.family] = tree
	return {"trees": trees, "errors": errors}


## What is wrong with [param tree] (shape, ids, types, requirements and that what it names exists); empty when
## it is a valid tree.
static func errors_of_tree(tree: TalentTree) -> PackedStringArray:
	var errors := PackedStringArray()
	var label: String = "árbol %s" % tree.family
	if tree.family.is_empty():
		errors.append("árbol de talentos sin familia")
	if not CombatCatalog.families().has(tree.family):
		errors.append("%s: la familia de arma no existe" % label)
	if tree.branch_names.size() != TalentRules.BRANCHES:
		errors.append("%s: %d ramas (son %d)" % [label, tree.branch_names.size(), TalentRules.BRANCHES])
	if tree.nodes.size() != TalentRules.NODES:
		errors.append("%s: %d nodos (son %d)" % [label, tree.nodes.size(), TalentRules.NODES])
	var pattern: RegEx = RegEx.create_from_string("^[a-z0-9_]{3,40}$")
	var seen: Dictionary[StringName, bool] = {}
	var per_branch_tier: Dictionary[String, int] = {}
	for node: TalentNode in tree.nodes:
		if node == null:
			errors.append("%s: un nodo es nulo" % label)
			continue
		var node_label: String = "%s: nodo %s" % [label, node.id]
		if node.id.is_empty() or pattern == null or pattern.search(String(node.id)) == null:
			errors.append("%s: el id no cumple ^[a-z0-9_]{3,40}$" % node_label)
		elif seen.has(node.id):
			errors.append("%s: id repetido" % node_label)
		seen[node.id] = true
		if node.branch < 0 or node.branch >= TalentRules.BRANCHES or node.tier < 0 or node.tier >= TalentRules.TIERS:
			errors.append("%s: rama o fila fuera de rango" % node_label)
			continue
		if node.column < 0 or node.column > 2:
			errors.append("%s: columna fuera de rango (0-2)" % node_label)
		var key: String = "%d:%d" % [node.branch, node.tier]
		per_branch_tier[key] = int(per_branch_tier.get(key, 0)) + 1
		if node.content_count() != 1:
			errors.append("%s: un nodo es de un solo tipo (A, V, M o P)" % node_label)
		if node.display_name.is_empty() or node.description.is_empty():
			errors.append("%s: faltan display_name o description" % node_label)
		if node.capstone != (node.tier == TalentRules.TIERS - 1):
			errors.append("%s: solo el capstone de la fila %d lo es" % [node_label, TalentRules.TIERS - 1])
		_check_node_content(tree, node, node_label, errors)
	for branch: int in TalentRules.BRANCHES:
		for tier: int in TalentRules.TIERS:
			var count: int = int(per_branch_tier.get("%d:%d" % [branch, tier], 0))
			if count != int(TalentRules.NODES_PER_TIER[tier]):
				errors.append("%s: la rama %d tiene %d nodos en la fila %d (son %d)" % [
					label, branch, count, tier, TalentRules.NODES_PER_TIER[tier]])
	for node: TalentNode in tree.nodes:
		if node == null or node.requires.is_empty():
			continue
		var required: TalentNode = tree.node(node.requires)
		if required == null:
			errors.append("%s: nodo %s: requiere %s, que no está en el árbol" % [label, node.id, node.requires])
		elif required.branch != node.branch or required.tier > node.tier:
			errors.append("%s: nodo %s: lo que requiere es de su rama y de una fila no posterior" % [label, node.id])
	return errors


## What the nodes of [param mask] in [param tree] give, with the ids of the catalogs.
static func build_set(tree: TalentTree, mask: int) -> TalentSet:
	var set := TalentSet.new()
	if tree == null:
		return set
	set.family = tree.family
	set.mask = mask
	set.node_ids = tree.names_of(mask)
	for passive: PassiveDefinition in TalentRules.passives_of(tree, mask):
		var passive_id: int = PassiveCatalog.passive_id(passive.id)
		if passive_id > 0 and not set.passive_ids.has(passive_id):
			set.passive_ids.append(passive_id)
	for modifier: ActionModifier in TalentRules.modifiers_of(tree, mask):
		if modifier.ability != null:
			var ability_id: int = CombatCatalog.ability_id(modifier.ability.id)
			if ability_id > 0:
				_append_modifier(set.ability_modifiers, ability_id, modifier)
		elif modifier.attack != null:
			var attack_id: int = CombatCatalog.attack_id(modifier.attack.id)
			if attack_id > 0:
				_append_modifier(set.attack_modifiers, attack_id, modifier)
	for ability: AbilityDefinition in TalentRules.unlocked_abilities(tree, mask):
		var unlocked: int = CombatCatalog.ability_id(ability.id)
		if unlocked > 0 and not set.unlocked_ability_ids.has(unlocked):
			set.unlocked_ability_ids.append(unlocked)
	for variant: AbilityDefinition in TalentRules.variants_of(tree, mask):
		var variant_id: int = CombatCatalog.ability_id(variant.id)
		var ticks: AbilityTicks = CombatCatalog.ability(variant_id)
		if variant_id > 0 and ticks != null and not set.variant_ids.has(variant_id):
			set.variant_ids.append(variant_id)
			set.variant_base_ids.append(ticks.upgrade_of_id)
	return set


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var built: Dictionary = build_from_directory()
	_trees = built["trees"]
	_errors = built["errors"]
	for error: String in _errors:
		push_error("TalentCatalog: " + error)


static func _check_node_content(tree: TalentTree, node: TalentNode, node_label: String,
		errors: PackedStringArray) -> void:
	var weapon: WeaponTicks = CombatCatalog.family_weapon(tree.family)
	if node.unlock_ability != null:
		if CombatCatalog.pool_index(tree.family, CombatCatalog.ability_id(node.unlock_ability.id)) <= 0:
			errors.append("%s: la habilidad que abre no está en la reserva del arma" % node_label)
		if node.unlock_ability.upgrade_of != null:
			errors.append("%s: lo que abre un nodo A es una habilidad, no una variante" % node_label)
	if node.variant != null:
		var variant_id: int = CombatCatalog.ability_id(node.variant.id)
		if CombatCatalog.pool_index(tree.family, variant_id) <= 0:
			errors.append("%s: la variante no está en la reserva del arma" % node_label)
		elif CombatCatalog.ability(variant_id).upgrade_of_id == 0:
			errors.append("%s: lo que abre un nodo V es una variante del catálogo" % node_label)
	if node.modifiers.size() > 2:
		errors.append("%s: como mucho 2 modificadores" % node_label)
	for modifier: ActionModifier in node.modifiers:
		if modifier == null or (modifier.ability == null) == (modifier.attack == null):
			errors.append("%s: un modificador mejora una habilidad o un ataque, uno de los dos" % node_label)
			continue
		if modifier.is_empty():
			errors.append("%s: un modificador cambia algo" % node_label)
		if modifier.ability != null:
			if CombatCatalog.pool_index(tree.family, CombatCatalog.ability_id(modifier.ability.id)) <= 0:
				errors.append("%s: el modificador mejora una habilidad que no es del arma" % node_label)
		elif weapon == null or not _weapon_has_attack(weapon, CombatCatalog.attack_id(modifier.attack.id)):
			errors.append("%s: el modificador mejora un ataque que no es del arma" % node_label)
		for status: StatusEffectDefinition in [modifier.target_status, modifier.self_status]:
			if status != null and CombatCatalog.status_id(status.id) == 0:
				errors.append("%s: el estado %s del modificador no existe" % [node_label, status.id])
	if node.passives.size() > 2:
		errors.append("%s: como mucho 2 pasivas" % node_label)
	for passive: PassiveDefinition in node.passives:
		if passive == null or PassiveCatalog.passive_id(passive.id) == 0:
			errors.append("%s: una pasiva no está en el conjunto cerrado" % node_label)
			continue
		if passive.statistic == PassiveDefinition.Statistic.MAX_HEALTH:
			errors.append("%s: la pasiva %s da vida máxima (cambiaría con cada Q)" % [node_label, passive.id])
		if not passive.family.is_empty() and passive.family != tree.family:
			errors.append("%s: la pasiva %s es de otra familia" % [node_label, passive.id])
		if passive.capstone != node.capstone:
			errors.append("%s: la pasiva %s y el nodo no coinciden en si son capstone" % [node_label, passive.id])


static func _weapon_has_attack(weapon: WeaponTicks, attack_id: int) -> bool:
	return attack_id > 0 and (weapon.heavy_id == attack_id or weapon.light_ids.has(attack_id))


static func _append_modifier(into: Dictionary[int, Array], id: int, modifier: ActionModifier) -> void:
	if not into.has(id):
		into[id] = []
	(into[id] as Array).append(modifier)


# Paths of every .tres/.res under [param dir_path], subfolders included, in sorted order (folder by folder).
# In exported projects the resources appear as .tres.remap.
static func _list_resources(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var files: PackedStringArray = DirAccess.get_files_at(dir_path)
	files.sort()
	for file_name: String in files:
		var plain: String = file_name.trim_suffix(".remap")
		if (plain.ends_with(".tres") or plain.ends_with(".res")) and not found.has(dir_path.path_join(plain)):
			found.append(dir_path.path_join(plain))
	var folders: PackedStringArray = DirAccess.get_directories_at(dir_path)
	folders.sort()
	for folder: String in folders:
		found.append_array(_list_resources(dir_path.path_join(folder)))
	return found
