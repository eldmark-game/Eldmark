extends TestCase
## The CSV export of the structured data for balancing (PRG-52, docs/advancement.md §12.2): one file per kind
## of resource and one with the nodes of the talent trees ([BalanceExport]). It checks that every resource of
## the data folders is a row, that the cells are the values the game loads (numbers, enums and flags by name,
## references by id, embedded ones by what differs from their defaults), that a text with a comma or a quote
## survives the round trip and that the output is the same on every run.


func test_every_kind_of_data_has_a_file() -> void:
	var errors := PackedStringArray()
	var files: Dictionary[String, String] = BalanceExport.build_all(errors)
	assert_eq(errors, PackedStringArray(), "no data error")
	var expected := PackedStringArray()
	for kind: String in BalanceExport.FILES:
		expected.append(BalanceExport.FILES[kind])
	expected.append(BalanceExport.TALENT_NODES_FILE)
	expected.sort()
	var found := PackedStringArray(files.keys())
	found.sort()
	assert_eq(found, expected, "one file per kind of data and the nodes of the trees")
	for file_name: String in files:
		var text: String = files[file_name]
		assert_true(text.ends_with("\n"), "%s ends with a line break" % file_name)
		assert_true(text.get_slice_count("\n") > 2, "%s has a header and rows" % file_name)


## Counted with its own walk of the folders: one row per resource and per node, none repeated.
func test_every_resource_of_the_data_folders_is_a_row() -> void:
	var errors := PackedStringArray()
	var files: Dictionary[String, String] = BalanceExport.build_all(errors)
	assert_eq(errors, PackedStringArray(), "no data error")
	var counted: Dictionary[String, int] = {}
	var nodes: int = 0
	for dir: String in BalanceExport.DIRS:
		for path: String in _tres_files(dir):
			var resource: Resource = load(path) as Resource
			var kind: String = BalanceExport.kind_of(resource)
			if kind == "TalentTree":
				nodes += (resource as TalentTree).nodes.size()
			elif BalanceExport.FILES.has(kind):
				counted[kind] = int(counted.get(kind, 0)) + 1
	for kind: String in BalanceExport.FILES:
		var file_name: String = BalanceExport.FILES[kind]
		var rows: Array[PackedStringArray] = _parse(files[file_name])
		assert_eq(rows.size() - 1, int(counted.get(kind, 0)), "%s: one row per resource" % file_name)
		var seen: Dictionary = {}
		for i: int in range(rows.size()):
			assert_eq(rows[i].size(), rows[0].size(), "%s: row %d has as many cells as the header" % [file_name, i])
			if i > 0:
				seen[rows[i][0]] = true
		assert_eq(seen.size(), rows.size() - 1, "%s: no file is exported twice" % file_name)
	var node_rows: Array[PackedStringArray] = _parse(files[BalanceExport.TALENT_NODES_FILE])
	assert_eq(node_rows.size() - 1, nodes, "one row per node of the trees")
	var node_ids: Dictionary = {}
	for i: int in range(node_rows.size()):
		assert_eq(node_rows[i].size(), node_rows[0].size(), "row %d has as many cells as the header" % i)
		if i > 0:
			node_ids[node_rows[i][2]] = true
	assert_eq(node_ids.size(), node_rows.size() - 1, "no node is exported twice")


func test_the_cells_are_the_values_the_game_loads() -> void:
	var errors := PackedStringArray()
	var files: Dictionary[String, String] = BalanceExport.build_all(errors)
	assert_eq(errors, PackedStringArray(), "no data error")

	var attack: AttackDefinition = load("res://data/combat/sword_shield/sword_light_1.tres") as AttackDefinition
	var attack_row: Dictionary = _row_of(files["attacks.csv"], "combat/sword_shield/sword_light_1.tres")
	assert_eq(attack_row["id"], "sword_light_1", "the id")
	assert_eq(int(attack_row["base_damage"]), attack.base_damage, "the damage of the .tres")
	assert_eq(float(attack_row["windup_s"]), attack.windup_s, "the windup in seconds")
	assert_eq(attack_row["damage_type"], "SLASH", "the damage type by name")
	assert_eq(attack_row["heavy"], "false", "a boolean")
	assert_true(String(attack_row["shape"]).contains("sword_hit_shape"),
			"the hit shape by its file (%s)" % attack_row["shape"])
	assert_eq(attack_row["projectile"], "", "what the attack does not have is an empty cell")

	var ability_row: Dictionary = _row_of(files["abilities.csv"], "combat/sword_shield/abilities/shield_bash.tres")
	assert_eq(float(ability_row["cooldown_s"]), 12.0, "the cooldown in seconds")
	assert_eq(int(ability_row["base_damage"]), 60, "the damage")
	assert_eq(ability_row["damage_type"], "BLUNT", "the damage type by name")
	assert_eq(ability_row["wall_half_extents"], "0.0;0.0;0.0", "a vector")

	var weapon_row: Dictionary = _row_of(files["weapons.csv"], "combat/sword_shield/sword_shield.tres")
	assert_eq(weapon_row["roles"], "Tank|Melee", "the roles by name")
	assert_eq(weapon_row["tags"], "Melee|Shield|One handed", "the tags by name")
	assert_eq(weapon_row["primary_attribute"], "STR", "the primary attribute by name")
	assert_eq(weapon_row["secondary_attribute"], "DEX", "the secondary attribute by name")
	assert_eq(weapon_row["light_combo"], "sword_light_1|sword_light_2|sword_light_3", "the combo by id")
	assert_eq(weapon_row["default_picks"], "1|2|3", "a packed array")

	var passive_row: Dictionary = _row_of(files["passives.csv"], "progression/passives/attr_str_75.tres")
	assert_eq(passive_row["kind"], "STAT", "the kind by name")
	assert_eq(passive_row["statistic"], "DAMAGE", "the statistic by name")
	assert_eq(passive_row["source"], "HEAVY", "what it applies to by name")
	assert_eq(float(passive_row["value"]), 0.04, "the value")
	var mitigation: Dictionary = _row_of(files["passives.csv"], "progression/passives/attr_con_25.tres")
	assert_eq(mitigation["statistic"], "MITIGATION", "the statistic by name")
	assert_eq(mitigation["condition"], "ALWAYS", "the condition by name")

	var node_rows: Array[PackedStringArray] = _parse(files[BalanceExport.TALENT_NODES_FILE])
	var tree: TalentTree = load("res://data/progression/talents/sword_shield.tres") as TalentTree
	var stun: Dictionary = _cells_of_row(node_rows[0], _row_with(node_rows, "ss_b0_bash_stun"))
	assert_eq(stun["tree"], "sword_shield", "the tree of the node")
	assert_eq(int(stun["index"]), tree.index_of(&"ss_b0_bash_stun"), "its position in wire order")
	assert_eq(stun["type"], tree.node(&"ss_b0_bash_stun").type_letter(), "its type")
	assert_eq(stun["modifiers"], "ActionModifier(ability=shield_bash;stun_add_s=0.2)",
			"what its modifier changes, without the defaults")
	assert_eq(stun["passives"], "", "what it does not have is an empty cell")
	var guard: Dictionary = _cells_of_row(node_rows[0], _row_with(node_rows, "ss_b0_solid_guard"))
	assert_eq(guard["passives"], "solid_guard", "its passives by id")
	assert_eq(guard["modifiers"], "", "what it does not have is an empty cell")


func test_a_text_with_a_comma_or_a_quote_survives_the_round_trip() -> void:
	assert_eq(BalanceExport.quote("plain"), "plain", "a plain text is not quoted")
	assert_eq(BalanceExport.quote("a,b"), "\"a,b\"", "a comma is quoted")
	assert_eq(BalanceExport.quote("say \"hi\""), "\"say \"\"hi\"\"\"", "a quote is doubled")
	assert_eq(BalanceExport.quote("two\nlines"), "\"two\nlines\"", "a line break is quoted")
	var errors := PackedStringArray()
	var files: Dictionary[String, String] = BalanceExport.build_all(errors)
	assert_eq(errors, PackedStringArray(), "no data error")
	var rows: Array[PackedStringArray] = _parse(files[BalanceExport.TALENT_NODES_FILE])
	for path: String in ["res://data/progression/talents/sword_shield.tres", "res://data/progression/talents/bow.tres"]:
		var tree: TalentTree = load(path) as TalentTree
		for node: TalentNode in tree.nodes:
			var row: Dictionary = _cells_of_row(rows[0], _row_with(rows, String(node.id)))
			assert_eq(row["display_name"], node.display_name, "%s: its name" % node.id)
			assert_eq(row["description"], node.description, "%s: its description, commas and quotes included" % node.id)


func test_the_export_is_the_same_on_every_run() -> void:
	var first_errors := PackedStringArray()
	var second_errors := PackedStringArray()
	var first: Dictionary[String, String] = BalanceExport.build_all(first_errors)
	var second: Dictionary[String, String] = BalanceExport.build_all(second_errors)
	assert_eq(first_errors, PackedStringArray(), "no data error")
	assert_eq(second_errors, PackedStringArray(), "no data error")
	assert_eq(first, second, "the same files with the same text")


# --- Helpers ----------------------------------------------------------------------------------

# The rows of a CSV (RFC 4180); the first one is the header.
func _parse(text: String) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var row := PackedStringArray()
	var cell: String = ""
	var quoted: bool = false
	var index: int = 0
	while index < text.length():
		var character: String = text[index]
		if quoted:
			if character == "\"":
				if index + 1 < text.length() and text[index + 1] == "\"":
					cell += "\""
					index += 1
				else:
					quoted = false
			else:
				cell += character
		elif character == "\"":
			quoted = true
		elif character == ",":
			row.append(cell)
			cell = ""
		elif character == "\n":
			row.append(cell)
			rows.append(row)
			row = PackedStringArray()
			cell = ""
		else:
			cell += character
		index += 1
	if not cell.is_empty() or not row.is_empty():
		row.append(cell)
		rows.append(row)
	return rows


# The cells of the row whose first column (the file) is [param file_cell], by header name.
func _row_of(text: String, file_cell: String) -> Dictionary:
	var rows: Array[PackedStringArray] = _parse(text)
	for i: int in range(1, rows.size()):
		if rows[i][0] == file_cell:
			return _cells_of_row(rows[0], rows[i])
	return {}


# The row whose third column (the node id) is [param node_id].
func _row_with(rows: Array[PackedStringArray], node_id: String) -> PackedStringArray:
	for i: int in range(1, rows.size()):
		if rows[i][2] == node_id:
			return rows[i]
	return PackedStringArray()


func _cells_of_row(header: PackedStringArray, row: PackedStringArray) -> Dictionary:
	var cells: Dictionary = {}
	for i: int in header.size():
		cells[header[i]] = row[i] if i < row.size() else ""
	return cells


# Every .tres file under [param dir], with its own walk (not the exporter's).
func _tres_files(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	var pending: Array[String] = [dir]
	while not pending.is_empty():
		var current: String = pending.pop_back()
		var access: DirAccess = DirAccess.open(current)
		if access == null:
			continue
		for sub: String in access.get_directories():
			pending.append("%s/%s" % [current, sub])
		for file: String in access.get_files():
			if file.ends_with(".tres"):
				found.append("%s/%s" % [current, file])
	found.sort()
	return found
