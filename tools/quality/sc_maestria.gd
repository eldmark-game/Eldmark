extends RefCounted
## Quality capture bench, maestria step of the interfaz area (PRG-18): the mastery bars of the character window
## after killing Hollows with the sword and shield and with the bow, each family fed by its own hits. The client
## enters with the [code]marksman[/code] template ([code]--loadout=marksman[/code], run.py passes it), so it carries
## both weapons and the window shows a bar for each one.
## [br][br]
## Captures ([code]progreso/[/code]): [code]ventana_personaje_maestria_espada[/code] (the sword and shield bar after
## its kills, the bow's still empty) and [code]ventana_personaje_maestria_arco[/code] (both bars, after the bow's).
## Run it once per language ([code]--locale en[/code] and [code]--locale es[/code]).

const Spar = preload("res://tools/quality/spar.gd")

const CAMP: Vector2 = Vector2(0.0, -134.0)
## Hollows to kill with each weapon before opening the window.
const KILLS: int = 2
## How long to wait for them (ms).
const FIGHT_TIMEOUT_MS: int = 240000

var d: Variant
var _spar: Variant
## XP gains from NPCs seen: [{ms, gained}].
var _gains: Array = []
## MASTERY_UPDATEs seen: [{ms, family, level, gained}].
var _mastery: Array = []


func run(drv: Variant) -> void:
	d = drv
	if not await d.enter_world():
		return
	_spar = Spar.new(d, 7)
	_spar.look_offset_deg = 0.0
	d.client.progress_updated.connect(func(u: ProgressMessages.ProgressUpdate) -> void:
		if u.gained > 0 and u.source == ProgressMessages.XpSource.NPC:
			_gains.append({"ms": Time.get_ticks_msec(), "gained": u.gained}))
	d.client.mastery_updated.connect(func(u: ProgressMessages.MasteryUpdate) -> void:
		_mastery.append({"ms": Time.get_ticks_msec(), "family": u.family, "level": u.level, "gained": u.gained}))
	await d.wait(2.0)
	# The marksman template starts with the bow in hand: Q (swap weapon) puts the sword and shield in hand, and the
	# window then shows a bar for each of the two weapons it carries.
	await _swap()
	await _kill_hollows()
	await _window_shot("progreso/ventana_personaje_maestria_espada.png",
			"La ventana de personaje tras matar Huecos con la espada y el escudo: su barra de maestría, la del arco vacía",
			"sc_maestria: %d Huecos con la espada y el escudo, ventana de personaje abierta" % KILLS)
	# Q again: the bow.
	await _swap()
	await _kill_hollows()
	await _window_shot("progreso/ventana_personaje_maestria_arco.png",
			"La ventana de personaje tras matar Huecos con el arco: las dos barras de maestría",
			"sc_maestria: %d Huecos con el arco (Q), ventana de personaje abierta" % KILLS)
	d.note("maestría: %s" % [_mastery_summary()])


## Q: the other weapon goes to the hand (the swap takes 0.4 s).
func _swap() -> void:
	await d.tap(&"swap_weapon")
	await d.wait(1.5)


# --- The fight --------------------------------------------------------------------------------------

## Kills [constant KILLS] Hollows with the active weapon, as in sc_progreso: next to the farthest one from the
## Captain, healed from time to time, until the NPC XP of the kills arrives.
func _kill_hollows() -> void:
	await d.ensure_alive()
	d.release_all()
	await d.wait(1.0)
	var target: Dictionary = {}
	var far: float = -1.0
	for r: Dictionary in d.remotes():
		if int(r["kind"]) == NetProtocol.EntityKind.NPC and String(r["name"]) == "Hueco":
			var from_middle: float = Vector2(r["pos"].x, r["pos"].z).length()
			if from_middle > far:
				far = from_middle
				target = r
	if target.is_empty():
		d.note("no se vio ningún Hueco al empezar")
		return
	var tp_pos: Vector3 = target["pos"]
	var inward: Vector2 = -Vector2(tp_pos.x, tp_pos.z).normalized()
	var side: Vector2 = Vector2(inward.y, -inward.x)
	var base: Vector2 = Vector2(tp_pos.x, tp_pos.z)
	var spot: Vector2 = d.open_spot([base + inward * 3.0, base + inward * 2.5 + side * 2.0, base + inward * 2.5 - side * 2.0,
			base + inward * 4.0], 4.0)
	await d.tp(spot.x, spot.y, d.yaw_to(spot.x, spot.y, base.x, base.y), 5.0, NAN, 0.5)
	var mark: int = _gains.size()
	var end: int = Time.get_ticks_msec() + FIGHT_TIMEOUT_MS
	_spar.set_mode("fight")
	while Time.get_ticks_msec() < end and _gains.size() - mark < KILLS:
		d.heal()
		if d.client.is_dead() or d.client.is_downed():
			await d.ensure_alive()
		var enemy: Dictionary = _nearest_hollow(25.0)
		if not enemy.is_empty():
			_spar.step(enemy["pos"])
		await d.step()
	_spar.stop()
	d.release_all()
	d.note("Huecos abatidos: %d de %d" % [_gains.size() - mark, KILLS])


func _nearest_hollow(max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	for r: Dictionary in d.remotes():
		if int(r["kind"]) == NetProtocol.EntityKind.NPC and String(r["name"]) == "Hueco" and float(r["dist"]) <= max_dist:
			if best.is_empty() or float(r["dist"]) < float(best["dist"]):
				best = r
	return best


# --- The capture ------------------------------------------------------------------------------------

## Back at the camp (out of combat), opens the character window, captures it and closes it again.
func _window_shot(rel: String, desc: String, how: String) -> void:
	await d.tp(CAMP.x, CAMP.y, 180.0, 4.0, NAN, 1.0)
	await d.wait(1.0)
	d.hud.toggle_character_window()
	await d.wait(1.2)
	await d.shot(rel, desc, how)
	d.hud.toggle_character_window()
	await d.wait(0.5)


func _mastery_summary() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _mastery:
		parts.append("%s nivel %d +%d" % [CombatCatalog.family_name(int(entry["family"])), int(entry["level"]),
				int(entry["gained"])])
	return ", ".join(parts)
