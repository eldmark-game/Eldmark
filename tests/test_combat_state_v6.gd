extends TestCase
## Tests for version 6 of [CombatState] (CMB-45, docs/abilities.md, section 3.1): 89 B inside a 124 B
## [PlayerState]. The six picks of the bar (one nibble each), the ready tick of the ultimate, the mana word
## (mana and load class) and the tick on which mana regenerates: each one at its offset, the round trip, the
## helpers [method CombatState.pick], [method CombatState.set_pick], [method CombatState.picks_bytes] and
## [method CombatState.set_picks_bytes], the default picks of [method CombatState.initial] and that the
## reconciliation comparison notices each new field.


## A state with all the version 6 fields set to distinct, easy-to-recognize values.
func _full_state() -> CombatState:
	var c := CombatState.new()
	c.weapon_id = 0x0102
	c.alt_weapon_id = 0x0A0B
	c.ability_picks = 0x654321
	c.ultimate_ready = 4000000002
	c.mana = 1000 | (2 << 10)
	c.mana_regen_tick = 4000000003
	return c


func test_sizes() -> void:
	assert_eq(CombatState.ENCODED_SIZE, 89, "the v6 combat state takes 89 B")
	assert_eq(PlayerState.ENCODED_SIZE, 124, "the player state takes 124 B")
	assert_eq(PlayerState.ENCODED_SIZE, PlayerState.COMBAT_OFFSET + CombatState.ENCODED_SIZE,
			"35 + 89")
	assert_eq(PlayerState.new().encode().size(), 124, "encode() gives 124 B")
	assert_eq(CombatState.MAX_PICK, 15, "a pick is a 4-bit index (15 is the highest pool entry)")


func test_every_new_field_is_at_its_offset() -> void:
	# Offsets inside PlayerState (the table in docs/abilities.md, section 3.1).
	var state := PlayerState.new()
	state.combat = _full_state()
	var bytes: PackedByteArray = state.encode()
	if not assert_eq(bytes.size(), 124, "size"):
		return
	assert_eq(bytes.decode_u8(111), 0x21, "u8 ability_picks[0] at 111: slots 0 and 1")
	assert_eq(bytes.decode_u8(112), 0x43, "u8 ability_picks[1] at 112: slots 2 and 3")
	assert_eq(bytes.decode_u8(113), 0x65, "u8 ability_picks[2] at 113: slots 4 and 5")
	assert_eq(bytes.decode_u32(114), 4000000002, "u32 ultimate_ready at 114")
	assert_eq(bytes.decode_u16(118), 1000 | (2 << 10), "u16 mana at 118 (bits 0-9 mana, 10-11 load class)")
	assert_eq(bytes.decode_u32(120), 4000000003, "u32 mana_regen_tick at 120")
	assert_eq(bytes.decode_u16(67), 0x0102, "u16 weapon_id is still at 67")
	assert_eq(bytes.decode_u16(69), 0x0A0B, "u16 alt_weapon_id is still at 69")


func test_roundtrip_of_the_new_fields() -> void:
	var original: CombatState = _full_state()
	var decoded: PlayerState = PlayerState.decode(_with_combat(original).encode())
	if not assert_not_null(decoded, "decode() of 124 B"):
		return
	var c: CombatState = decoded.combat
	assert_eq(c.ability_picks, original.ability_picks, "ability_picks")
	assert_eq([c.pick(0), c.pick(1), c.pick(2), c.pick(3), c.pick(4), c.pick(5)], [1, 2, 3, 4, 5, 6],
			"the six picks, slot 0 in the low nibble")
	assert_eq(c.ultimate_ready, original.ultimate_ready, "ultimate_ready")
	assert_eq(c.mana, original.mana, "mana (with the load class)")
	assert_eq(c.mana_regen_tick, original.mana_regen_tick, "mana_regen_tick")
	assert_true(c.equals(original), "equals() after the round trip")
	assert_true(decoded.equals_exact(_with_combat(original)), "and byte for byte")


func test_ticks_are_u32_on_the_wire() -> void:
	# Like cc_until_tick: absolute ticks travel in u32 (unsigned).
	var c := CombatState.new()
	c.ultimate_ready = 0x1_0000_0005
	c.mana_regen_tick = -1
	var bytes := PackedByteArray()
	bytes.resize(CombatState.ENCODED_SIZE)
	c.encode_into(bytes, 0)
	var decoded: CombatState = CombatState.decode_from(bytes, 0)
	assert_eq(decoded.ultimate_ready, 5, "it keeps the low 32 bits")
	assert_eq(decoded.mana_regen_tick, 0xFFFFFFFF, "-1 is 0xFFFFFFFF")


func test_pick_and_set_pick_work_on_the_nibbles() -> void:
	var c := CombatState.new()
	assert_eq(c.ability_picks, 0, "a new state has no picks")
	for i: int in CombatState.ABILITY_SLOTS * 2:
		assert_eq(c.pick(i), 0, "slot %d starts empty" % i)
	c.set_pick(0, 3)
	c.set_pick(5, 15)
	assert_eq(c.ability_picks, 3 | (15 << 20), "slot 0 in the low nibble and slot 5 in the high one")
	assert_eq([c.pick(0), c.pick(1), c.pick(5)], [3, 0, 15], "the other slots do not change")
	c.set_pick(0, 7)
	assert_eq(c.pick(0), 7, "a slot can be changed")
	assert_eq(c.pick(5), 15, "without touching the others")
	# Out of range: clamped, and a slot that does not exist is left alone.
	c.set_pick(1, 16)
	assert_eq(c.pick(1), 15, "a pick is clamped to 15")
	c.set_pick(1, -1)
	assert_eq(c.pick(1), 0, "and to 0 from below")
	var before: int = c.ability_picks
	c.set_pick(6, 9)
	c.set_pick(-1, 9)
	assert_eq(c.ability_picks, before, "slots 6 and -1 do not exist")
	assert_eq(c.pick(6), 0, "and read as empty")
	assert_eq(c.pick(-1), 0, "also the negative one")


func test_picks_bytes_and_set_picks_bytes() -> void:
	var c := CombatState.new()
	c.ability_picks = 0x654321
	assert_eq(c.picks_bytes(), PackedByteArray([0x21, 0x43, 0x65]),
			"slot 0 in the low nibble of the first byte")
	var other := CombatState.new()
	other.set_picks_bytes(PackedByteArray([0x21, 0x43, 0x65]))
	assert_eq(other.ability_picks, c.ability_picks, "the three bytes give the same picks")
	other.set_picks_bytes(PackedByteArray([0x21, 0x43]))
	assert_eq(other.ability_picks, c.ability_picks, "only three bytes are accepted")
	other.set_picks_bytes(PackedByteArray([0xFF, 0xFF, 0xFF]))
	assert_eq(other.ability_picks, 0xFFFFFF, "the 24 bits travel")
	assert_eq(other.pick(5), 15, "slot 5 is the high nibble")


func test_initial_state_takes_the_default_picks_of_both_weapons() -> void:
	var rules: CombatRules = CombatCatalog.rules()
	var sword: int = CombatCatalog.weapon_id(&"sword_shield")
	var bow: int = CombatCatalog.weapon_id(&"bow")
	var c: CombatState = CombatState.initial(rules, bow, sword)
	assert_eq([c.pick(0), c.pick(1), c.pick(2)], [1, 2, 3], "the active weapon's default bar")
	assert_eq([c.pick(3), c.pick(4), c.pick(5)], [1, 2, 3], "and the other weapon's")
	assert_eq(c.ability_picks, CombatCatalog.packed_default_picks(bow, sword), "the catalog packs them so")
	assert_eq(c.ability_picks, 0x321321, "slot 0 in the low nibble")
	var plain: CombatState = CombatState.initial(rules, sword)
	assert_eq(plain.ability_picks, 0x000321, "with no other weapon, the three high nibbles are empty")
	var guard: int = CombatCatalog.weapon_id(&"npc_guard")
	assert_true(guard > 0, "the guard's weapon exists")
	assert_eq(CombatState.initial(rules, guard).ability_picks, 0,
			"a weapon without a pool uses its fixed slots")


func test_copy_from_copies_the_new_fields() -> void:
	var original: CombatState = _full_state()
	var copy: CombatState = original.duplicate_state()
	assert_true(copy.equals(original), "equal copy")
	copy.set_pick(0, 9)
	copy.ultimate_ready = 1
	copy.mana = 5
	copy.mana_regen_tick = 2
	assert_eq(original.pick(0), 1, "changing the copy does not touch the original")
	assert_eq(original.ultimate_ready, 4000000002, "nor its ultimate")
	assert_eq(original.mana, 1000 | (2 << 10), "nor its mana")
	assert_eq(original.mana_regen_tick, 4000000003, "nor its regeneration tick")
	var target := CombatState.new()
	target.copy_from(original)
	assert_true(target.equals(original), "copy_from copies everything")


func test_equals_detects_every_new_field() -> void:
	var base: CombatState = _full_state()
	var changes: Dictionary[String, Callable] = {
		"ability_picks[0]": func(c: CombatState) -> void: c.set_pick(0, 9),
		"ability_picks[5]": func(c: CombatState) -> void: c.set_pick(5, 9),
		"ultimate_ready": func(c: CombatState) -> void: c.ultimate_ready += 1,
		"mana": func(c: CombatState) -> void: c.mana -= 1,
		"load class": func(c: CombatState) -> void: c.mana ^= 1 << 10,
		"mana_regen_tick": func(c: CombatState) -> void: c.mana_regen_tick -= 1,
	}
	for field: String in changes:
		var other: CombatState = base.duplicate_state()
		changes[field].call(other)
		assert_false(base.equals(other), "equals() must notice a change in %s" % field)
		assert_false(_with_combat(base).equals_exact(_with_combat(other)),
				"PlayerState.equals_exact() must notice a change in %s" % field)
		assert_false(_with_combat(base).is_close_to(_with_combat(other)),
				"PlayerState.is_close_to() must notice a change in %s" % field)


func _with_combat(combat: CombatState) -> PlayerState:
	var state := PlayerState.new()
	state.combat = combat.duplicate_state()
	return state
