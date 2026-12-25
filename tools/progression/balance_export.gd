class_name BalanceExport
extends RefCounted
## CSV export of the structured combat and progression data for balancing (PRG-52, docs/advancement.md §12.2).
## The numeric tables are generated from CSV ([LevelTables]); the structured content stays typed `.tres`, and
## this class writes it as one CSV per kind of resource (weapons, attacks, abilities, statuses, projectiles,
## hit shapes, dodges and passives) plus one with the nodes of the talent trees, so that the figures can be
## reviewed, sorted and commented in a spreadsheet.
## [br][br]
## A cell is the value of an exported property exactly as the game loads it: numbers as they are, enums and
## flags by name, a reference to another resource by its `id` (an embedded one, such as the status
## applications of a hit, as `Class(field=value;…)` with what differs from its defaults) and an array joined
## with `|`. A text with a comma, a quote or a line break is quoted (RFC 4180). Rows are sorted by `id` (by
## file when a class has none) and the columns follow the order of the properties in the class, so the
## output is the same on every run.
## [br][br]
## Tools ([code]tools/progression/export_balance.gd[/code]) and tests ([code]tests/test_balance_export.gd[/code]).

## Folder the tool writes by default.
const OUT_DIR: String = "build/balance"

## Resource classes exported and the name of their file.
const FILES: Dictionary[String, String] = {
	"AbilityDefinition": "abilities.csv",
	"AttackDefinition": "attacks.csv",
	"DodgeDefinition": "dodges.csv",
	"HitShape": "hit_shapes.csv",
	"PassiveDefinition": "passives.csv",
	"ProjectileDefinition": "projectiles.csv",
	"StatusEffectDefinition": "statuses.csv",
	"WeaponDefinition": "weapons.csv",
}

## File with the nodes of the talent trees (one row per node).
const TALENT_NODES_FILE: String = "talent_nodes.csv"

## Folders walked for resources.
const DIRS: Array[String] = [
	"res://data/combat",
	"res://data/progression/passives",
	"res://data/progression/talents",
]

## Properties whose enum is not the property's name in PascalCase.
const ENUM_ALIASES: Dictionary[String, String] = {
	"primary_attribute": "Attribute",
	"secondary_attribute": "Attribute",
}

## Properties whose enum is declared in another class: the script that declares it (the enum is
## [code]DamageType[/code]).
const EXTERNAL_ENUMS: Dictionary[String, String] = {
	"damage_type": "res://scripts/shared/combat/damage_formula.gd",
}

## Decimals at most of a float in a cell.
const FLOAT_DECIMALS: int = 6

## Types written as a list joined with `|`.
const LIST_TYPES: Array = [
	TYPE_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
	TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY,
	TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR4_ARRAY,
	TYPE_PACKED_COLOR_ARRAY,
]


## Every exported file: name to its exact text. Empty on a data error (see [param errors]). What is not
## exported ([method scan] tells which classes were left out) is not an error.
static func build_all(errors: PackedStringArray) -> Dictionary[String, String]:
	var found: Dictionary = scan(errors)
	if not errors.is_empty():
		return {}
	var grouped: Dictionary[String, Array] = found["grouped"]
	var trees: Array = found["trees"]
	var out: Dictionary[String, String] = {}
	for kind: String in FILES:
		var rows: Array = grouped.get(kind, [])
		if rows.is_empty():
			errors.append("no resource of class %s was found" % kind)
			continue
		out[FILES[kind]] = _table(rows)
	if trees.is_empty():
		errors.append("no talent tree was found")
	else:
		out[TALENT_NODES_FILE] = _talent_nodes(trees)
	if not errors.is_empty():
		return {}
	return out


## Walks [constant DIRS]: [code]{grouped: {class: [[path, resource], …]}, trees: [[path, tree], …],
## skipped: {class: count}}[/code]. The classes that are neither in [constant FILES] nor talent trees are
## counted in [code]skipped[/code].
static func scan(errors: PackedStringArray) -> Dictionary:
	var grouped: Dictionary[String, Array] = {}
	var trees: Array = []
	var skipped: Dictionary[String, int] = {}
	for dir: String in DIRS:
		for path: String in list_resources(dir):
			var resource: Resource = load(path) as Resource
			if resource == null:
				errors.append("%s cannot be loaded" % path)
				continue
			var kind: String = kind_of(resource)
			if kind == "TalentTree":
				trees.append([path, resource])
			elif FILES.has(kind):
				if not grouped.has(kind):
					grouped[kind] = []
				(grouped[kind] as Array).append([path, resource])
			else:
				skipped[kind] = int(skipped.get(kind, 0)) + 1
	return {"grouped": grouped, "trees": trees, "skipped": skipped}


## Every [code].tres[/code] file under [param dir] (recursively), sorted by path.
static func list_resources(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	var folders: Array[String] = [dir]
	while not folders.is_empty():
		var current: String = folders.pop_back()
		var access: DirAccess = DirAccess.open(current)
		if access == null:
			continue
		for sub: String in access.get_directories():
			folders.append("%s/%s" % [current, sub])
		for file: String in access.get_files():
			if file.ends_with(".tres"):
				found.append("%s/%s" % [current, file])
	found.sort()
	return found


## Name of the class of [param resource] (its script's global name, or the engine's).
static func kind_of(resource: Resource) -> String:
	var script: Script = resource.get_script() as Script
	return String(script.get_global_name()) if script != null else resource.get_class()


## [param text] as a CSV cell: quoted if it has a comma, a quote or a line break.
static func quote(text: String) -> String:
	if text.contains(",") or text.contains("\"") or text.contains("\n") or text.contains("\r"):
		return "\"%s\"" % text.replace("\"", "\"\"")
	return text


# One CSV for a kind of resource: a `file` column and one column per exported property.
static func _table(rows: Array) -> String:
	rows = _sorted(rows)
	var columns := PackedStringArray(["file"])
	for entry: Array in rows:
		for property: Dictionary in _properties(entry[1]):
			if not columns.has(property["name"]):
				columns.append(property["name"])
	var lines := PackedStringArray([",".join(columns)])
	for entry: Array in rows:
		var resource: Resource = entry[1]
		var by_name: Dictionary = {}
		for property: Dictionary in _properties(resource):
			by_name[property["name"]] = property
		var cells := PackedStringArray()
		for column: String in columns:
			if column == "file":
				cells.append(quote(_file_of(entry[0])))
			elif by_name.has(column):
				cells.append(_cell(resource.get(column), by_name[column], resource))
			else:
				cells.append("")
		lines.append(",".join(cells))
	return "\n".join(lines) + "\n"


# One row per node of every tree, in wire order.
static func _talent_nodes(trees: Array) -> String:
	trees = _sorted(trees)
	var columns := PackedStringArray(["tree", "index", "id", "branch", "tier", "column", "requires",
			"type", "display_name", "description", "unlock_ability", "variant", "modifiers", "passives",
			"capstone"])
	var lines := PackedStringArray([",".join(columns)])
	for entry: Array in trees:
		var tree: TalentTree = entry[1] as TalentTree
		if tree == null:
			continue
		for index: int in tree.nodes.size():
			var node: TalentNode = tree.nodes[index]
			if node == null:
				continue
			var cells := PackedStringArray([
				quote(String(tree.family)), str(index), quote(String(node.id)), str(node.branch),
				str(node.tier), str(node.column), quote(String(node.requires)), node.type_letter(),
				quote(node.display_name), quote(node.description), _resource_text(node.unlock_ability),
				_resource_text(node.variant), _array_text(node.modifiers), _array_text(node.passives),
				"true" if node.capstone else "false",
			])
			lines.append(",".join(cells))
	return "\n".join(lines) + "\n"


# [path, resource] pairs by id (by path when the class has none).
static func _sorted(rows: Array) -> Array:
	var sorted: Array = rows.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool:
		var id_a: String = _id_of(a[1])
		var id_b: String = _id_of(b[1])
		if id_a != id_b:
			return id_a < id_b
		return String(a[0]) < String(b[0]))
	return sorted


static func _id_of(resource: Resource) -> String:
	var value: Variant = resource.get("id") if _has_property(resource, "id") else null
	return String(value) if value is StringName or value is String else ""


static func _file_of(path: String) -> String:
	return String(path).trim_prefix("res://data/")


static func _has_property(resource: Resource, property_name: String) -> bool:
	for property: Dictionary in resource.get_property_list():
		if property["name"] == property_name:
			return true
	return false


# The exported properties of [param resource], in the order of its class.
static func _properties(resource: Resource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for property: Dictionary in resource.get_property_list():
		var usage: int = int(property["usage"])
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		found.append(property)
	return found


# The cell of an exported property ([param property] is its entry of the property list).
static func _cell(value: Variant, property: Dictionary, owner: Resource = null) -> String:
	var text: String
	match typeof(value):
		TYPE_NIL:
			text = ""
		TYPE_BOOL:
			text = "true" if value else "false"
		TYPE_INT:
			text = _int_text(int(value), int(property["hint"]), String(property["hint_string"]),
					_enum_names(owner, String(property["name"])) if owner != null else {})
		TYPE_FLOAT:
			text = String.num(float(value), FLOAT_DECIMALS)
		TYPE_STRING, TYPE_STRING_NAME:
			text = String(value)
		TYPE_VECTOR2:
			text = _numbers([value.x, value.y])
		TYPE_VECTOR3:
			text = _numbers([value.x, value.y, value.z])
		TYPE_VECTOR4:
			text = _numbers([value.x, value.y, value.z, value.w])
		TYPE_COLOR:
			text = _numbers([value.r, value.g, value.b, value.a])
		TYPE_OBJECT:
			text = _resource_text(value)
		_:
			text = _array_text(value) if LIST_TYPES.has(typeof(value)) else str(value)
	return quote(text)


# An int: the names of its flags, the name of its enum or the number.
static func _int_text(value: int, hint: int, hint_string: String, enum_names: Dictionary) -> String:
	if hint == PROPERTY_HINT_FLAGS:
		var names := PackedStringArray()
		for part: String in hint_string.split(","):
			var pieces: PackedStringArray = part.split(":")
			if pieces.size() == 2 and pieces[1].is_valid_int() and (value & int(pieces[1])) != 0:
				names.append(pieces[0])
		return "|".join(names)
	for enum_key: String in enum_names:
		if int(enum_names[enum_key]) == value:
			return enum_key
	return str(value)


# name to value of the enum of [param property_name] in the class of [param resource] (empty if it has none).
static func _enum_names(resource: Resource, property_name: String) -> Dictionary:
	var script: Script = resource.get_script() as Script
	if script == null:
		return {}
	if EXTERNAL_ENUMS.has(property_name):
		var external: Script = load(EXTERNAL_ENUMS[property_name]) as Script
		return _enum_constants(external, "DamageType") if external != null else {}
	return _enum_constants(script, ENUM_ALIASES.get(property_name, _pascal(property_name)))


static func _enum_constants(script: Script, enum_name: String) -> Dictionary:
	var found: Dictionary = {}
	var constants: Dictionary = script.get_script_constant_map()
	if not constants.has(enum_name) or not (constants[enum_name] is Dictionary):
		return found
	var values: Dictionary = constants[enum_name]
	for key: String in values:
		if values[key] is int:
			found[key] = values[key]
	return found


static func _pascal(snake: String) -> String:
	var text: String = ""
	for part: String in snake.split("_", false):
		text += part.substr(0, 1).to_upper() + part.substr(1)
	return text


# A reference to another resource: its id, its path or, if it is embedded in its parent (its path is then
# `file::id`), what differs from its defaults as `Class(field=value;…)`.
static func _resource_text(value: Variant) -> String:
	var resource: Resource = value as Resource
	if resource == null:
		return ""
	if resource is Curve:
		return "curve:%d" % (resource as Curve).get_point_count()
	var id: String = _id_of(resource)
	if not id.is_empty():
		return id
	if not resource.resource_path.is_empty() and not resource.resource_path.contains("::"):
		return resource.resource_path
	var script: Script = resource.get_script() as Script
	var defaults: Resource = script.new() as Resource if script != null else null
	var parts := PackedStringArray()
	for property: Dictionary in _properties(resource):
		var current: Variant = resource.get(property["name"])
		if defaults != null and typeof(current) == typeof(defaults.get(property["name"])) \
				and current == defaults.get(property["name"]):
			continue
		parts.append("%s=%s" % [property["name"], _cell(current, property, resource)])
	return "%s(%s)" % [kind_of(resource), ";".join(parts)]


static func _array_text(value: Variant) -> String:
	var parts := PackedStringArray()
	var plain: Dictionary = {"hint": PROPERTY_HINT_NONE, "hint_string": ""}
	for item: Variant in value:
		parts.append(_cell(item, plain))
	return "|".join(parts)


static func _numbers(values: Array) -> String:
	var parts := PackedStringArray()
	for value: float in values:
		parts.append(String.num(value, FLOAT_DECIMALS))
	return ";".join(parts)
