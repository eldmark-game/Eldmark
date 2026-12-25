extends TestCase
## Talent trees over the network (PRG-19; docs/advancement.md section 7.1 and section 14): a real [ZoneServer] and
## one real [NetClient] over ENet, with the marksman template (bow in hand and sword and shield in the other slot).
## SET_TALENTS validates the family, the carried weapons, the character level, the mastery points and the tree and
## gives the passives and modifiers of the nodes to the body; RESET_TALENTS is LOCKED away from the Master of the
## Orders and, at one, charges [method TalentRules.reset_cost] in gold (PLAYER operation with reason RESPEC, ref_kind 8
## and the family's fingerprint) or is free; the picks that the talents do not open are corrected (or put in place of
## their base as variants) when the talents change and the bar is saved back; a mask the record holds that is not valid
## is logged and dropped from the record, since the platform would refuse the save; and the client ends with no
## unexplained correction, no hard reset and no malformed message.

const ZONE_ID: String = "test_world"
const WAIT_FRAMES: int = 900
const SWORD: StringName = &"sword_shield"
const BOW: StringName = &"bow"

## Bits of the sword and shield tree (wire order) used here.
## ss_b0_bash_stun: Shield Bash stuns 0.2 s longer.
const BASH_STUN: int = 1 << 0
## ss_b0_solid_guard: passive solid_guard.
const SOLID_GUARD: int = 1 << 1
## ss_b1_rush_knockback: Shield Rush pushes 2 m/s further.
const RUSH_KNOCKBACK: int = 1 << 2
## ss_b1_hardness: Shield Bash and Shield Rush deal 8 % more damage.
const HARDNESS: int = 1 << 3
## ss_b1_repression: passive repression.
const REPRESSION: int = 1 << 4
## ss_b2_challenge: opens sword_challenge.
const CHALLENGE: int = 1 << 5
## ss_b2_challenge_fortified: Challenge's fortified is 0.05 stronger.
const CHALLENGE_FORTIFIED: int = 1 << 6
## ss_b2_firmness: passive firmness.
const FIRMNESS: int = 1 << 7
## ss_b4_quick_bash: variant shield_bash_2.
const QUICK_BASH: int = 1 << 11
## The first branch up to Challenge (8 points: tier 2 asks 4 in the branch and level 8).
const EIGHT: int = BASH_STUN | SOLID_GUARD | RUSH_KNOCKBACK | HARDNESS | REPRESSION | CHALLENGE \
		| CHALLENGE_FORTIFIED | FIRMNESS
## The passives of the attribute thresholds in the test zone (normalized: the reference build, STR 75, DEX 25 and
## CON 33), in the order the server gives them.
const THRESHOLD_PASSIVES: Array[StringName] = [&"attr_str_25", &"attr_str_75", &"attr_dex_25", &"attr_con_25"]

var _root: Node
var _server_viewport: SubViewport
var _server: ZoneServer
var _client: NetClient
var _viewport: SubViewport
var _port: int = 0
var _request_id: int = 0
var _logs: Array[String] = []


func before_each() -> void:
	_root = Node.new()
	_root.name = "TalentServer"
	tree.root.add_child(_root)


func after_each() -> void:
	if is_instance_valid(_viewport):
		_viewport.free()
	if is_instance_valid(_server_viewport):
		_server_viewport.free()
	_viewport = null
	_server_viewport = null
	_server = null
	_client = null
	_logs.clear()
	_request_id = 0
	if is_instance_valid(_root):
		tree.root.remove_child(_root)
		_root.free()
	_root = null
	await wait_process_frames()


# --- Helpers ----------------------------------------------------------------------------------

func _wait_until(condition: Callable, max_frames: int = WAIT_FRAMES) -> bool:
	for _i: int in max_frames:
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()


func _idle(tick: int, _position: Vector3, yaw: float) -> PlayerInput:
	var input := PlayerInput.new()
	input.tick = tick
	input.look_yaw = yaw
	return input


func _set_script(script: Callable) -> void:
	var brain := CombatFixture.ScriptBrain.new(1)
	brain.script_fn = script
	(_client.get_meta(&"controller") as LocalPlayerController).set_bot(brain)


func _client_combat() -> CombatState:
	return _client.get_character().combat


func _server_combat() -> CombatState:
	return _server.get_registry().get_entity(_client.get_net_id()).get_character().combat


func _player() -> PlayerProgress:
	return _server.get_progress().get_player(_client.get_net_id())


func _combatant() -> Combatant:
	return _server.get_combat().get_combatant(_client.get_net_id())


## Starts the server and one marksman bot and waits until the bow is in hand and the build has arrived on both sides.
func _boot() -> bool:
	_port = NetHarness.free_udp_port()
	_server_viewport = NetHarness.make_world_viewport(_root, "")
	var config := ServerConfig.new()
	config.port = _port
	config.zone_id = ZONE_ID
	config.max_players = 8
	config.debug_commands = true
	_server = NetHarness.start_server(_server_viewport, config)
	if not assert_true(_server != null, "the server starts"):
		return false
	_server.get_progress().log_sink = func(text: String) -> void: _logs.append(text)
	await wait_physics_frames(3)
	_viewport = NetHarness.make_world_viewport(_root, "")
	_client = NetHarness.start_bot(_viewport, _port, NetProtocol.Realm.VARDHEIM, 1, "", "", "", "marksman")
	var entered: bool = await _wait_until(func() -> bool:
		return _client.get_state() == NetClient.State.IN_WORLD and _client.get_inventory().has_inventory())
	if not assert_true(entered, "the client enters with its inventory"):
		return false
	_set_script(_idle)
	var bow: int = CombatCatalog.weapon_id(BOW)
	var in_order: bool = await _wait_until(func() -> bool:
		return _server_combat().weapon_id == bow and _client_combat().weapon_id == bow \
				and _client.get_progress().has_build(), 300)
	return assert_true(in_order, "the bow is in hand and the build arrived on both sides")


## Sends [param build] and waits for the BUILD_STATE that answers it; null if it could not be sent or answered.
func _request(build: ProgressMessages.BuildRequest) -> ProgressMessages.BuildState:
	var id: int = build.request_id
	if not assert_true(_client.send_build_request(build), "the request %d goes out" % id):
		return null
	var answered: bool = await _wait_until(func() -> bool:
		var state: ProgressMessages.BuildState = _client.get_progress().get_build()
		return state != null and state.request_id == id, 300)
	if not assert_true(answered, "the server answers request %d" % id):
		return null
	return _client.get_progress().get_build()


## Stands a Master of the Orders [param distance] metres from the player, on the server only (the test zone has none
## and the reset goes through BUILD_REQUEST, not through a conversation).
func _place_master(distance: float) -> void:
	var marker := ServiceNpcMarker.new()
	marker.npc_tag = &"test_master_of_orders_%d" % roundi(distance * 10.0)
	marker.role = NpcRole.Role.MASTER_OF_ORDERS
	_server_viewport.add_child(marker)
	marker.position = _server.get_registry().get_entity(_client.get_net_id()).get_position() \
			+ Vector3(distance, 0.0, 0.0)
	assert_true(_server._zone_interactions.get_registry().add(marker.to_interactable()),
			"a Master of the Orders stands %d m from the player" % distance)


func _set_talents(family_id: int, mask: int) -> ProgressMessages.BuildState:
	_request_id += 1
	return await _request(ProgressMessages.BuildRequest.set_talents(_request_id, family_id, mask))


func _reset_talents(family_id: int) -> ProgressMessages.BuildState:
	_request_id += 1
	return await _request(ProgressMessages.BuildRequest.reset_talents(_request_id, family_id))


func _set_abilities(family: StringName, picks: PackedInt32Array) -> ProgressMessages.BuildState:
	_request_id += 1
	return await _request(ProgressMessages.BuildRequest.set_abilities(_request_id,
			CombatCatalog.family_id(family), picks))


func _set_mastery(level: int) -> void:
	assert_true(_player().set_mastery_xp(SWORD, MasteryCurve.shared().total_to(level)),
			"the sword and shield is at mastery %d" % level)


func _set_level(level: int) -> void:
	_player().record.xp_total = LevelCurve.shared().total_to(level)
	_player().record.level = level


func _gold() -> int:
	return _player().record.wallets[Currency.Code.GOLD]


func _give_gold(amount: int) -> void:
	assert_eq(_player().gain_currency(Currency.Code.GOLD, amount, EconomyReason.GM_GRANT, 0, 0), amount,
			"the GM grants %d gold" % amount)


func _names(values: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for value: Variant in values:
		out.append(value as StringName)
	return out


func _passive_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for passive: PassiveTicks in _server.get_combat().passives.passives_of(_client.get_net_id()):
		names.append(passive.name)
	return names


func _modifiers_of(ability_name: StringName) -> int:
	return _server.get_combat().modifiers.of_ability(_combatant(), CombatCatalog.ability_id(ability_name)).size()


## Lines logged since index [param from_index] that warn about picks corrected because of the talents.
func _correction_notices(from_index: int) -> int:
	var count: int = 0
	for i: int in range(from_index, _logs.size()):
		if _logs[i].contains("se corrigen"):
			count += 1
	return count


func _assert_client_clean() -> void:
	await wait_physics_frames(30)
	var stats: Dictionary = _client.get_stats()
	assert_eq(stats["unexplained_diffs"], 0, "the client makes no unexplained correction")
	assert_eq(stats["hard_resets"], 0, "nor hard resets")
	assert_eq(stats["malformed_packets"], 0, "nor malformed messages")


# --- Tests ------------------------------------------------------------------------------------

## SET_TALENTS (docs/advancement.md section 7.1 and section 14): the family must have a tree, the character must
## carry its weapon and the mask must be a valid set for the level and the mastery points that only adds nodes.
## The passives and modifiers reach the body; in the middle of an action the request is BUSY.
func test_set_talents_validates_applies_the_tree_and_refuses_while_busy() -> void:
	if not await _boot():
		return
	_set_mastery(1)
	var sword_id: int = CombatCatalog.family_id(SWORD)
	var bow_id: int = CombatCatalog.family_id(BOW)
	assert_true(sword_id > 0 and bow_id > 0 and sword_id != bow_id, "the two weapon families have their ids")
	# Refused without changing anything: an unknown family, family 0, the bow (carried, with no mastery points), two
	# nodes with one mastery point and a bit outside the tree.
	for entry: Array in [[999, BASH_STUN], [0, BASH_STUN], [bow_id, BASH_STUN],
			[sword_id, BASH_STUN | SOLID_GUARD], [sword_id, 1 << 30]]:
		var refused: ProgressMessages.BuildState = await _set_talents(int(entry[0]), int(entry[1]))
		if refused != null:
			assert_eq(refused.code, ProgressMessages.BuildState.Result.INVALID,
					"family %d with mask %d is refused" % [entry[0], entry[1]])
			assert_eq(refused.talents_2, 0, "and the sword and shield reports no talents after family %d" % entry[0])
	assert_eq(_player().record.talents, {}, "the record keeps no talents")
	assert_eq(_server.get_combat().modifiers.has(_client.get_net_id()), false, "and the body has no modifiers")
	# One node of tier 0 with one mastery point: accepted, with its modifier and no passive.
	var applied: ProgressMessages.BuildState = await _set_talents(sword_id, BASH_STUN)
	if applied != null:
		assert_eq(applied.code, ProgressMessages.BuildState.Result.OK, "one node of tier 0 is accepted at mastery 1")
		assert_eq(applied.talents_2, BASH_STUN, "BUILD_STATE carries the mask of the weapon in slot 2")
		assert_eq(applied.talents_1, 0, "and the bow, with no talents of its own, has no mask")
	assert_eq(_player().record.talents.get(SWORD, PackedStringArray()), PackedStringArray(["ss_b0_bash_stun"]),
			"the record keeps the node")
	assert_eq(_modifiers_of(&"shield_bash"), 1, "the body has the modifier of Shield Bash")
	assert_eq(_passive_names(), _names([]) + THRESHOLD_PASSIVES, "and only the passives of the attribute thresholds")
	# Taking a node away is not SET_TALENTS: it is refused and the mask stays.
	var taken: ProgressMessages.BuildState = await _set_talents(sword_id, SOLID_GUARD)
	if taken != null:
		assert_eq(taken.code, ProgressMessages.BuildState.Result.INVALID, "taking the node away is refused")
		assert_eq(taken.talents_2, BASH_STUN, "and the mask stays as it was")
	# In the middle of a light attack (the bow is in hand): BUSY and the mask stays.
	_set_mastery(3)
	var press_at: int = _client.get_prediction().get_predicted_tick() + 10
	_set_script(func(tick: int, position: Vector3, yaw: float) -> PlayerInput:
		var input: PlayerInput = _idle(tick, position, yaw)
		if tick >= press_at and tick < press_at + 3:
			input.buttons = PlayerInput.PRIMARY
		return input)
	var three: int = BASH_STUN | SOLID_GUARD | RUSH_KNOCKBACK
	var busy_at: bool = await _wait_until(func() -> bool:
		return _server_combat().action != CombatState.Action.NONE, 120)
	if assert_true(busy_at, "the bow starts an attack"):
		var busy: ProgressMessages.BuildState = await _set_talents(sword_id, three)
		if busy != null:
			assert_eq(busy.code, ProgressMessages.BuildState.Result.BUSY, "talents cannot change during an action")
			assert_eq(busy.talents_2, BASH_STUN, "and the mask does not change")
	var at_rest: bool = await _wait_until(func() -> bool:
		return _server_combat().action == CombatState.Action.NONE, 300)
	assert_true(at_rest, "the attack ends")
	_set_script(_idle)
	# Once the action is over the three nodes are accepted: they give their passive and their modifiers.
	var added: ProgressMessages.BuildState = await _set_talents(sword_id, three)
	if added != null:
		assert_eq(added.code, ProgressMessages.BuildState.Result.OK, "with the action over the three nodes are accepted")
		assert_eq(added.talents_2, three, "and BUILD_STATE carries the new mask")
	assert_eq(_player().record.talents.get(SWORD, PackedStringArray()),
			PackedStringArray(["ss_b0_bash_stun", "ss_b0_solid_guard", "ss_b1_rush_knockback"]),
			"the record keeps the nodes in wire order")
	assert_eq(_passive_names(), _names([&"solid_guard"]) + THRESHOLD_PASSIVES,
			"Solid Guard gives its passive to the body, with the attribute thresholds'")
	assert_eq(_modifiers_of(&"shield_bash"), 1, "Shield Bash keeps its modifier")
	assert_eq(_modifiers_of(&"shield_rush"), 1, "and Shield Rush receives its own")
	var stats: Dictionary = _server.get_progress().get_stats()
	assert_eq(stats["talents_applied"], 2, "two SET_TALENTS were applied")
	assert_eq(stats["talents_rejected"], 7, "five invalid, the one that takes a node away and the busy one were refused")
	await _assert_client_clean()


## RESET_TALENTS (docs/advancement.md section 7.1, section 8.5 and section 14): only at the Master of the Orders
## (LOCKED with no NPC of that role near and beyond 5 m from one); free below mastery 5 or level 15, charged otherwise
## in gold within a PLAYER operation (RESPEC, ref_kind 8, the family's fingerprint as ref_id); without the gold it is
## refused and nothing changes; a family without talents is answered OK and charged nothing.
func test_reset_talents_is_free_or_charged_in_gold_and_refuses_without_money() -> void:
	if not await _boot():
		return
	var sword_id: int = CombatCatalog.family_id(SWORD)
	var bow_id: int = CombatCatalog.family_id(BOW)
	var two: int = BASH_STUN | SOLID_GUARD
	_set_level(20)
	_set_mastery(5)
	assert_eq(TalentRules.reset_cost(20, 5), 130, "a reset costs 4 x 20 + 10 x 5 = 130 gold")
	# A family without talents: OK, no charge and no operation.
	_give_gold(100)
	var journal_before: int = _player().journal().size()
	var empty: ProgressMessages.BuildState = await _reset_talents(sword_id)
	if empty != null:
		assert_eq(empty.code, ProgressMessages.BuildState.Result.OK, "resetting a tree without talents is accepted")
		assert_eq(empty.talents_2, 0, "and reports no talents")
	assert_eq(_gold(), 100, "and charges nothing")
	assert_eq(_player().journal().size(), journal_before, "and opens no operation")
	# With talents and 100 gold the 130 gold reset is refused and nothing changes.
	var placed: ProgressMessages.BuildState = await _set_talents(sword_id, two)
	if placed != null:
		assert_eq(placed.code, ProgressMessages.BuildState.Result.OK, "two nodes of tier 0 are accepted")
	# Away from the Master of the Orders it is locked: with no NPC of that role and with one 8 m away.
	for distance: float in [0.0, 8.0]:
		if distance > 0.0:
			_place_master(distance)
		var locked: ProgressMessages.BuildState = await _reset_talents(sword_id)
		if locked != null:
			assert_eq(locked.code, ProgressMessages.BuildState.Result.LOCKED,
					"the reset is locked %d m from the Master of the Orders" % distance)
			assert_eq(locked.talents_2, two, "and the talents stay")
		assert_eq(_gold(), 100, "nothing is charged")
		assert_eq(_player().talent_mask(SWORD), two, "and the record keeps the talents")
	_place_master(2.0)
	var poor: ProgressMessages.BuildState = await _reset_talents(sword_id)
	if poor != null:
		assert_eq(poor.code, ProgressMessages.BuildState.Result.INVALID, "without the gold the reset is refused")
		assert_eq(poor.talents_2, two, "and the talents stay")
	assert_eq(_gold(), 100, "the gold is untouched")
	assert_eq(_player().talent_mask(SWORD), two, "the record keeps the talents")
	assert_true(_server.get_combat().modifiers.has(_client.get_net_id()), "and the body keeps their modifiers")
	# With 150 gold the reset is accepted: 130 are charged in a PLAYER operation with the RESPEC entry.
	_give_gold(50)
	var paid: ProgressMessages.BuildState = await _reset_talents(sword_id)
	if paid != null:
		assert_eq(paid.code, ProgressMessages.BuildState.Result.OK, "with 150 gold the reset is accepted")
		assert_eq(paid.talents_2, 0, "and reports no talents")
		assert_eq(paid.picks_2, PackedInt32Array([1, 2, 3]), "and the bar is still the default one")
	assert_eq(_gold(), 20, "130 gold were charged")
	assert_eq(_player().record.talents.has(SWORD), false, "the family leaves the record")
	var ops: Array[EconomyOp] = _player().journal()
	var last: EconomyOp = ops[ops.size() - 1]
	assert_eq(last.kind, EconomyOp.Kind.PLAYER, "the charge is a PLAYER operation")
	if assert_eq(last.ledger.size(), 1, "with one ledger entry"):
		var entry: LedgerEntry = last.ledger[0]
		assert_eq(entry.currency, Currency.Code.GOLD, "in gold")
		assert_eq(entry.delta, -130, "taking 130")
		assert_eq(entry.reason, EconomyReason.RESPEC, "for a respec")
		assert_eq(entry.ref_kind, 8, "referred to the talents (ref_kind 8)")
		assert_eq(entry.ref_id, HandoffTicket.zone_key_of(String(SWORD)), "with the family's fingerprint")
		assert_eq(entry.balance_after, 20, "leaving 20")
	assert_eq(_server.get_combat().modifiers.has(_client.get_net_id()), false, "the body has no modifiers any more")
	assert_eq(_passive_names(), _names([]) + THRESHOLD_PASSIVES,
			"nor passives of the tree: only the attribute thresholds'")
	# Below level 15 the reset is free: no charge and no operation.
	_set_level(14)
	_set_mastery(5)
	assert_eq(TalentRules.reset_cost(14, 5), 0, "free under level 15")
	var placed_again: ProgressMessages.BuildState = await _set_talents(sword_id, two)
	if placed_again != null:
		assert_eq(placed_again.code, ProgressMessages.BuildState.Result.OK, "the two nodes are accepted again")
	var ops_before: int = _player().journal().size()
	var free: ProgressMessages.BuildState = await _reset_talents(sword_id)
	if free != null:
		assert_eq(free.code, ProgressMessages.BuildState.Result.OK, "the free reset is accepted")
		assert_eq(free.talents_2, 0, "and clears the mask")
	assert_eq(_gold(), 20, "no gold was charged")
	assert_eq(_player().journal().size(), ops_before, "and no operation was opened")
	assert_eq(_player().talent_mask(SWORD), 0, "the record has no talents")
	# An unknown family is refused; a family with a tree and no talents is answered OK without touching anything.
	var unknown: ProgressMessages.BuildState = await _reset_talents(999)
	if unknown != null:
		assert_eq(unknown.code, ProgressMessages.BuildState.Result.INVALID, "an unknown family cannot be reset")
	var bow_empty: ProgressMessages.BuildState = await _reset_talents(bow_id)
	if bow_empty != null:
		assert_eq(bow_empty.code, ProgressMessages.BuildState.Result.OK, "the bow, with no talents, is answered OK")
		assert_eq(bow_empty.talents_1, 0, "and its mask is still empty")
	await _assert_client_clean()


## The abilities that the nodes open and the variants (docs/advancement.md section 7.1; INV-17): a pick that is not
## open is refused or corrected, a base ability whose variant is held goes as the variant without being a
## correction, and the bar saved in the record is revalidated and saved back when the talents change.
func test_talents_open_replace_picks_and_the_bar_is_revalidated_when_they_change() -> void:
	if not await _boot():
		return
	var sword_id: int = CombatCatalog.family_id(SWORD)
	_set_level(20)
	_set_mastery(10)
	# The default bar is within the pool with no talents.
	var default_bar: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([1, 2, 3]))
	if default_bar != null:
		assert_eq(default_bar.code, ProgressMessages.BuildState.Result.OK, "the three base picks are accepted without talents")
		assert_eq(default_bar.picks_2, PackedInt32Array([1, 2, 3]), "and reported")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash", "shield_rush", "shield_wall"]),
			"the record keeps the bar")
	# Challenge is still locked with no talents: asking for it corrects it to the default of its slot.
	var locked: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([4, 2, 3]))
	if locked != null:
		assert_eq(locked.code, ProgressMessages.BuildState.Result.OK, "the request is answered")
		assert_eq(locked.picks_2, PackedInt32Array([1, 2, 3]), "the locked Challenge is replaced by Shield Bash")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 1, "one pick was corrected")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash", "shield_rush", "shield_wall"]),
			"and the corrected bar is saved back")
	var logs_at: int = _logs.size()
	# The eight nodes of the branch open Challenge; the bar does not change and nothing is corrected.
	var eight: ProgressMessages.BuildState = await _set_talents(sword_id, EIGHT)
	if eight != null:
		assert_eq(eight.code, ProgressMessages.BuildState.Result.OK, "the eight nodes of the branch are accepted")
		assert_eq(eight.talents_2, EIGHT, "the mask is reported")
		assert_eq(eight.picks_2, PackedInt32Array([1, 2, 3]), "and the bar is untouched")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash", "shield_rush", "shield_wall"]),
			"the bar does not change")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 1, "no pick had to be corrected")
	assert_eq(_correction_notices(logs_at), 0, "and none was warned")
	# Quick Bash turns Shield Bash into its variant: the bar follows it silently, with no correction.
	var logs_variant: int = _logs.size()
	var with_variant: int = EIGHT | QUICK_BASH
	var variant: ProgressMessages.BuildState = await _set_talents(sword_id, with_variant)
	if variant != null:
		assert_eq(variant.code, ProgressMessages.BuildState.Result.OK, "Quick Bash is accepted at level 20 and mastery 10")
		assert_eq(variant.talents_2, with_variant, "the mask is reported")
		assert_eq(variant.picks_2, PackedInt32Array([6, 2, 3]), "Shield Bash goes as its variant shield_bash_2")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash_2", "shield_rush", "shield_wall"]),
			"the record keeps the variant")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 1, "a variant is not a correction")
	assert_eq(_correction_notices(logs_variant), 0, "and it is not warned")
	# Asking for the base ability again lands on its variant.
	var base_again: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([1, 2, 3]))
	if base_again != null:
		assert_eq(base_again.code, ProgressMessages.BuildState.Result.OK, "the base pick is accepted")
		assert_eq(base_again.picks_2, PackedInt32Array([6, 2, 3]), "and goes as its variant")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 1, "still no correction")
	# Challenge is open now: it can be put in the bar.
	var opened: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([4, 2, 3]))
	if opened != null:
		assert_eq(opened.code, ProgressMessages.BuildState.Result.OK, "the unlocked Challenge can be picked")
		assert_eq(opened.picks_2, PackedInt32Array([4, 2, 3]), "and is reported")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["sword_challenge", "shield_rush", "shield_wall"]),
			"the record keeps it")
	# Resetting the tree at the Master of the Orders (180 gold at level 20 and mastery 10) closes Challenge: the bar
	# loses it and the corrected bar is saved back and warned.
	_place_master(2.0)
	_give_gold(180)
	var logs_reset: int = _logs.size()
	var reset: ProgressMessages.BuildState = await _reset_talents(sword_id)
	if reset != null:
		assert_eq(reset.code, ProgressMessages.BuildState.Result.OK, "the reset is accepted")
		assert_eq(reset.talents_2, 0, "and clears the mask")
		assert_eq(reset.picks_2, PackedInt32Array([1, 2, 3]), "Challenge goes back to Shield Bash")
	assert_eq(_gold(), 0, "180 gold were charged")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash", "shield_rush", "shield_wall"]),
			"the corrected bar is saved back")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 2, "one more pick was corrected")
	assert_eq(_correction_notices(logs_reset), 1, "and warned once")
	# A pick that only the talents opened is replaced and counted when it comes in a SET_ABILITIES.
	var logs_picks: int = _logs.size()
	var late: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([4, 2, 3]))
	if late != null:
		assert_eq(late.code, ProgressMessages.BuildState.Result.OK, "the request is answered")
		assert_eq(late.picks_2, PackedInt32Array([1, 2, 3]), "the locked Challenge is replaced by Shield Bash")
	assert_eq(_server.get_progress().get_stats()["ability_picks_corrected"], 3, "and counted")
	assert_eq(_correction_notices(logs_picks), 1, "and warned")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_bash", "shield_rush", "shield_wall"]),
			"the corrected bar is saved back")
	await _assert_client_clean()


## Arrival (after_spawn): the talents of the record reach the body with their passives and modifiers and the
## BUILD_STATE carries the masks. A mask the record holds that is not valid for the level or the mastery, or with
## nodes that are not in the tree, is logged and dropped from the record: the platform would refuse the whole save.
func test_arrival_applies_the_saved_talents_and_drops_an_invalid_mask() -> void:
	if not await _boot():
		return
	_set_mastery(2)
	var two: int = BASH_STUN | SOLID_GUARD
	assert_true(_player().set_talents(SWORD, two), "the record takes two nodes at mastery 2")
	var net_id: int = _client.get_net_id()
	var entity: NetEntity = _server.get_registry().get_entity(net_id)
	var progress: ProgressService = _server.get_progress()
	progress.after_spawn(entity, progress.peer_of(net_id), _server.get_tick())
	var arrived: bool = await _wait_until(func() -> bool:
		var build: ProgressMessages.BuildState = _client.get_progress().get_build()
		return build != null and build.request_id == 0 and build.talents_2 == two, 300)
	if assert_true(arrived, "the BUILD_STATE of the entry carries the saved mask"):
		var build: ProgressMessages.BuildState = _client.get_progress().get_build()
		assert_eq(build.talents_1, 0, "the bow, with no talents of its own, has no mask")
		assert_eq(build.code, ProgressMessages.BuildState.Result.OK, "with OK")
	assert_eq(_passive_names(), _names([&"solid_guard"]) + THRESHOLD_PASSIVES,
			"the passive of the saved nodes reaches the body, with the attribute thresholds'")
	assert_eq(_modifiers_of(&"shield_bash"), 1, "and so does their modifier")
	# A mask that the level and the mastery do not allow (Bastion: tier 4, level 14 and 6 points in the branch).
	_player().record.talents[SWORD] = PackedStringArray(["ss_b4_bastion"])
	var log_at: int = _logs.size()
	progress.after_spawn(entity, progress.peer_of(net_id), _server.get_tick())
	var answered: bool = await _wait_until(func() -> bool:
		var build: ProgressMessages.BuildState = _client.get_progress().get_build()
		return build != null and build.request_id == 0 and build.talents_2 == 0, 300)
	assert_true(answered, "the entry answers again, without the mask")
	assert_eq(_player().record.talents.has(SWORD), false, "the record drops the invalid mask")
	assert_eq(_server.get_combat().modifiers.has(net_id), false, "the body has no modifiers")
	assert_eq(_passive_names(), _names([]) + THRESHOLD_PASSIVES,
			"nor passives of the tree: only the attribute thresholds'")
	var warned: bool = false
	for i: int in range(log_at, _logs.size()):
		if _logs[i].contains("los talentos de sword_shield se descartan") and _logs[i].contains("ss_b4_bastion"):
			warned = true
	assert_true(warned, "the server logs the invalid mask")
	# Nodes that are not in the tree (a tampered claim or an old save) are dropped too.
	_player().record.talents[SWORD] = PackedStringArray(["ss_b0_bash_stun", "ss_b0_not_a_node"])
	progress.after_spawn(entity, progress.peer_of(net_id), _server.get_tick())
	var dropped: bool = await _wait_until(func() -> bool:
		return not _player().record.talents.has(SWORD), 300)
	assert_true(dropped, "the record drops the nodes that are not in the tree")
	assert_eq(_server.get_progress().get_stats()["talents_dropped"], 2, "two masks were dropped")
	await _assert_client_clean()


## The thresholds of the attributes (PRG-17; docs/advancement.md §5): the body carries the passives of every threshold
## its sheet reaches, with and without talents, and they stay when the tree is reset. The test zone is normalized, so
## the sheet is the reference build (STR 75, DEX 25, CON 33).
func test_the_attribute_thresholds_give_their_passives_to_the_body() -> void:
	if not await _boot():
		return
	assert_eq(_passive_names(), _names([]) + THRESHOLD_PASSIVES,
			"on arrival the body has the reference build's thresholds")
	_set_mastery(8)
	_set_level(10)
	var state: ProgressMessages.BuildState = await _set_talents(CombatCatalog.family_id(SWORD), EIGHT)
	if not assert_not_null(state, "SET_TALENTS is answered"):
		return
	assert_eq(state.code, ProgressMessages.BuildState.Result.OK, "with OK")
	var with_tree: Array[StringName] = _passive_names()
	assert_eq(with_tree.size(), 3 + THRESHOLD_PASSIVES.size(), "the three passives of the tree and the thresholds'")
	for passive_name: StringName in [&"solid_guard", &"repression", &"firmness"] + THRESHOLD_PASSIVES:
		assert_true(with_tree.has(passive_name), "the body has %s" % passive_name)
	_place_master(2.0)
	await _reset_talents(CombatCatalog.family_id(SWORD))
	assert_eq(_passive_names(), _names([]) + THRESHOLD_PASSIVES, "and they stay after the reset")
	await _assert_client_clean()
