extends TestCase
## Ability loadout over the network (CMB-45; docs/abilities.md §3.1 and §5.7): a real [ZoneServer] and one real
## [NetClient] over ENet, with the marksman template (bow and sword and shield). Changing the picks of a bar with
## BUILD_REQUEST SET_ABILITIES and swapping weapons with Q, always out of combat, ends with the client's state
## equal to the server's and with no unexplained prediction correction; the picks travel in `CombatState` v6 (the
## own state of the snapshots) and in LOADOUT v2; an invalid request is refused and changes nothing; and the
## record keeps the chosen abilities, which come back on the next entry.

const ZONE_ID: String = "test_world"
const WAIT_FRAMES: int = 900
const SWORD: StringName = &"sword_shield"
const BOW: StringName = &"bow"

var _root: Node
var _server_viewport: SubViewport
var _server: ZoneServer
var _client: NetClient
var _viewport: SubViewport
var _port: int = 0
var _request_id: int = 0


func before_each() -> void:
	_root = Node.new()
	_root.name = "AbilityLoadoutNet"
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
	if is_instance_valid(_root):
		tree.root.remove_child(_root)
		_root.free()
	_root = null
	await wait_process_frames()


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


## Sends SET_ABILITIES for [param family] with [param picks] and waits for the BUILD_STATE that answers it.
func _set_abilities(family: StringName, picks: PackedInt32Array) -> ProgressMessages.BuildState:
	_request_id += 1
	var id: int = _request_id
	if not assert_true(_client.send_build_request(ProgressMessages.BuildRequest.set_abilities(id,
			CombatCatalog.family_id(family), picks)), "the request %d goes out" % id):
		return null
	var answered: bool = await _wait_until(func() -> bool:
		var build: ProgressMessages.BuildState = _client.get_progress().get_build()
		return build != null and build.request_id == id, 300)
	if not assert_true(answered, "the server answers request %d" % id):
		return null
	return _client.get_progress().get_build()


func test_picks_and_weapon_swaps_predict_without_unexplained_corrections() -> void:
	_port = NetHarness.free_udp_port()
	_server_viewport = NetHarness.make_world_viewport(_root, "")
	var config := ServerConfig.new()
	config.port = _port
	config.zone_id = ZONE_ID
	config.max_players = 8
	config.debug_commands = true
	_server = NetHarness.start_server(_server_viewport, config)
	if not assert_true(_server != null, "the server starts"):
		return
	_server.get_progress().log_sink = func(_text: String) -> void: pass
	await wait_physics_frames(3)
	_viewport = NetHarness.make_world_viewport(_root, "")
	_client = NetHarness.start_bot(_viewport, _port, NetProtocol.Realm.VARDHEIM, 1, "", "", "", "marksman")
	var entered: bool = await _wait_until(func() -> bool:
		return _client.get_state() == NetClient.State.IN_WORLD and _client.get_inventory().has_inventory())
	if not assert_true(entered, "the client enters with its inventory"):
		return
	_set_script(_idle)
	var sword: int = CombatCatalog.weapon_id(SWORD)
	var bow: int = CombatCatalog.weapon_id(BOW)
	# The marksman template: the bow in hand and the sword and shield in the other slot, both with their default bar.
	var in_order: bool = await _wait_until(func() -> bool:
		return _server_combat().weapon_id == bow and _client_combat().weapon_id == bow, 300)
	if not assert_true(in_order, "the bow is in hand on both sides"):
		return
	assert_eq([_client_combat().pick(0), _client_combat().pick(1), _client_combat().pick(2)], [1, 2, 3],
			"the default bar of the bow")
	assert_eq([_client_combat().pick(3), _client_combat().pick(4), _client_combat().pick(5)], [1, 2, 3],
			"and of the sword and shield")
	var before: Dictionary = _client.get_stats()

	# --- The picks of the sword and shield (the other weapon): the pool's third ability first. ---------------
	var answer: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([3, 1, 2]))
	if answer != null:
		assert_eq(answer.code, ProgressMessages.BuildState.Result.OK, "the server accepts three distinct picks of the pool")
		assert_eq(answer.picks_2, PackedInt32Array([3, 1, 2]), "BUILD_STATE carries the bar of the weapon in slot 2")
		assert_eq(answer.picks_1, PackedInt32Array([1, 2, 3]), "and the default bar of the one in slot 1")
	var picked: bool = await _wait_until(func() -> bool:
		var combat: CombatState = _client_combat()
		return combat.pick(3) == 3 and combat.pick(4) == 1 and combat.pick(5) == 2, 300)
	assert_true(picked, "the client's state carries the new picks of the other weapon")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_wall", "shield_bash", "shield_rush"]),
			"the record keeps the chosen abilities, in order")
	var state_picked: bool = await _wait_until(func() -> bool:
		var combat: CombatState = _server_combat()
		return combat.pick(3) == 3 and combat.pick(4) == 1 and combat.pick(5) == 2, 300)
	assert_true(state_picked, "and so does the server's")

	# --- Invalid requests are refused and change nothing. ------------------------------------------------------
	var outside: int = CombatCatalog.ability_pool(sword).size() + 1
	for bad: PackedInt32Array in [PackedInt32Array([1, 1, 2]), PackedInt32Array([1, 2, outside]), PackedInt32Array([0, 1, 2])]:
		var refused: ProgressMessages.BuildState = await _set_abilities(SWORD, bad)
		if refused != null:
			assert_eq(refused.code, ProgressMessages.BuildState.Result.INVALID, "%s is refused" % [bad])
	var other_family: ProgressMessages.BuildState = await _set_abilities(&"hatchet", PackedInt32Array([1, 2, 3]))
	if other_family != null:
		assert_eq(other_family.code, ProgressMessages.BuildState.Result.INVALID, "a family it does not carry is refused")
	assert_eq([_server_combat().pick(3), _server_combat().pick(4), _server_combat().pick(5)], [3, 1, 2],
			"the picks are still the accepted ones")
	assert_eq(_player().loadout(SWORD), PackedStringArray(["shield_wall", "shield_bash", "shield_rush"]),
			"and so is the record")

	# --- Q: the sword and shield goes to hand with its picks, and the bow's go to the other slot. ---------------
	var swap_at: int = _client.get_prediction().get_predicted_tick() + 10
	_set_script(func(tick: int, position: Vector3, yaw: float) -> PlayerInput:
		var input: PlayerInput = _idle(tick, position, yaw)
		if tick >= swap_at and tick < swap_at + 2:
			input.buttons = PlayerInput.SWAP_WEAPON
		return input)
	var swapped: bool = await _wait_until(func() -> bool:
		return _server_combat().weapon_id == sword and _client_combat().weapon_id == sword, 300)
	if assert_true(swapped, "the sword and shield is in hand on both sides"):
		var combat: CombatState = _client_combat()
		assert_eq([combat.pick(0), combat.pick(1), combat.pick(2)], [3, 1, 2], "its picks came with it")
		assert_eq([combat.pick(3), combat.pick(4), combat.pick(5)], [1, 2, 3], "and the bow's went to the other slot")
	# The bar's first slot is now the pool's third ability (the shield wall).
	assert_eq(AbilityRules.bar_ability_id(_client_combat(), CombatCatalog.weapon(sword), 0),
			CombatCatalog.ability_id(&"shield_wall"), "slot 1 is the shield wall")
	# Changing the picks of the weapon in hand, now the active one (the swap action has to be over: BUSY otherwise).
	var at_rest: bool = await _wait_until(func() -> bool:
		return _server_combat().action == CombatState.Action.NONE, 300)
	assert_true(at_rest, "the swap ends")
	var again: ProgressMessages.BuildState = await _set_abilities(SWORD, PackedInt32Array([2, 3, 1]))
	if again != null:
		assert_eq(again.code, ProgressMessages.BuildState.Result.OK, "the bar of the weapon in hand can be changed")
	var active_picked: bool = await _wait_until(func() -> bool:
		var now: CombatState = _client_combat()
		return now.pick(0) == 2 and now.pick(1) == 3 and now.pick(2) == 1, 300)
	assert_true(active_picked, "and the client's state carries them")
	_set_script(_idle)

	# --- No unexplained correction. -----------------------------------------------------------------------------
	await wait_physics_frames(30)
	var stats: Dictionary = _client.get_stats()
	assert_eq(stats["unexplained_diffs"], 0, "the client predicts the swaps and the imposed picks without unexplained failures")
	assert_eq(stats["hard_resets"], 0, "nor hard resets")
	assert_eq(stats["malformed_packets"], 0, "nor malformed messages")
	print("[loadout] diffs %d -> %d, corrections %d -> %d" % [before["diffs"], stats["diffs"],
			before["corrections"], stats["corrections"]])
