extends TestCase
## Tests of weapon mastery in the zone (PRG-18; docs/advancement.md §6, §2.2 and §2.3): an NPC kill splits its mastery
## XP between the weapon families by the contribution of each one in the credit window (70/30 gives 70/30), healing
## done to others counts as contribution, a gray NPC gives nothing, war merits give 3 XP each (an objective merit
## goes to the active weapon), the XP stops at the cap, it is saved and comes back with the character, and the owner
## receives it as MASTERY_UPDATE (one per family, at most one every 10 ticks).
## [br][br]
## A network-less [ZoneServer] on the flat zone, with the fake platform ([FakeZonePlatform]) and a transport that
## records what is sent to each peer. Deaths are triggered with the damage ledger already written, as combat leaves it.

const VARDHEIM: int = NetProtocol.Realm.VARDHEIM
const SOLMARCH: int = NetProtocol.Realm.SOLMARCH
## A zone that is not in the world data: it is not normalized, so the real levels are used for the difference.
const WILD_ZONE_ID: String = "hondal_test"
const NOW: int = 1_800_000_000
const KEY_HEX: String = "02b7825be38fdd5396a4a058286884eaf93a9df85b874f78b4010a76103fb858"
const SWORD: StringName = &"sword_shield"
const BOW: StringName = &"bow"


## A transport that connects nothing and records what the server sends to each peer (excluding SNAPSHOTs).
class RecordingTransport:
	extends NetTransport

	## peer_id -> [bytes, …] in order.
	var sent: Dictionary[int, Array] = {}

	func send(peer_id: int, _channel: int, bytes: PackedByteArray) -> Error:
		if NetMessages.peek_type(bytes) == NetProtocol.MSG_SNAPSHOT:
			return OK
		if not sent.has(peer_id):
			sent[peer_id] = []
		sent[peer_id].append(bytes)
		return OK


var _viewport: SubViewport = null
var _world: Node3D = null
var _server: ZoneServer = null
var _platform: FakeZonePlatform = null
var _recorder: RecordingTransport = null
var _stepper: FortressFixture.Stepper = null


func after_each() -> void:
	if is_instance_valid(_stepper):
		_stepper.get_parent().remove_child(_stepper)
		_stepper.free()
	if is_instance_valid(_server):
		_server._transport = null
		_server.get_parent().remove_child(_server)
		_server.free()
	if is_instance_valid(_recorder):
		_recorder.free()
	if is_instance_valid(_viewport):
		_viewport.queue_free()
	_stepper = null
	_server = null
	_recorder = null
	_platform = null
	_viewport = null
	_world = null
	await wait_process_frames()


# --- Setup ------------------------------------------------------------------------------------

## The flat zone and the network-less server with the fake platform (its clock at [constant NOW]). [param zone_id]
## is the zone the server says it is: [code]test_world[/code] is normalized, [constant WILD_ZONE_ID] is not.
func _start(zone_id: String = "test_world") -> bool:
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(64, 64)
	tree.root.add_child(_viewport)
	_world = ZoneFixture.build_flat_zone(_viewport)
	var config := ServerConfig.new()
	config.zone_id = zone_id
	config.max_players = 16
	config.no_dummies = true
	config.no_npcs = true
	var keys: Dictionary[int, PackedByteArray] = {2: KEY_HEX.hex_decode()}
	config.platform_url = "http://fake"
	config.save_interval_s = 600
	_platform = FakeZonePlatform.new()
	_platform.name = "Platform"
	_platform.log_sink = func(_text: String) -> void: pass
	_platform.fake_now_unix = NOW
	_viewport.add_child(_platform)
	_server = ZoneServer.new()
	_server.name = "ZoneServer"
	_server.log_enabled = false
	_viewport.add_child(_server)
	await wait_physics_frames(3)
	var finished: Array = []
	_platform.startup_finished.connect(func(ok: bool, error: String) -> void: finished.append([ok, error]))
	_platform.start(config, {"token": "token", "ticket_keys": keys})
	for _i: int in 120:
		if not finished.is_empty():
			break
		await wait_process_frames()
	if not assert_eq(finished, [[true, ""]], "the fake platform starts"):
		return false
	var tickets := TicketAuthProvider.new(_platform, config.world_id, config.zone_id, config.channel, keys)
	tickets.log_sink = func(_text: String) -> void: pass
	if not assert_eq(_server.start(config, _world, null, tickets, _platform), OK, "the server starts"):
		return false
	_progress().log_sink = func(_text: String) -> void: pass
	_server.set_physics_process(false)
	_recorder = RecordingTransport.new()
	_server._transport = _recorder
	_stepper = FortressFixture.Stepper.new()
	_stepper.server = _server
	_viewport.add_child(_stepper)
	_platform.go_live()
	return await _advance_until(func() -> bool: return _progress().get_ids().available() > 0)


func _progress() -> ProgressService:
	return _server.get_progress()


func _advance(ticks: int) -> void:
	_stepper.remaining += ticks
	while _stepper.remaining > 0:
		await tree.physics_frame


func _advance_until(condition: Callable, max_ticks: int = 600) -> bool:
	var elapsed: int = 0
	while elapsed < max_ticks:
		if condition.call():
			return true
		await _advance(2)
		await wait_process_frames()
		elapsed += 2
	return bool(condition.call())


## Registers character [param character_id] of [param realm] on the fake platform and has it join like a real join.
func _join(peer_id: int, character_id: int, realm: int) -> ServerPeer:
	_platform.add_character(character_id, character_id * 10, &"player", realm, {})
	var answer: Array = _platform._claim_answer({"character_id": str(character_id), "ticket_id": "1"})
	var claimed: ClaimedCharacter = ClaimedCharacter.from_claim(JSON.parse_string(JSON.stringify(answer[1])))
	var peer := ServerPeer.new(peer_id)
	peer.state = ServerPeer.State.LOADING
	peer.realm = claimed.realm
	peer.display_name = claimed.display_name
	peer.loading_since_tick = _server.get_tick()
	_server._peers[peer_id] = peer
	peer.claimed = claimed
	assert_true(_progress().prepare(peer_id, claimed), "the record is prepared")
	_server._pending_ready.append(peer_id)
	await _advance(1)
	assert_not_null(peer.entity, "peer %d enters the world" % peer_id)
	return peer


## [param peer] leaves (like a CLIENT_LEAVE) and waits for the platform to answer its final save.
func _leave(peer: ServerPeer) -> void:
	var saves_before: int = _platform.sent(PlatformEvent.KIND_SAVE).size()
	_server._mark_leaving(peer)
	await _advance(1)
	await _advance_until(func() -> bool:
		return _platform.sent(PlatformEvent.KIND_SAVE).size() > saves_before \
				and _server.get_saver().pending_count() == 0)
	_server._peers.erase(peer.peer_id)


## An NPC of definition [param id] standing still.
func _npc(id: StringName) -> int:
	var definition: NpcDefinition = NpcCatalog.get_definition(id)
	return _server.add_npc(NpcBrain.new(NpcBrain.Mode.STILL), definition.display_name, RealmCatalog.NEUTRAL_CODE,
			Vector3(0.0, 0.0, 10.0), 0.0, false, definition)


## Kills [param victim] on the current tick with [param hits] already written in its damage ledger
## ([code][[attacker, amount, family], …][/code]) and [param killer] as the author (0 = the environment).
func _kill(victim: int, killer: int, hits: Array) -> void:
	var combatant: Combatant = _server.get_combat().get_combatant(victim)
	var tick: int = _server.get_tick()
	for hit: Array in hits:
		combatant.ledger.record(tick, int(hit[0]), int(hit[1]), hit[2])
	_server.get_combat()._die(combatant, tick, killer, 0)


func _player(peer: ServerPeer) -> PlayerProgress:
	return _progress().get_player(peer.entity.net_id)


## Family of the weapon [param peer] has active.
func _active_family(peer: ServerPeer) -> StringName:
	var combatant: Combatant = _server.get_combat().get_combatant(peer.entity.net_id)
	return CombatCatalog.family_of(combatant.get_character().combat.weapon_id)


func _mastery(peer: ServerPeer) -> Dictionary[StringName, int]:
	return _player(peer).record.masteries


## The MASTERY_UPDATEs sent to [param peer_id], decoded.
func _mastery_updates(peer_id: int) -> Array[ProgressMessages.MasteryUpdate]:
	var found: Array[ProgressMessages.MasteryUpdate] = []
	for bytes: PackedByteArray in _recorder.sent.get(peer_id, []):
		if NetMessages.peek_type(bytes) == NetProtocol.MSG_MASTERY_UPDATE:
			var update: ProgressMessages.MasteryUpdate = ProgressMessages.MasteryUpdate.decode(bytes)
			if update != null:
				found.append(update)
	return found


## family → [level, xp_in_level, xp_to_next, gained] of the last MASTERY_UPDATE of each family sent to [param peer_id].
func _last_updates(peer_id: int) -> Dictionary[StringName, Array]:
	var result: Dictionary[StringName, Array] = {}
	for update: ProgressMessages.MasteryUpdate in _mastery_updates(peer_id):
		result[CombatCatalog.family_name(update.family)] = [update.level, update.xp_in_level, update.xp_to_next,
				update.gained]
	return result


# --- Tests ------------------------------------------------------------------------------------

func test_an_npc_kill_splits_the_mastery_by_contribution_70_30() -> void:
	if not await _start():
		return
	var ana: ServerPeer = await _join(1, 101, VARDHEIM)
	if ana == null or ana.entity == null:
		return
	var ana_id: int = ana.entity.net_id
	var definition: NpcDefinition = NpcCatalog.get_definition(&"hollow")
	var total: int = MasteryRules.npc_xp(definition.rank, 0)
	assert_eq(total, XpTables.shared().npc_rank_mastery[definition.rank], "a normalized zone: no level difference")
	var hollow: int = _npc(&"hollow")
	# 70 % of the damage with the sword and shield, 30 % with the bow.
	_kill(hollow, ana_id, [[ana_id, 700, SWORD], [ana_id, 300, BOW]])
	assert_eq(_mastery(ana), {SWORD: total * 7 / 10, BOW: total * 3 / 10}, "70/30 of %d" % total)
	# A second kill with only one family: it takes everything.
	var guard: int = _npc(&"realm_guard")
	var guard_total: int = MasteryRules.npc_xp(NpcCatalog.get_definition(&"realm_guard").rank, 0)
	_kill(guard, ana_id, [[ana_id, 1000, BOW]])
	assert_eq(_mastery(ana), {SWORD: total * 7 / 10, BOW: total * 3 / 10 + guard_total}, "the bow alone takes it all")
	# The owner is told: one MASTERY_UPDATE per family and flush, with what each gained.
	await _advance(12)
	var last: Dictionary[StringName, Array] = _last_updates(1)
	assert_eq(last[SWORD], [MasteryRules.level_for(total * 7 / 10), MasteryRules.xp_in_level(total * 7 / 10),
			MasteryRules.xp_to_next(MasteryRules.level_for(total * 7 / 10)), total * 7 / 10], "the sword and shield")
	assert_eq(last[BOW][3], total * 3 / 10 + guard_total, "the bow, with the two kills summed")
	assert_eq(_mastery_updates(1).size(), 4, "the initial state of the two equipped families and one update per family in the flush")
	# The first messages are the initial state on entry (gained 0).
	for update: ProgressMessages.MasteryUpdate in _mastery_updates(1).slice(0, 2):
		assert_eq([update.gained, update.level], [0, 0], "on entry: nothing gained yet")


func test_healing_counts_as_contribution() -> void:
	if not await _start():
		return
	var ana: ServerPeer = await _join(1, 101, VARDHEIM)
	if ana == null or ana.entity == null:
		return
	var ana_id: int = ana.entity.net_id
	var definition: NpcDefinition = NpcCatalog.get_definition(&"hollow")
	var total: int = MasteryRules.npc_xp(definition.rank, 0)
	var tick: int = _server.get_tick()
	# 70 % of the damage with the sword and shield; no damage with the bow, but 30 % of healing done to others with it.
	var ledger := DamageLedger.new(999)
	ledger.record(tick, ana_id, 700, SWORD)
	_server.get_combat().get_combatant(ana_id).ledger.record_healing(tick, 300, BOW)
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 0, ledger)
	assert_eq(_mastery(ana), {SWORD: total * 7 / 10, BOW: total * 3 / 10}, "healing is contribution: 70/30")
	# Healing oneself does not count: with no contribution at all, the active weapon's family takes it.
	var alone := DamageLedger.new(999)
	alone.record(tick, ana_id, 1000, SWORD)
	_server.get_combat().get_combatant(ana_id).ledger.clear()
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 0, alone)
	assert_eq(_mastery(ana)[SWORD], total * 7 / 10 + total, "the active weapon takes what is not split")
	# Without a ledger there is no mastery at all (a caller that does not credit it).
	var before: Dictionary[StringName, int] = _mastery(ana).duplicate()
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 0)
	assert_eq(_mastery(ana), before, "no ledger, no mastery")


func test_the_level_difference_and_gray_enemies() -> void:
	if not await _start(WILD_ZONE_ID):
		return
	var ana: ServerPeer = await _join(1, 101, VARDHEIM)
	if ana == null or ana.entity == null:
		return
	var ana_id: int = ana.entity.net_id
	var definition: NpcDefinition = NpcCatalog.get_definition(&"hollow")
	var base: int = MasteryRules.npc_xp(definition.rank, 0)
	assert_eq(base, XpTables.shared().npc_rank_mastery[definition.rank], "the rank's value at the same level")
	var tick: int = _server.get_tick()
	var ledger := DamageLedger.new(999)
	ledger.record(tick, ana_id, 1000, BOW)
	# Ana is level 1: an NPC 5 levels above her gives ×1.20.
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 6, ledger)
	assert_eq(_mastery(ana), {BOW: base * 12 / 10}, "5 levels above: ×1.20")
	# At level 20 (with the XP that level takes, I8), an NPC of level 12 (8 below) is gray: nothing.
	_player(ana).record.xp_total = LevelCurve.shared().total_to(20)
	_player(ana).record.level = 20
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 12, ledger)
	assert_eq(_mastery(ana), {BOW: base * 12 / 10}, "8 levels below: gray, no mastery")
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 5, ledger)
	assert_eq(_mastery(ana), {BOW: base * 12 / 10}, "far below: still gray")
	# 7 levels below is not gray: ×0.40.
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 13, ledger)
	assert_eq(_mastery(ana), {BOW: base * 12 / 10 + base * 4 / 10}, "7 levels below: ×0.40")
	# Each rank has its own value: the captain's, at the same level.
	var captain: NpcDefinition = NpcCatalog.get_definition(&"ford_captain")
	_progress().on_npc_killed(captain, PackedInt32Array([ana_id]), tick, 20, ledger)
	assert_eq(_mastery(ana), {BOW: base * 16 / 10 + MasteryRules.npc_xp(captain.rank, 0)},
			"the captain at the same level")


func test_war_merits_give_mastery_and_objective_merits_go_to_the_active_weapon() -> void:
	if not await _start():
		return
	var ana: ServerPeer = await _join(1, 101, VARDHEIM)
	var bruno: ServerPeer = await _join(2, 102, SOLMARCH)
	if ana == null or ana.entity == null or bruno.entity == null:
		return
	var ana_id: int = ana.entity.net_id
	# A PvP kill: 10 merits (30 XP), split by the damage dealt to the victim.
	_kill(bruno.entity.net_id, ana_id, [[ana_id, 700, SWORD], [ana_id, 300, BOW]])
	assert_eq(_mastery(ana), {SWORD: 21, BOW: 9}, "10 merits: 30 XP, 70/30")
	# An objective merit has no victim: the active weapon's family takes it.
	var active: StringName = _active_family(ana)
	var expected: Dictionary[StringName, int] = {SWORD: 21, BOW: 9}
	expected[active] += 6
	_progress().on_merits(ana_id, 2, EconomyReason.OBJECTIVE, 0, _server.get_tick())
	assert_eq(_mastery(ana), expected, "2 objective merits: 6 XP for the active weapon (%s)" % active)
	# Killing an NPC or a fake player gives no merits and so no mastery either.
	var fake: int = _server.add_fake_player(CombatFixture.ScriptBrain.new(1), SOLMARCH)
	_kill(fake, ana_id, [[ana_id, 1000, BOW]])
	assert_eq(_mastery(ana), expected, "a fake player gives nothing")


func test_mastery_stops_at_the_cap_and_comes_back_with_the_character() -> void:
	if not await _start():
		return
	var ana: ServerPeer = await _join(1, 101, VARDHEIM)
	if ana == null or ana.entity == null:
		return
	var ana_id: int = ana.entity.net_id
	var definition: NpcDefinition = NpcCatalog.get_definition(&"hollow")
	var total: int = MasteryRules.npc_xp(definition.rank, 0)
	var cap: int = MasteryRules.total_xp()
	assert_true(_player(ana).set_mastery_xp(BOW, cap - 4), "a GM leaves the bow 4 XP from the cap")
	assert_false(_player(ana).set_mastery_xp(BOW, cap + 1), "beyond the curve it is refused")
	assert_eq(MasteryRules.level_for(cap - 4), 19, "4 XP short of the cap: still level 19")
	var tick: int = _server.get_tick()
	var ledger := DamageLedger.new(999)
	ledger.record(tick, ana_id, 1000, BOW)
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 0, ledger)
	assert_eq(_mastery(ana)[BOW], cap, "only what fits is applied")
	_progress().on_npc_killed(definition, PackedInt32Array([ana_id]), tick, 0, ledger)
	assert_eq(_mastery(ana)[BOW], cap, "at the cap the XP is discarded")
	# It is saved with the character and comes back on the next entry, with its initial MASTERY_UPDATE.
	var sword_xp: int = 5580
	assert_true(_player(ana).set_mastery_xp(SWORD, sword_xp), "a GM sets the sword and shield at level 10")
	await _leave(ana)
	var saved: Dictionary = _platform.applied(101).get("progress", {})
	assert_eq(saved.get("masteries", []).map(func(m: Dictionary) -> Array: return [m["family"], int(m["xp"])]),
			[["bow", cap], ["sword_shield", sword_xp]], "the save carries both families")
	var again: ServerPeer = await _join(1, 101, VARDHEIM)
	if again == null or again.entity == null:
		return
	assert_eq(_mastery(again), {BOW: cap, SWORD: sword_xp}, "and it comes back identical")
	var last: Dictionary[StringName, Array] = _last_updates(1)
	assert_eq([last[BOW][0], last[BOW][1], last[BOW][2], last[BOW][3]], [20, 0, 0, 0], "the bow: level 20, nothing gained")
	assert_eq([last[SWORD][0], last[SWORD][3]], [10, 0], "the sword and shield: level 10")
