extends TestCase
## Tests of [ProgressRecord] (docs/progression.md §3.4 and §15 P5a; `progress_format` 2 of docs/advancement.md §13.1,
## PRG-48): the format is the one the zone declares when registering, the round trip through
## [method ProgressRecord.to_claim_dictionary], [method JSON.stringify], [method JSON.parse_string] and
## [method ProgressRecord.from_dictionary] field by field (with position and without), the attribute split and INV-14,
## format 1 read as a split of zeros, the ids as strings (an id as a number is not valid), integers rewritten as
## [code]820.0[/code], null for every key that is missing or unknown and every out-of-range value, and
## [method ProgressRecord.to_dictionary] without the read-only fields.

const SAVED_AT: int = 1793282400
## The appearance from the §3.4 example (valid for race_vardheim, §19.4).
const APPEARANCE_B64: String = "AQAAAQEDAgE="
## The split of the rich record: 10 points, which is what level 6 gives.
const SPENT: Array[int] = [4, 2, 0, 0, 4]


# A record with everything: level 6 with 12345 XP (I8), the attribute split, position, health, currencies, items in the
# bag and in the equipment and timers. [param with_location]: with position (and its saved_at_unix) or without it.
func _rich_record(with_location: bool = true) -> ProgressRecord:
	var db: ItemDatabase = ItemDatabase.shared()
	var record: ProgressRecord = ProgressRecord.new_character()
	record.race_id = &"race_vardheim"
	record.appearance = Marshalls.base64_to_raw(APPEARANCE_B64)
	record.starter_template_id = &"squire"
	record.starter_granted = true
	record.level = 6
	record.xp_total = 12345
	record.attributes = PackedInt32Array(SPENT)
	record.masteries = {&"sword_shield": 5580, &"bow": 1310}
	record.loadouts = {&"sword_shield": PackedStringArray(["shield_rush", "shield_bash", "shield_wall"])}
	record.talents = {&"sword_shield": PackedStringArray(["ss_b0_bash_stun", "ss_b0_solid_guard",
			"ss_s0_final_slash"])}
	record.realm_points = 420
	record.played_seconds = 5400
	record.active_weapon_slot = 1
	record.health = 820
	if with_location:
		record.location = {"zone_id": "vado_gris", "channel": 0, "x": 12.5, "y": 0.0, "z": -40.25, "yaw": 1.5,
				"in_combat": false, ProgressRecord.LOCATION_CLAIM_KEY: SAVED_AT}
	record.wallets[Currency.Code.GOLD] = 150
	record.wallets[Currency.Code.MERITS] = 3200
	record.inventory.set_item(InventoryState.ContainerId.EQUIPMENT, 0,
			ItemInstance.create(1025, db.get_definition(&"sword_shield_vado"), 1))
	record.inventory.set_item(InventoryState.ContainerId.EQUIPMENT, 1,
			ItemInstance.create(1026, db.get_definition(&"bow_vado"), 1))
	record.inventory.set_item(InventoryState.ContainerId.BAG, 1,
			ItemInstance.create(1027, db.get_definition(&"potion_health"), 3))
	var unbound: ItemInstance = ItemInstance.create(1028, db.get_definition(&"potion_stamina"), 15)
	unbound.bound = false
	unbound.seed = 4294967295
	record.inventory.set_item(InventoryState.ContainerId.BAG, 29, unbound)
	record.timers["unstuck"] = SAVED_AT + 300
	record.timers["capture:vado_gris_fort"] = SAVED_AT + 1800
	return record


# The shape of the claim of [param record] after going through the JSON text, as it reaches the zone.
func _through_json(record: ProgressRecord) -> Dictionary:
	var text: String = JSON.stringify(record.to_claim_dictionary(SAVED_AT))
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


func _assert_same(actual: ProgressRecord, expected: ProgressRecord, label: String) -> void:
	if not assert_not_null(actual, "%s: it is read" % label):
		return
	for field: String in ["race_id", "appearance", "level", "xp_total", "realm_points", "played_seconds",
			"bag_slots", "starter_template_id", "starter_granted", "active_weapon_slot", "health", "location",
			"wallets", "timers", "attributes", "masteries", "loadouts", "talents"]:
		assert_eq(actual.get(field), expected.get(field), "%s: %s" % [label, field])
	assert_true(actual.inventory.equals(expected.inventory), "%s: the inventory, item by item" % label)
	assert_true(actual.equals(expected), "%s: equals" % label)


func test_format_is_the_record_format_of_the_zone() -> void:
	assert_eq(ProgressRecord.FORMAT, ZonePlatform.RECORD_FORMAT, "progress_format = the record's record_format")
	assert_eq(ProgressRecord.new_character().to_dictionary()["progress_format"], ZonePlatform.RECORD_FORMAT,
			"and what goes out in the save")


func test_new_character_has_the_defaults() -> void:
	var record: ProgressRecord = ProgressRecord.new_character()
	assert_eq([record.level, record.xp_total, record.realm_points, record.played_seconds, record.bag_slots],
			[1, 0, 0, 0, 30], "level 1, nothing gained, bag of 30")
	assert_eq([record.starter_granted, record.active_weapon_slot, record.health], [false, 0, -1],
			"without kit, WEAPON_1 and full health")
	assert_true(record.location.is_empty() and record.timers.is_empty() and record.inventory.all_items().is_empty(),
			"without position, timers or items")
	assert_eq(record.wallets, PackedInt64Array([0, 0, 0]), "currencies at 0 (index = currency)")
	assert_eq(record.attributes, PackedInt32Array([0, 0, 0, 0, 0]), "nothing spent in the attributes")
	var data: Dictionary = record.to_dictionary()
	assert_eq([data["health"], data["location"]], [null, null], "health and location null in JSON")
	assert_eq(data["wallets"], [{"currency": 1, "balance": 0}, {"currency": 2, "balance": 0}],
			"one balance per currency, in order")
	assert_eq(data["attributes"], {"str": 0, "dex": 0, "int": 0, "foc": 0, "con": 0}, "the split by name")
	assert_eq(data["masteries"], [], "no mastery yet")
	assert_eq(data["loadouts"], [], "and no chosen abilities")
	assert_eq(data["talents"], [], "and no talents")


func test_round_trip_through_json_with_location() -> void:
	var record: ProgressRecord = _rich_record(true)
	var data: Dictionary = _through_json(record)
	assert_eq(typeof(data["level"]), TYPE_FLOAT, "parse_string returns the numbers as float")
	_assert_same(ProgressRecord.from_dictionary(data, ItemDatabase.shared()), record, "con posición")


func test_round_trip_through_json_without_location() -> void:
	var record: ProgressRecord = _rich_record(false)
	var data: Dictionary = _through_json(record)
	assert_eq(data["location"], null, "location null")
	_assert_same(ProgressRecord.from_dictionary(data, ItemDatabase.shared()), record, "sin posición")
	var fresh: ProgressRecord = ProgressRecord.new_character()
	fresh.race_id = &"race_solmarch"
	fresh.appearance = CharacterAppearance.default_for(AppearanceCatalog.shared(),
			AppearanceCatalog.shared().race_index(&"race_solmarch")).encode()
	_assert_same(ProgressRecord.from_dictionary(_through_json(fresh), null), fresh, "un personaje recién creado")


func test_the_claim_example_of_the_document_reads() -> void:
	# The §3.4 example as is (with the ids as strings and the integers as numbers): format 1, which has no split.
	var text: String = '{"progress_format": 1, "race_id": "race_vardheim", "appearance": "AQAAAQEDAgE=", \
"starter_template_id": "squire", "starter_granted": true, "level": 6, "xp_total": 12345, "realm_points": 420, \
"played_seconds": 5400, "bag_slots": 30, "active_weapon_slot": 0, "health": 820, "location": {"zone_id": \
"vado_gris", "channel": 0, "x": 12.5, "y": 0.0, "z": -40.25, "yaw": 1.57, "in_combat": false, \
"saved_at_unix": 1793282400}, "wallets": [{"currency": 1, "balance": 150}, {"currency": 2, "balance": 3200}], \
"items": [{"uid": "1025", "def_id": "sword_shield_vado", "container": 1, "slot": 0, "count": 1, "durability": \
null, "rarity": 0, "bound": true, "seed": "0", "affixes": []}, {"uid": "1027", "def_id": "potion_health", \
"container": 0, "slot": 1, "count": 3, "durability": null, "rarity": 0, "bound": true, "seed": "0", \
"affixes": []}], "timers": [{"key": "unstuck", "ends_at_unix": 1793282700}]}'
	var record: ProgressRecord = ProgressRecord.from_dictionary(JSON.parse_string(text), null)
	if assert_not_null(record, "the §3.4 example is read"):
		assert_eq(record.inventory.get_item(InventoryState.ContainerId.BAG, 1).count, 3, "the potion in the bag")
		assert_eq(record.timers, {"unstuck": 1793282700}, "the timer")
		assert_eq(record.location["saved_at_unix"], 1793282400, "saved_at_unix")
		assert_eq(record.attributes, PackedInt32Array([0, 0, 0, 0, 0]), "format 1 has no split: zeros")


func test_format_1_is_read_as_a_split_of_zeros_and_no_mastery() -> void:
	var data: Dictionary = _through_json(_rich_record())
	data.erase("attributes")
	data.erase("masteries")
	data.erase("loadouts")
	data.erase("talents")
	data["progress_format"] = ProgressRecord.LEGACY_FORMAT
	var record: ProgressRecord = ProgressRecord.from_dictionary(data, null)
	if assert_not_null(record, "format 1 without attributes, mastery, loadouts or talents is read"):
		assert_eq(record.attributes, PackedInt32Array([0, 0, 0, 0, 0]), "nothing spent")
		assert_eq(record.masteries, {}, "no mastery")
		assert_eq(record.loadouts, {}, "no chosen abilities")
		assert_eq(record.talents, {}, "no talents")
		assert_eq(record.level, 6, "and everything else as it was")
	# Format 1 has no mastery, loadouts or talents: a body that carries them is not read.
	data["masteries"] = [{"family": "bow", "xp": 100}]
	assert_null(ProgressRecord.from_dictionary(data, null), "format 1 with mastery is not read")
	data.erase("masteries")
	data["loadouts"] = [{"family": "bow", "abilities": ["bow_volley"]}]
	assert_null(ProgressRecord.from_dictionary(data, null), "format 1 with loadouts is not read")
	data.erase("loadouts")
	data["talents"] = [{"family": "bow", "nodes": ["bw_drawn_shot"]}]
	assert_null(ProgressRecord.from_dictionary(data, null), "format 1 with talents is not read")


## The abilities chosen for the bar of each weapon family (CMB-45, INV-17; docs/advancement.md §13.1): a list of
## [code]{family, abilities}[/code] by family name, optional in a format 2 claim and never in format 1.
func test_loadouts_round_trip_and_inv_17() -> void:
	var record: ProgressRecord = _rich_record()
	var data: Dictionary = _through_json(record)
	assert_eq(data["loadouts"].map(func(l: Dictionary) -> Array: return [l["family"], l["abilities"]]),
			[["sword_shield", ["shield_rush", "shield_bash", "shield_wall"]]], "the list, by family name")
	assert_eq(record.to_dictionary()["loadouts"],
			[{"family": "sword_shield", "abilities": ["shield_rush", "shield_bash", "shield_wall"]}],
			"the save carries the same list")
	var read: ProgressRecord = ProgressRecord.from_dictionary(data, null)
	if assert_not_null(read, "it is read"):
		assert_eq(read.loadouts, {&"sword_shield": PackedStringArray(["shield_rush", "shield_bash", "shield_wall"])},
				"family → abilities, in order")
	var without: Dictionary = data.duplicate(true)
	without.erase("loadouts")
	var empty: ProgressRecord = ProgressRecord.from_dictionary(without, null)
	if assert_not_null(empty, "format 2 without loadouts is read"):
		assert_eq(empty.loadouts, {}, "as none")
		assert_eq(empty.masteries, {&"sword_shield": 5580, &"bow": 1310}, "and the mastery as it was")
	# At most three distinct abilities per family (INV-17; whether they are in the pool is for the server and Go).
	var four: Dictionary = data.duplicate(true)
	four["loadouts"][0]["abilities"] = ["a", "b", "c", "d"]
	assert_null(ProgressRecord.from_dictionary(four, null), "four abilities")
	var twice: Dictionary = data.duplicate(true)
	twice["loadouts"][0]["abilities"] = ["shield_bash", "shield_bash"]
	assert_null(ProgressRecord.from_dictionary(twice, null), "the same ability twice")


## The chosen talent nodes of each weapon family (PRG-19, INV-16; docs/advancement.md §13.1): a list of
## [code]{family, nodes}[/code] by family name, optional in a format 2 claim and never in format 1.
func test_talents_round_trip_and_inv_16() -> void:
	var record: ProgressRecord = _rich_record()
	var data: Dictionary = _through_json(record)
	assert_eq(data["talents"].map(func(t: Dictionary) -> Array: return [t["family"], t["nodes"]]),
			[["sword_shield", ["ss_b0_bash_stun", "ss_b0_solid_guard", "ss_s0_final_slash"]]],
			"the list, by family name and in wire order")
	assert_eq(record.to_dictionary()["talents"],
			[{"family": "sword_shield", "nodes": ["ss_b0_bash_stun", "ss_b0_solid_guard", "ss_s0_final_slash"]}],
			"the save carries the same list")
	var read: ProgressRecord = ProgressRecord.from_dictionary(data, null)
	if assert_not_null(read, "it is read"):
		assert_eq(read.talents, {&"sword_shield": PackedStringArray(["ss_b0_bash_stun", "ss_b0_solid_guard",
				"ss_s0_final_slash"])}, "family → nodes, in order")
	var without: Dictionary = data.duplicate(true)
	without.erase("talents")
	var empty: ProgressRecord = ProgressRecord.from_dictionary(without, null)
	if assert_not_null(empty, "format 2 without talents is read"):
		assert_eq(empty.talents, {}, "as none")
		assert_eq(empty.loadouts, {&"sword_shield": PackedStringArray(["shield_rush", "shield_bash", "shield_wall"])},
				"and the loadouts as they were")
	var many: Dictionary = data.duplicate(true)
	var twenty: Array = []
	for i: int in TalentRules.MAX_POINTS:
		twenty.append("node_%d" % i)
	many["talents"][0]["nodes"] = twenty
	assert_not_null(ProgressRecord.from_dictionary(many, null), "20 distinct nodes are valid")
	var too_many: Dictionary = data.duplicate(true)
	too_many["talents"][0]["nodes"] = twenty + ["one_more"]
	assert_null(ProgressRecord.from_dictionary(too_many, null), "21 nodes")
	var twice: Dictionary = data.duplicate(true)
	twice["talents"][0]["nodes"] = ["ss_b0_bash_stun", "ss_b0_bash_stun"]
	assert_null(ProgressRecord.from_dictionary(twice, null), "the same node twice")
	var upper: Dictionary = data.duplicate(true)
	upper["talents"][0]["nodes"][0] = "SS_B0_Bash_Stun"
	assert_null(ProgressRecord.from_dictionary(upper, null), "a node that is not a text id")


## The mastery of the weapon families (PRG-18, INV-15; docs/advancement.md §13.1): a list of [code]{family, xp}[/code]
## by family name, optional in a format 2 claim (a platform that has not been updated yet) and never in format 1.
func test_masteries_round_trip_and_inv_15() -> void:
	var record: ProgressRecord = _rich_record()
	var data: Dictionary = _through_json(record)
	assert_eq(data["masteries"].map(func(m: Dictionary) -> Array: return [m["family"], int(m["xp"])]),
			[["bow", 1310], ["sword_shield", 5580]], "the list, by family name (the XP is a number in the JSON)")
	assert_eq(record.to_dictionary()["masteries"], [{"family": "bow", "xp": 1310}, {"family": "sword_shield", "xp": 5580}],
			"the save carries the same list")
	var read: ProgressRecord = ProgressRecord.from_dictionary(data, null)
	if assert_not_null(read, "it is read"):
		assert_eq(read.masteries, {&"sword_shield": 5580, &"bow": 1310}, "family → XP")
		assert_eq(MasteryRules.level_for(read.masteries[&"sword_shield"]), 10, "the level is derived, not stored")
	var without: Dictionary = data.duplicate(true)
	without.erase("masteries")
	var empty: ProgressRecord = ProgressRecord.from_dictionary(without, null)
	if assert_not_null(empty, "format 2 without mastery is read"):
		assert_eq(empty.masteries, {}, "as none")
		assert_eq(empty.attributes, PackedInt32Array(SPENT), "and the split as it was")
	var top: Dictionary = data.duplicate(true)
	top["masteries"] = [{"family": "bow", "xp": MasteryRules.total_xp()}]
	assert_not_null(ProgressRecord.from_dictionary(top, null), "the total of the curve is valid")


func test_to_dictionary_has_no_read_only_fields() -> void:
	var data: Dictionary = _rich_record(true).to_dictionary()
	var keys: Array = data.keys()
	keys.sort()
	assert_eq(keys, Array(ProgressRecord.SAVE_KEYS), "the save keys (§9.3)")
	for key: String in ProgressRecord.CLAIM_ONLY_KEYS:
		assert_false(data.has(key), "without %s" % key)
	assert_false((data["location"] as Dictionary).has("saved_at_unix"), "location without saved_at_unix")
	assert_eq(typeof((data["items"] as Array)[0]["uid"]), TYPE_STRING, "uid as a string")
	assert_eq(data["timers"], [{"key": "capture:vado_gris_fort", "ends_at_unix": SAVED_AT + 1800},
			{"key": "unstuck", "ends_at_unix": SAVED_AT + 300}], "timers by key")
	var claim: Dictionary = _rich_record(true).to_claim_dictionary(SAVED_AT)
	assert_eq([claim["race_id"], claim["appearance"], claim["starter_template_id"]],
			["race_vardheim", APPEARANCE_B64, "squire"], "the claim carries them")
	assert_eq(claim["location"]["saved_at_unix"], SAVED_AT, "and saved_at_unix")


func test_ids_must_be_decimal_strings() -> void:
	var base: Dictionary = _through_json(_rich_record())
	assert_not_null(ProgressRecord.from_dictionary(base, null), "the starting one is read")
	# [label, field of the first item, value]
	var cases: Array = [
		["uid como número", "uid", 1027],
		["uid como número con decimales", "uid", 1027.0],
		["seed como número", "seed", 0],
		["uid no entero", "uid", "12.5"],
		["uid con letras", "uid", "abc"],
		["uid con cero delante", "uid", "01027"],
		["uid con signo", "uid", "+1027"],
		["uid 0", "uid", "0"],
		["uid de 2^53", "uid", "9007199254740992"],
		["uid de 30 cifras", "uid", "123456789012345678901234567890"],
		["seed por encima de u32", "seed", "4294967296"],
	]
	for entry: Array in cases:
		var data: Dictionary = base.duplicate(true)
		data["items"][0][entry[1]] = entry[2]
		assert_null(ProgressRecord.from_dictionary(data, null), entry[0])
	var largest: Dictionary = base.duplicate(true)
	largest["items"][0]["uid"] = "9007199254740991"
	assert_not_null(ProgressRecord.from_dictionary(largest, null), "uid of 2^53 − 1 is valid")


func test_integers_rewritten_as_floats_are_accepted() -> void:
	var data: Dictionary = _rich_record().to_claim_dictionary(SAVED_AT)
	data["level"] = 6.0
	data["health"] = 820.0
	data["items"][0]["count"] = 3.0
	data["items"][1]["slot"] = 29.0
	data["wallets"][0]["balance"] = 150.0
	data["timers"][0]["ends_at_unix"] = float(SAVED_AT + 1800)
	var record: ProgressRecord = ProgressRecord.from_dictionary(data, null)
	if assert_not_null(record, "820.0 is valid where an integer goes"):
		assert_eq([record.level, record.health, record.wallets[1]], [6, 820, 150], "and is read as an integer")
		assert_eq(typeof(record.level), TYPE_INT, "int")
	data["health"] = 820.5
	assert_null(ProgressRecord.from_dictionary(data, null), "820.5 no")


func test_missing_unknown_and_out_of_range_values_are_null() -> void:
	var base: Dictionary = _through_json(_rich_record())
	# In base, items is [health potion (bag 1), stamina potion (bag 29), sword (equipment 0), bow (equipment
	# 1)]: the order of InventoryState.occupied_slots.
	assert_eq(base["items"].map(func(i: Dictionary) -> String: return i["def_id"]),
			["potion_health", "potion_stamina", "sword_shield_vado", "bow_vado"], "the order of the items")
	for key: String in base:
		var missing: Dictionary = base.duplicate(true)
		missing.erase(key)
		if key == ProgressRecord.MASTERY_KEY or key == ProgressRecord.LOADOUT_KEY \
				or key == ProgressRecord.TALENT_KEY:
			assert_not_null(ProgressRecord.from_dictionary(missing, null), "format 2 without %s is read" % key)
			continue
		assert_null(ProgressRecord.from_dictionary(missing, null), "without %s" % key)
	for label: String in BROKEN_CASES:
		var data: Dictionary = base.duplicate(true)
		_break(data, label)
		assert_null(ProgressRecord.from_dictionary(data, null), label)
	assert_not_null(ProgressRecord.from_dictionary(base, null), "the starting one can still be read")
	var sixteen: Dictionary = base.duplicate(true)
	for i: int in 14:
		sixteen["timers"].append({"key": "k%d" % i, "ends_at_unix": SAVED_AT})
	assert_not_null(ProgressRecord.from_dictionary(sixteen, null), "16 timers are valid")


const BROKEN_CASES: Array[String] = [
	"una clave de más", "ops en la reclamación", "progress_format 3", "progress_format 1 con atributos",
	"nivel que no cuadra con la XP (I8)", "nivel 0",
	"nivel 61", "XP negativa", "XP por encima del tope", "puntos de reino negativos", "bag_slots 0", "bag_slots 121",
	"ranura activa 2", "starter_granted como número", "vida por encima del máximo", "vida negativa", "raza vacía",
	"raza con mayúsculas", "plantilla como número", "apariencia de 7 B", "apariencia de 9 B",
	"apariencia que no es base64", "apariencia en base64 no canónico", "apariencia como lista",
	"atributo negativo", "atributo por encima de lo que da el nivel", "atributos de más", "atributo que no es entero",
	"atributos con una clave de más", "atributos sin con", "atributos como lista",
	"maestría negativa", "maestría por encima de la curva", "maestría que no es entero",
	"maestría con una clave de más", "maestría sin familia", "maestría con familia vacía",
	"maestría con familia en mayúsculas", "maestría repetida", "maestría como objeto", "maestría que no es un objeto",
	"loadouts en formato 1", "loadouts que no es una lista", "loadouts con una clave de más", "loadouts sin habilidades",
	"loadouts con una habilidad en mayúsculas", "loadouts con la familia repetida", "loadouts que no es un objeto",
	"loadouts con cuatro habilidades", "loadouts con una habilidad repetida",
	"talents en formato 1", "talents que no es una lista", "talents con una clave de más", "talents sin nodos",
	"talents con un nodo en mayúsculas", "talents con la familia repetida", "talents que no es un objeto",
	"talents con 21 nodos", "talents con un nodo repetido",
	"location sin saved_at_unix", "location con una clave de más", "location sin zona", "location con la x en texto",
	"location como lista", "canal negativo", "moneda repetida", "moneda que no existe", "saldo por encima del tope",
	"saldo negativo", "monedero con una clave de más", "objeto en el banco", "objeto fuera de la bolsa",
	"arma en la ranura 2 del equipo", "poción en el equipo", "dos objetos en la misma ranura",
	"el mismo uid dos veces", "un objeto que no existe", "pila por encima del máximo", "durabilidad en una poción",
	"items como objeto", "17 temporizadores", "temporizador con mayúsculas", "temporizador de 49 caracteres",
	"temporizador repetido", "temporizador sin fin",
]


# Breaks [param data] (the shape of the _rich_record claim) as [param label] says.
func _break(data: Dictionary, label: String) -> void:
	var items: Array = data["items"]
	match label:
		"una clave de más":
			data["mood"] = 1
		"ops en la reclamación":
			data["ops"] = []
		"progress_format 3":
			data["progress_format"] = 3
		"progress_format 1 con atributos":
			data["progress_format"] = 1
		"atributo negativo":
			data["attributes"]["str"] = -1
		"atributo por encima de lo que da el nivel":
			data["attributes"]["con"] = 7
		"atributos de más":
			data["attributes"]["str"] = 4
			data["attributes"]["dex"] = 2
			data["attributes"]["con"] = 5
		"atributo que no es entero":
			data["attributes"]["dex"] = 2.5
		"atributos con una clave de más":
			data["attributes"]["luck"] = 1
		"atributos sin con":
			(data["attributes"] as Dictionary).erase("con")
		"atributos como lista":
			data["attributes"] = [4, 2, 0, 0, 4]
		"maestría negativa":
			data["masteries"][0]["xp"] = -1
		"maestría por encima de la curva":
			data["masteries"][0]["xp"] = MasteryRules.total_xp() + 1
		"maestría que no es entero":
			data["masteries"][0]["xp"] = 2.5
		"maestría con una clave de más":
			data["masteries"][0]["level"] = 3
		"maestría sin familia":
			(data["masteries"][0] as Dictionary).erase("family")
		"maestría con familia vacía":
			data["masteries"][0]["family"] = ""
		"maestría con familia en mayúsculas":
			data["masteries"][0]["family"] = "Sword_Shield"
		"maestría repetida":
			data["masteries"].append((data["masteries"][0] as Dictionary).duplicate())
		"maestría como objeto":
			data["masteries"] = {}
		"maestría que no es un objeto":
			data["masteries"] = [5580]
		"loadouts en formato 1":
			data.erase("attributes")
			data.erase("masteries")
			data.erase("talents")
			data["progress_format"] = 1
		"loadouts que no es una lista":
			data["loadouts"] = {}
		"loadouts con una clave de más":
			data["loadouts"][0]["slot"] = 1
		"loadouts sin habilidades":
			(data["loadouts"][0] as Dictionary).erase("abilities")
		"loadouts con una habilidad en mayúsculas":
			data["loadouts"][0]["abilities"][0] = "Shield_Rush"
		"loadouts con la familia repetida":
			data["loadouts"].append({"family": "sword_shield", "abilities": ["shield_bash"]})
		"loadouts que no es un objeto":
			data["loadouts"] = ["sword_shield"]
		"loadouts con cuatro habilidades":
			data["loadouts"][0]["abilities"] = ["a", "b", "c", "d"]
		"loadouts con una habilidad repetida":
			data["loadouts"][0]["abilities"] = ["shield_bash", "shield_bash"]
		"talents en formato 1":
			data.erase("attributes")
			data.erase("masteries")
			data.erase("loadouts")
			data["progress_format"] = 1
		"talents que no es una lista":
			data["talents"] = {}
		"talents con una clave de más":
			data["talents"][0]["slot"] = 1
		"talents sin nodos":
			(data["talents"][0] as Dictionary).erase("nodes")
		"talents con un nodo en mayúsculas":
			data["talents"][0]["nodes"][0] = "SS_B0_Bash_Stun"
		"talents con la familia repetida":
			data["talents"].append({"family": "sword_shield", "nodes": ["ss_s0_sharp_edge"]})
		"talents que no es un objeto":
			data["talents"] = ["sword_shield"]
		"talents con 21 nodos":
			data["talents"][0]["nodes"] = []
			for i: int in TalentRules.MAX_POINTS + 1:
				data["talents"][0]["nodes"].append("node_%d" % i)
		"talents con un nodo repetido":
			data["talents"][0]["nodes"] = ["ss_b0_bash_stun", "ss_b0_bash_stun"]
		"nivel que no cuadra con la XP (I8)":
			data["level"] = 9
		"nivel 0":
			data["level"] = 0
		"nivel 61":
			data["level"] = 61
		"XP negativa":
			data["xp_total"] = -1
		"XP por encima del tope":
			data["xp_total"] = LevelCurve.shared().total_to(60) + 1
			data["level"] = 60
		"puntos de reino negativos":
			data["realm_points"] = -5
		"bag_slots 0":
			data["bag_slots"] = 0
		"bag_slots 121":
			data["bag_slots"] = 121
		"ranura activa 2":
			data["active_weapon_slot"] = 2
		"starter_granted como número":
			data["starter_granted"] = 1
		"vida por encima del máximo":
			data["health"] = CombatCatalog.rules().health_max + 1
		"vida negativa":
			data["health"] = -1
		"raza vacía":
			data["race_id"] = ""
		"raza con mayúsculas":
			data["race_id"] = "Race_Vardheim"
		"plantilla como número":
			data["starter_template_id"] = 3
		"apariencia de 7 B":
			data["appearance"] = Marshalls.raw_to_base64(PackedByteArray([1, 0, 0, 1, 1, 3, 2]))
		"apariencia de 9 B":
			data["appearance"] = Marshalls.raw_to_base64(PackedByteArray([1, 0, 0, 1, 1, 3, 2, 1, 0]))
		"apariencia que no es base64":
			data["appearance"] = "AQAAAQED*gE="
		"apariencia en base64 no canónico":
			data["appearance"] = "AQAAAQEDAgF="
		"apariencia como lista":
			data["appearance"] = [1, 0, 0, 1, 1, 3, 2, 1]
		"location sin saved_at_unix":
			(data["location"] as Dictionary).erase("saved_at_unix")
		"location con una clave de más":
			data["location"]["floor"] = 2
		"location sin zona":
			data["location"]["zone_id"] = ""
		"location con la x en texto":
			data["location"]["x"] = "12.5"
		"location como lista":
			data["location"] = []
		"canal negativo":
			data["location"]["channel"] = -1
		"moneda repetida":
			data["wallets"].append({"currency": 1, "balance": 3})
		"moneda que no existe":
			data["wallets"].append({"currency": 3, "balance": 3})
		"saldo por encima del tope":
			data["wallets"][0]["balance"] = Currency.CAP + 1
		"saldo negativo":
			data["wallets"][0]["balance"] = -1
		"monedero con una clave de más":
			data["wallets"][0]["last_seq"] = 4
		"objeto en el banco":
			items[0]["container"] = 2
		"objeto fuera de la bolsa":
			items[0]["slot"] = 30
		"arma en la ranura 2 del equipo":
			items[2]["slot"] = 2
		"poción en el equipo":
			items.remove_at(2)
			items[0]["container"] = 1
			items[0]["slot"] = 0
		"dos objetos en la misma ranura":
			items[1]["slot"] = 1
		"el mismo uid dos veces":
			items[3]["uid"] = items[0]["uid"]
		"un objeto que no existe":
			items[0]["def_id"] = "potion_mana"
		"pila por encima del máximo":
			items[0]["count"] = 16
		"durabilidad en una poción":
			items[0]["durability"] = 500
		"items como objeto":
			data["items"] = {}
		"17 temporizadores":
			for i: int in 15:
				data["timers"].append({"key": "k%d" % i, "ends_at_unix": SAVED_AT})
		"temporizador con mayúsculas":
			data["timers"][0]["key"] = "Unstuck"
		"temporizador de 49 caracteres":
			data["timers"][0]["key"] = "a".repeat(49)
		"temporizador repetido":
			data["timers"][1]["key"] = data["timers"][0]["key"]
		"temporizador sin fin":
			(data["timers"][0] as Dictionary).erase("ends_at_unix")
		_:
			fail("unknown case: %s" % label)
