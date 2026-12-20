class_name PassiveCatalog
extends RefCounted
## The closed set of passives (CMB-55, docs/advancement.md section 7.3): the [PassiveDefinition] resources of
## data/progression/passives, converted to [PassiveTicks] and validated by [PassiveRules]. Ids are assigned by
## name in alphabetical order, starting at 1. Nothing here travels over the network or enters the prediction
## fingerprint: passives only change server values.

const DIRECTORY: String = "res://data/progression/passives"

static var _loaded: bool = false
static var _passives: Array[PassiveTicks] = []
static var _ids: Dictionary[StringName, int] = {}
static var _errors: PackedStringArray = PackedStringArray()


## Every passive of the closed set, by id.
static func passives() -> Array[PassiveTicks]:
	_load()
	return _passives


## The passive with [param id] (1..n), or null.
static func passive(id: int) -> PassiveTicks:
	_load()
	if id < 1 or id > _passives.size():
		return null
	return _passives[id - 1]


## Id of the passive named [param passive_name], or 0 if it is not in the closed set.
static func passive_id(passive_name: StringName) -> int:
	_load()
	return _ids.get(passive_name, 0)


## What the catalog found wrong with the data (empty when every passive is valid).
static func errors() -> PackedStringArray:
	_load()
	return _errors


## Forgets the loaded data so that the next query reads the folder again.
static func reload() -> void:
	_loaded = false
	_load()


## Reads every [code].tres[/code] of [param directory] and its subfolders and builds the set (see
## [method build_from_definitions]). A file that cannot be loaded counts as an error.
static func build_from_directory(directory: String = DIRECTORY) -> Dictionary:
	var definitions: Array[PassiveDefinition] = []
	var load_errors := PackedStringArray()
	for path: String in _list_resources(directory):
		var resource: Resource = ResourceLoader.load(path)
		if resource == null:
			load_errors.append("no se pudo cargar %s" % path)
		elif resource is PassiveDefinition:
			definitions.append(resource as PassiveDefinition)
	var built: Dictionary = build_from_definitions(definitions)
	if not load_errors.is_empty():
		var all_errors := PackedStringArray(load_errors)
		all_errors.append_array(built["errors"])
		built["errors"] = all_errors
	return built


## Converts and validates [param definitions] (the same object never counts twice, a repeated name is an
## error). Returns a dictionary with the passives by id ([code]passives[/code]), the ids by name
## ([code]ids[/code]) and the errors ([code]errors[/code]).
static func build_from_definitions(definitions: Array[PassiveDefinition]) -> Dictionary:
	var errors := PackedStringArray()
	var by_name: Dictionary[StringName, PassiveDefinition] = {}
	var names: Array[StringName] = []
	for definition: PassiveDefinition in definitions:
		if definition == null:
			errors.append("pasiva nula")
			continue
		if definition.id.is_empty():
			errors.append("pasiva sin id")
			continue
		if by_name.has(definition.id):
			errors.append("pasiva %s repetida" % definition.id)
			continue
		by_name[definition.id] = definition
		names.append(definition.id)
	# By String: the order of StringNames depends on when each one was interned.
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var ticks: Array[PassiveTicks] = []
	var ids: Dictionary[StringName, int] = {}
	for passive_name: StringName in names:
		var definition: PassiveDefinition = by_name[passive_name]
		errors.append_array(PassiveRules.errors_of(definition))
		var converted: PassiveTicks = _convert(definition, ticks.size() + 1)
		ticks.append(converted)
		ids[passive_name] = converted.id
	return {"passives": ticks, "ids": ids, "errors": errors}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var built: Dictionary = build_from_directory()
	_passives = built["passives"]
	_ids = built["ids"]
	_errors = built["errors"]
	for error: String in _errors:
		push_error("PassiveCatalog: " + error)


static func _convert(definition: PassiveDefinition, id: int) -> PassiveTicks:
	var ticks := PassiveTicks.new()
	ticks.id = id
	ticks.name = definition.id
	ticks.kind = definition.kind
	ticks.family = definition.family
	ticks.weapon_tag = definition.weapon_tag
	ticks.statistic = definition.statistic
	ticks.value = definition.value
	ticks.source = definition.source
	ticks.damage_type_mask = definition.damage_type_mask
	ticks.projectile_only = definition.projectile_only
	ticks.full_draw_only = definition.full_draw_only
	ticks.status_filter_id = CombatCatalog.status_id(definition.status_filter)
	ticks.duration_add_ticks = CombatCatalog.seconds_to_ticks(definition.duration_add_s) \
			if definition.duration_add_s > 0.0 else 0
	ticks.stack_status_id = CombatCatalog.status_id(definition.stack_status)
	ticks.stack_value = definition.stack_value
	ticks.stack_cap = definition.stack_cap
	ticks.condition = definition.condition
	ticks.threshold = definition.threshold
	ticks.status_id = CombatCatalog.status_id(definition.status)
	ticks.event = definition.event
	ticks.event_value = definition.event_value
	ticks.icd_ticks = CombatCatalog.seconds_to_ticks(definition.icd_s)
	ticks.icd_per_target = definition.icd_per_target
	ticks.effect_status_id = CombatCatalog.status_id(definition.effect)
	ticks.effect_kind = definition.effect_kind
	ticks.effect_damage = definition.effect_damage
	ticks.effect_damage_type = definition.effect_damage_type
	ticks.effect_target = definition.effect_target
	ticks.effect_magnitude = definition.effect_magnitude
	ticks.effect_duration_ticks = CombatCatalog.seconds_to_ticks(definition.effect_duration_s) \
			if definition.effect_duration_s >= 0.0 else 0
	ticks.effect_stacks = definition.effect_stacks
	ticks.radius_m = definition.radius_m
	ticks.max_targets = definition.max_targets
	ticks.capstone = definition.capstone
	return ticks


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
