class_name TreeEfficacy
extends RefCounted
## Measures with the server how much a talent tree raises the efficacy of a character (PRG-51; docs/advancement.md §7.1
## and §10.1). E = DPS × effective health, so the figure is the product of two ratios between a body with the tree's
## 20 points and the same body without them: how long it takes to deal a fixed damage (offense) and how much damage
## it takes in a fixed time (defense):
## [br]- [b]offense[/b]: the seconds a body that plays a fixed rotation with the kit ([RotationBrain], without
##   randomness: the same script with and without the tree, so the difference is the tree's alone) takes to deal
##   [constant OFFENSE_DAMAGE] to a rival that does not defend, with the rival's health held at 100 % for the first
##   [constant OFFENSE_FULL_SHARE] of that damage and at [constant OFFENSE_HURT_FRACTION] for the rest (so that the
##   nodes that ask for a hurt target count). The bow is measured with its two rotations (full drawn shots and
##   quick shots): the figure is the best time with the tree against the best without it;
## [br]- [b]defense[/b]: the damage a rival that does not defend takes from an attacker that only attacks in two
##   windows of [constant DEFENSE_SECONDS], with its health held at 100 % and then at 20 % (so that what it takes
##   depends on its talents alone).
## [br][br]
## The 20 points are four canonical builds of a tree, by the branch of the capstone: the 11 nodes of rows 0-3 of the
## branch, its capstone and the 8 of rows 0-2 of the other (wide); and the 14 of rows 0-4, its capstone and the 5 of
## rows 0-1 of the other (deep). The bar is the one a player would carry: the abilities that the A nodes open in
## place of the base ones they replace and the variant of a V node in place of its base. The rotation casts every
## ability as soon as it is ready and never blocks, dodges, parries or moves, so a node that asks for one does not
## count and an ability that deals less than the blows it replaces costs it: the figure is a lower bound of the
## optimum that the veteran bot of PRG-31 will measure. Nothing here is random, so the figure is the same on every
## run. Tools ([code]tools/combat_balance.gd --trees=all[/code]) and tests.

## Largest raise of efficacy that a tree may give (docs/advancement.md §7.1).
const BUDGET: float = 0.08
## Damage that the offense measurement asks the body to deal: the time it takes is the figure. It is long enough (a
## fight of about 45 s) for the opening to matter little.
const OFFENSE_DAMAGE: float = 6000.0
## Share of that damage dealt while the rival's health is held at 100 % (the rest, at
## [constant OFFENSE_HURT_FRACTION]).
const OFFENSE_FULL_SHARE: float = 0.7
## Fraction of the rival's health while the last part of that damage is dealt (under the 30 % and 35 % of the nodes
## that ask for a hurt target).
const OFFENSE_HURT_FRACTION: float = 0.25
## Ticks before the clock of the offense measurement starts (the bodies settle and the attacker reaches its rival).
const OFFENSE_WARMUP_TICKS: int = 60
## Seconds after which an offense measurement that has not dealt the damage is a failed measurement.
const TIMEOUT_S: float = 120.0
## Factor by which the rival's maximum health is multiplied in the measurements: its health is held at a fraction of
## it (what the nodes ask for), but no single blow brings it down and cuts the window short.
const RIVAL_HEALTH_SCALE: int = 100
## Seconds of each of the two windows of the defense measurement.
const DEFENSE_SECONDS: float = 10.0
## Ticks before each window of the defense measurement starts to count (the attacker's first blow).
const DEFENSE_WARMUP_TICKS: int = 30
## Distance (m) between the two at the start.
const DISTANCE: float = 4.0
## Distance (m) between the two when the family is ranged: the bot of the kit swaps to the sword up close, and the
## talents of the bow only count with the bow in hand.
const RANGED_DISTANCE: float = 20.0
## Zone of the measurements (no safe zones or terrain).
const ZONE_ID: String = "test_world"
const VARDHEIM: int = NetProtocol.Realm.VARDHEIM
const SOLMARCH: int = NetProtocol.Realm.SOLMARCH

var _tree: SceneTree
var _world: Node3D = null
var _server: ZoneServer = null
var _events: Array[NetMessages.EntityEvent] = []


## A bot that only attacks: the primary button tapped every other tick (an attack starts with a new press). In melee
## it faces its rival ([member target]) and walks up to it when it is out of reach; the archer keeps the look it was
## given (the lead of its shot) and stands still.
class ScriptedAttacker:
	extends BotBrain

	var look_yaw: float = 0.0
	var look_pitch: float = 0.0
	var target: NetEntity = null
	## true: it turns to face its rival and approaches it (melee); false: it keeps the look it was given.
	var face_target: bool = true

	func next_input(tick: int, position: Vector3, _yaw: float) -> PlayerInput:
		var input := PlayerInput.new()
		input.tick = tick
		input.look_yaw = look_yaw
		input.look_pitch = look_pitch
		input.buttons = PlayerInput.PRIMARY if tick % 2 == 0 else 0
		if face_target and target != null and is_instance_valid(target):
			var to_target: Vector3 = target.get_position() - position
			to_target.y = 0.0
			input.look_yaw = _yaw_toward(to_target, look_yaw)
			if to_target.length() > COMBAT_ATTACK_DISTANCE:
				input.move = Vector2(0.0, 1.0)
		return input


## A rival that does not defend but does what anyone does without thinking: it looks at whoever attacks it
## ([member target]), so that a blow from behind only counts when it would in a duel. The measurement also turns it
## toward its attacker on every tick ([method TreeEfficacy._face]), so that what is measured are the nodes and not
## where the two happen to stand.
class WatchfulRival:
	extends BotBrain

	var target: NetEntity = null

	func next_input(tick: int, position: Vector3, yaw: float) -> PlayerInput:
		var input := PlayerInput.new()
		input.tick = tick
		input.look_yaw = yaw
		if target != null and is_instance_valid(target):
			var to_target: Vector3 = target.get_position() - position
			to_target.y = 0.0
			input.look_yaw = _yaw_toward(to_target, yaw)
		return input


## A kit that plays a fixed rotation, without randomness: a [BotBrain] with the kit (it approaches, aims, drinks
## and swaps weapon like the phase 4 one) whose decisions are replaced by a script that is the same with and
## without the tree. In melee: a ready short strike (or the charge, when the rival is at its range) as soon as the
## action lets it start and, otherwise, the light attack of the chain pressed [constant LINK_TICKS] before the
## previous one ends. With the bow: a ready shot ability and, otherwise, a full drawn shot ([member drawn]) or a
## quick shot. It never blocks, dodges or moves sideways, and the archer stands still.
class RotationBrain:
	extends BotBrain

	## Ticks before the end of a light attack at which the next one is pressed (it chains the combo).
	const LINK_TICKS: int = 4

	## true: the bow shoots full drawn shots; false: quick shots (the two rotations of the bow).
	var drawn: bool = true

	func _gap() -> int:
		return 0

	func _decide_melee_action(tick: int, state: CombatState, distance: float) -> void:
		var slots: Dictionary[int, int] = _ready_roles(state, tick)
		if slots.has(KitRole.GAP_CLOSER) and distance >= KIT_GAP_CLOSER_RANGE.x \
				and distance <= KIT_GAP_CLOSER_RANGE.y:
			_use_ability(tick, state, slots[KitRole.GAP_CLOSER])
			return
		if distance > COMBAT_ENGAGE_DISTANCE:
			return
		if slots.has(KitRole.CLOSE) and distance <= KIT_CLOSE_DISTANCE:
			_use_ability(tick, state, slots[KitRole.CLOSE])
			return
		var weapon: WeaponTicks = CombatCatalog.weapon(state.weapon_id)
		var light: AttackTicks = CombatCatalog.attack(
				weapon.light_ids[clampi(state.combo_step, 0, weapon.light_ids.size() - 1)])
		_tap(tick, PlayerInput.PRIMARY, light.total_ticks - LINK_TICKS)
		_count(&"light")

	func _decide_bow_action(tick: int, state: CombatState, _distance: float) -> void:
		var shots: Array[int] = _ready_shot_slots(state, tick)
		if not shots.is_empty():
			_use_ability(tick, state, shots[0])
			return
		var data: CombatTables = CombatCatalog.tables()
		var weapon: WeaponTicks = data.weapon(state.weapon_id)
		var light: AttackTicks = data.attack(weapon.light_ids[0])
		var heavy: AttackTicks = data.attack(weapon.heavy_id)
		if drawn and heavy != null:
			var held: int = heavy.charge_max_ticks
			_hold(tick, PlayerInput.PRIMARY, held, &"draw")
			_next_decision_tick = tick + held + heavy.total_ticks
			var launch: ProjectileLaunch = ProjectileLaunch.for_attack(heavy, held)
			_set_aim(launch.speed if launch != null else heavy.projectile_speed_mps, heavy.projectile_id)
			_count(&"drawn")
			return
		_tap(tick, PlayerInput.PRIMARY, light.total_ticks)
		_set_aim(light.projectile_speed_mps, light.projectile_id)
		_count(&"quick")

	func _keep_bow_distance(_input: PlayerInput, _tick: int, _distance: float) -> void:
		pass


func _init(tree: SceneTree) -> void:
	_tree = tree


## The four canonical builds of 20 points of [param tree], by the branch of the capstone: the 11 nodes of rows 0-3 of
## the branch, its capstone and the 8 of rows 0-2 of the other (wide); and the 14 of rows 0-4, its capstone and the 5
## of rows 0-1 of the other (deep).
static func builds(tree: TalentTree) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for capstone_branch: int in TalentRules.BRANCHES:
		for deep: bool in [false, true]:
			var main_rows: int = 4 if deep else 3
			var other_rows: int = 1 if deep else 2
			var ids: Array = []
			for node: TalentNode in tree.nodes:
				if node.branch == capstone_branch and (node.tier <= main_rows or node.capstone):
					ids.append(node.id)
				elif node.branch != capstone_branch and node.tier <= other_rows:
					ids.append(node.id)
			list.append({"branch": capstone_branch, "kind": "deep" if deep else "wide", "mask": tree.mask_of(ids)})
	return list


## The bar (pool indices) a player with [param mask] in [param tree] would carry: the first ability of the weapon
## and, in the other two slots, the ability that the A node of each branch opens (or the base one it replaces), with
## the variant of a V node in place of its base.
static func bar_of(tree: TalentTree, mask: int) -> PackedInt32Array:
	var weapon: WeaponTicks = CombatCatalog.family_weapon(tree.family)
	if weapon == null:
		return PackedInt32Array()
	var picks := PackedInt32Array([weapon.default_pick(0), weapon.default_pick(1), weapon.default_pick(2)])
	for node: TalentNode in TalentRules.nodes_of(tree, mask):
		if node.unlock_ability != null and node.branch < 2:
			picks[1 + node.branch] = CombatCatalog.pool_index(tree.family,
					CombatCatalog.ability_id(node.unlock_ability.id))
	var set: TalentSet = TalentCatalog.build_set(tree, mask)
	for i: int in set.variant_ids.size():
		var base_pick: int = CombatCatalog.pool_index(tree.family, set.variant_base_ids[i])
		var variant_pick: int = CombatCatalog.pool_index(tree.family, set.variant_ids[i])
		for slot: int in picks.size():
			if picks[slot] == base_pick:
				picks[slot] = variant_pick
	return picks


## E of [param mask] in the tree of [param family] (see the class documentation). It runs the measurement: call it
## with [code]await[/code].
func measure(family: StringName, mask: int) -> Dictionary:
	var tree: TalentTree = TalentCatalog.tree(family)
	if tree == null:
		return {}
	var result: Dictionary = await measure_set(family, TalentCatalog.build_set(tree, mask), bar_of(tree, mask))
	result["mask"] = mask
	return result


## E of [param set] (a [TalentSet] of any kind, with the bar [param bar]; empty: the weapon's default bar; null: no
## talents) on a character of [param family]. The result carries the two ratios ([code]offense[/code] and
## [code]defense[/code], 1 = the talents change nothing), their product ([code]efficacy[/code]), the seconds of each
## rotation ([code]rotations[/code]), how many of them did not deal the damage in time ([code]timeouts[/code]) and how
## many hits the defense measurement counted ([code]defense_hits[/code], 0 when the attacker never landed a blow:
## the defense ratio is then not a measurement). It runs the measurement: call it with [code]await[/code].
func measure_set(family: StringName, set: TalentSet, bar: PackedInt32Array) -> Dictionary:
	var ranged: bool = family == &"bow"
	var rotations: Array[Dictionary] = []
	var best_without: float = 0.0
	var best_with: float = 0.0
	var timeouts: int = 0
	for drawn: bool in ([true, false] if ranged else [true]):
		var without: float = await _offense(family, null, bar, drawn)
		var with_tree: float = await _offense(family, set, bar, drawn)
		var ratio: float = 1.0
		if without > 0.0 and with_tree > 0.0:
			ratio = without / with_tree
		else:
			timeouts += 1
		rotations.append({"label": ("trazado" if drawn else "rápido") if ranged else "ligeros",
				"without": without, "with": with_tree, "ratio": ratio})
		if without > 0.0:
			best_without = minf(best_without, without) if best_without > 0.0 else without
		if with_tree > 0.0:
			best_with = minf(best_with, with_tree) if best_with > 0.0 else with_tree
	var offense: float = 1.0
	if best_without > 0.0 and best_with > 0.0:
		offense = best_without / best_with
	var def_without: Dictionary = await _defense(family, null, bar)
	var def_with: Dictionary = await _defense(family, set, bar)
	var defense: float = 1.0
	if float(def_with["damage"]) > 0.0 and float(def_without["damage"]) > 0.0:
		defense = float(def_without["damage"]) / float(def_with["damage"])
	return {"family": family, "offense": offense, "defense": defense, "efficacy": offense * defense,
			"rotations": rotations, "timeouts": timeouts, "defense_hits": int(def_with["hits"]),
			"defense_damage": [float(def_without["damage"]), float(def_with["damage"])]}


## The builds of the tree of [param family] and the largest E of them. It runs the measurement: call it with
## [code]await[/code].
func measure_tree(family: StringName) -> Dictionary:
	var tree: TalentTree = TalentCatalog.tree(family)
	var result: Dictionary = {"family": family, "builds": [], "efficacy": 1.0}
	if tree == null:
		return result
	var measured_builds: Array[Dictionary] = []
	for build: Dictionary in builds(tree):
		var measured: Dictionary = await measure(family, build["mask"])
		measured["branch"] = build["branch"]
		measured["kind"] = build["kind"]
		measured_builds.append(measured)
		result["efficacy"] = maxf(float(result["efficacy"]), float(measured["efficacy"]))
	result["builds"] = measured_builds
	return result


## What is wrong with the measurement [param result] of [method measure_tree] (empty when every build is within the
## budget and every measurement counted).
static func errors_of(result: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var tree: TalentTree = TalentCatalog.tree(result["family"])
	for build: Dictionary in result["builds"]:
		var label: String = _label(tree, build)
		if int(build["timeouts"]) > 0:
			errors.append("árbol %s, %s: la medida de ofensiva no llegó al daño en %.0f s" % [
					result["family"], label, TIMEOUT_S])
		if int(build["defense_hits"]) == 0:
			errors.append("árbol %s, %s: la medida de defensa no contó ningún golpe" % [result["family"], label])
		if float(build["efficacy"]) > 1.0 + BUDGET:
			errors.append("árbol %s, %s: E = %.3f (ofensiva %.3f, defensa %.3f), por encima del %.0f %%" % [
					result["family"], label, build["efficacy"], build["offense"], build["defense"], BUDGET * 100.0])
	return errors


## The report of the measurement [param result] of [method measure_tree]: one line per build.
static func report_of(result: Dictionary) -> String:
	var tree: TalentTree = TalentCatalog.tree(result["family"])
	var lines := PackedStringArray()
	for build: Dictionary in result["builds"]:
		var turns := PackedStringArray()
		for rotation: Dictionary in build["rotations"]:
			turns.append("%s %.2f → %.2f s (×%.3f)" % [rotation["label"], rotation["without"],
					rotation["with"], rotation["ratio"]])
		var damage: Array = build["defense_damage"]
		lines.append("  %-14s %-16s E %.3f (ofensiva %.3f [%s]; defensa %.3f [%.0f → %.0f de daño, %d golpes]) %s" % [
				result["family"], _label(tree, build), build["efficacy"], build["offense"], ", ".join(turns),
				build["defense"], damage[0], damage[1], int(build["defense_hits"]),
				"ok" if float(build["efficacy"]) <= 1.0 + BUDGET else "FAIL"])
	return "\n".join(lines)


# --- Internals ---------------------------------------------------------------------------------------------------

# Name of a build in the reports: the capstone's branch and whether it is wide or deep.
static func _label(tree: TalentTree, build: Dictionary) -> String:
	var branch: int = int(build["branch"])
	var name: String = tree.branch_names[branch] if tree != null and branch < tree.branch_names.size() \
			else str(branch)
	return "%s %s" % [name, build["kind"]]


# The two bodies of a measurement at [param distance] m: the attacker of Vardheim with [param attacker_brain] and the
# rival of Solmarch with [param defender_brain], both with the template of [param family]. Returns their net ids.
func _bodies(attacker_brain: BotBrain, defender_brain: BotBrain, family: StringName, distance: float) -> Array[int]:
	var ranged: bool = family == &"bow"
	var template: int = CombatCatalog.template_id(&"marksman" if ranged else &"squire")
	var attacker: int = _server.add_fake_player(attacker_brain, VARDHEIM, template)
	var defender: int = _server.add_fake_player(defender_brain, SOLMARCH, template)
	_server.teleport(attacker, Vector3(-distance / 2.0, 0.1, 0.0))
	_server.teleport(defender, Vector3(distance / 2.0, 0.1, 0.0))
	_server.get_registry().get_entity(attacker).get_character().yaw = -PI / 2.0
	_server.get_registry().get_entity(defender).get_character().yaw = PI / 2.0
	return [attacker, defender]


# Gives [param body] the talents [param set] with the bar [param bar] (empty: the weapon's default bar).
func _give(body: int, set: TalentSet, bar: PackedInt32Array) -> void:
	var combatant: Combatant = _server.get_combat().get_combatant(body)
	_server.get_combat().passives.set_passives(combatant, set.passive_ids)
	_server.get_combat().modifiers.set_sets(combatant, [set])
	var character: PlayerCharacter = _server.get_registry().get_entity(body).get_character()
	if not bar.is_empty():
		ActionMachine.set_picks(character.combat, character.combat.weapon_id, bar)


# Turns [param body] toward [param toward] (yaw 0 faces -Z), as a player who looks at whoever attacks it.
func _face(body: NetEntity, toward: NetEntity) -> void:
	var to_attacker: Vector3 = toward.get_position() - body.get_position()
	to_attacker.y = 0.0
	if to_attacker.length_squared() > 0.0001:
		body.get_character().yaw = fposmod(atan2(-to_attacker.x, -to_attacker.z), TAU)


# Offense: the seconds a body that plays the rotation ([param drawn]: full drawn shots; otherwise quick shots or the
# light chain) takes to deal [constant OFFENSE_DAMAGE] to a rival of the same family that does not defend, with
# [param set] (null: no talents) and the bar [param bar]; the rival's health is held so that it does not fall. -1 if
# it does not deal it in time.
func _offense(family: StringName, set: TalentSet, bar: PackedInt32Array, drawn: bool) -> float:
	await _start_server()
	var ranged: bool = family == &"bow"
	var attacker_brain := RotationBrain.new(1, BotBrain.Pattern.COMBAT, Vector3.ZERO, 30.0)
	attacker_brain.kit_ranged_only = ranged
	attacker_brain.drawn = drawn
	var defender_brain := WatchfulRival.new(2, BotBrain.Pattern.IDLE, Vector3.ZERO, 30.0)
	var ids: Array[int] = _bodies(attacker_brain, defender_brain, family, RANGED_DISTANCE if ranged else DISTANCE)
	defender_brain.target = _server.get_registry().get_entity(ids[0])
	if set != null:
		_give(ids[0], set, bar)
	var rival: Combatant = _server.get_combat().get_combatant(ids[1])
	rival.max_health *= RIVAL_HEALTH_SCALE
	rival.health = rival.max_health
	var attacker_entity: NetEntity = _server.get_registry().get_entity(ids[0])
	var rival_entity: NetEntity = _server.get_registry().get_entity(ids[1])
	var start: int = _server.get_tick() + OFFENSE_WARMUP_TICKS
	var limit: int = start + int(TIMEOUT_S * 60.0)
	var total: float = 0.0
	var last_hit: int = start
	var crossed: float = -1.0
	_events.clear()
	while _server.get_tick() < limit and crossed < 0.0:
		_face(rival_entity, attacker_entity)
		_step(1)
		rival.health = roundi(float(rival.max_health) \
				* (1.0 if total < OFFENSE_DAMAGE * OFFENSE_FULL_SHARE else OFFENSE_HURT_FRACTION))
		for event: NetMessages.EntityEvent in _events:
			if event.event == NetMessages.EntityEvent.Kind.HIT and event.attacker == ids[0] \
					and event.net_id == ids[1] and event.amount > 0 and event.tick >= start:
				if total + float(event.amount) >= OFFENSE_DAMAGE:
					# The moment the damage is dealt, between the previous hit and this one.
					crossed = (float(last_hit - start) + float(event.tick - last_hit) \
							* (OFFENSE_DAMAGE - total) / float(event.amount)) / 60.0
					break
				total += float(event.amount)
				last_hit = event.tick
		_events.clear()
	await _stop_server()
	return crossed


# Defense: the damage a rival of [param family] that does not defend takes from an attacker that only attacks, with
# [param set] (null: no talents) and the bar [param bar], with its health held at 100 % for one window and at 20 %
# for another (the same attack both times, so the difference is the talents'). Returns the damage and the number of
# hits it is made of.
func _defense(family: StringName, set: TalentSet, bar: PackedInt32Array) -> Dictionary:
	await _start_server()
	var ranged: bool = family == &"bow"
	var distance: float = RANGED_DISTANCE if ranged else DISTANCE
	var attacker_brain := ScriptedAttacker.new(1)
	attacker_brain.look_yaw = -PI / 2.0
	var defender_brain := WatchfulRival.new(2, BotBrain.Pattern.IDLE, Vector3.ZERO, 30.0)
	var ids: Array[int] = _bodies(attacker_brain, defender_brain, family, distance)
	attacker_brain.target = _server.get_registry().get_entity(ids[1])
	attacker_brain.face_target = not ranged
	defender_brain.target = _server.get_registry().get_entity(ids[0])
	var weapon: WeaponTicks = CombatCatalog.family_weapon(family)
	if ranged and weapon != null and weapon.light_ids.size() > 0:
		# The scripted archer aims at the center of its rival with the lead of a quick shot against a still target.
		var quick: AttackTicks = CombatCatalog.attack(weapon.light_ids[0])
		var launch: ProjectileLaunch = ProjectileLaunch.for_attack(quick, 0)
		var gravity: float = CombatCatalog.projectile(quick.projectile_id).gravity
		var look: Vector2 = BotBrain.lead_look(_server.get_registry().get_entity(ids[0]).get_position(),
				_server.get_registry().get_entity(ids[1]).get_position(), Vector3.ZERO, launch.speed, gravity, false)
		attacker_brain.look_yaw = look.x
		attacker_brain.look_pitch = look.y
	if set != null:
		_give(ids[1], set, bar)
	var rival: Combatant = _server.get_combat().get_combatant(ids[1])
	rival.max_health *= RIVAL_HEALTH_SCALE
	rival.health = rival.max_health
	var total: float = 0.0
	var hits: int = 0
	var attacker_entity: NetEntity = _server.get_registry().get_entity(ids[0])
	var rival_entity: NetEntity = _server.get_registry().get_entity(ids[1])
	for fraction: float in [1.0, 0.2]:
		var start: int = _server.get_tick() + DEFENSE_WARMUP_TICKS
		var end: int = start + int(DEFENSE_SECONDS * 60.0)
		_events.clear()
		while _server.get_tick() < end:
			_face(rival_entity, attacker_entity)
			_step(1)
			rival.health = roundi(float(rival.max_health) * fraction)
			for event: NetMessages.EntityEvent in _events:
				if event.event == NetMessages.EntityEvent.Kind.HIT and event.attacker == ids[0] \
						and event.net_id == ids[1] and event.amount > 0 and event.tick >= start:
					total += float(event.amount)
					hits += 1
			_events.clear()
	await _stop_server()
	return {"damage": total, "hits": hits}


# A network-less server over test_world (without the visual layer, like the dedicated one).
func _start_server() -> void:
	var packed: PackedScene = load(NetZones.scene_path(ZONE_ID)) as PackedScene
	_world = packed.instantiate() as Node3D
	_tree.root.add_child(_world)
	var zone_root: ZoneRoot = _world as ZoneRoot
	if zone_root != null:
		zone_root.strip_for_server()
	_server = ZoneServer.new()
	_server.name = "ZoneServer"
	_server.log_enabled = false
	_tree.root.add_child(_server)
	for _i: int in 3:
		await _tree.physics_frame
	var config := ServerConfig.new()
	config.zone_id = ZONE_ID
	config.max_players = 16
	config.no_dummies = true
	var error: Error = _server.start(config, _world, null, DevAuthProvider.new())
	if error != OK:
		push_error("No se pudo arrancar el servidor (%s)" % error_string(error))
	_server.get_combat().event_emitted.connect(func(event: NetMessages.EntityEvent,
			_involved: PackedInt32Array) -> void: _events.append(event))
	# From here on the server is advanced by hand.
	_server.set_physics_process(false)
	_events.clear()


func _stop_server() -> void:
	if is_instance_valid(_server):
		_server.stop()
		_tree.root.remove_child(_server)
		_server.free()
	if is_instance_valid(_world):
		_tree.root.remove_child(_world)
		_world.free()
	_server = null
	_world = null
	await _tree.process_frame


# Advances the server [param count] 1/60 s ticks, one after another and without waiting for the engine.
func _step(count: int) -> void:
	for _i: int in count:
		_server._physics_process(1.0 / 60.0)
