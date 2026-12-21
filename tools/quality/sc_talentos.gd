extends RefCounted
## Quality capture bench, talentos step of the interfaz area (UI-30, PRG-19): the talent tree window of the sword and
## shield with the mastery level and the character level that the debug commands set (DEBUG_MASTERY_SET and
## DEBUG_LEVEL_SET), the first six nodes that can be taken spent through the window with the server's BUILD_STATE, and
## the reset refused away from the Master of the Orders. The client enters with the [code]marksman[/code] template
## ([code]--loadout=marksman[/code], run.py passes it), so it carries the sword and shield.
## [br][br]
## Captures ([code]progreso/[/code]): [code]ventana_talentos_inicial[/code] (the tree with its points),
## [code]ventana_talentos_puntos_gastados[/code] (six nodes taken: the lit ones, the ones still open and the locked
## ones), [code]ventana_talentos_habilidades[/code] (the bar and the pool of the weapon's abilities: Challenge, which
## its talent opened, in the third slot) and [code]ventana_talentos_reinicio_bloqueado[/code] (the reset away from the
## Master of the Orders: LOCKED and why). Run it once per language ([code]--locale en[/code] and [code]--locale es[/code]).

const CAMP: Vector2 = Vector2(0.0, -134.0)
## Character level the debug command sets: every row is open by level (the points are the mastery's).
const LEVEL: int = 25
## Mastery level of the sword and shield the debug command sets: its points.
const MASTERY: int = 8
## Nodes spent through the window before the capture (some points are left, so the open nodes are seen).
const NODES_TO_SPEND: int = 6

var d: Variant
## MASTERY_UPDATEs seen: [{family, level, gained}].
var _mastery: Array = []


func run(drv: Variant) -> void:
	d = drv
	if not await d.enter_world():
		return
	d.client.mastery_updated.connect(func(u: ProgressMessages.MasteryUpdate) -> void:
		_mastery.append({"family": u.family, "level": u.level, "gained": u.gained}))
	await d.wait(2.0)
	await d.tp(CAMP.x, CAMP.y, 180.0, 4.0, NAN, 1.0)
	# The marksman template starts with the bow in hand: Q puts the sword and shield in hand.
	await d.tap(&"swap_weapon")
	await d.wait(1.5)
	# The debug commands: mastery 8 with the sword and shield (its points) and level 25.
	d.cmd(NetProtocol.DEBUG_MASTERY_SET,
			NetMessages.DebugCommand.mastery_set(CombatCatalog.family_id(&"sword_shield"), MASTERY).payload)
	d.cmd(NetProtocol.DEBUG_LEVEL_SET, PackedByteArray([LEVEL]))
	await d.wait(2.0)
	d.hud.toggle_talent_window()
	await d.wait(1.2)
	await d.shot("progreso/ventana_talentos_inicial.png",
			"La ventana de talentos de la espada y el escudo: los puntos de la maestría y las filas abiertas por el nivel",
			"sc_talentos: DEBUG_MASTERY_SET 8 y DEBUG_LEVEL_SET 25, ventana de talentos abierta")
	# The first nodes that can be taken, one at a time, waiting for the server's BUILD_STATE.
	var window: TalentWindow = d.hud.get_talent_window()
	var tree: TalentTree = TalentCatalog.tree(&"sword_shield")
	var spent: int = 0
	for _round: int in NODES_TO_SPEND:
		var clicked: bool = false
		for index: int in tree.nodes.size():
			var button: Button = window.get_node_button(0, index)
			if button == null or button.disabled:
				continue
			button.pressed.emit()
			clicked = true
			spent += 1
			await d.wait(0.7)
			break
		if not clicked:
			break
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_puntos_gastados.png",
			"La ventana de talentos tras gastar seis puntos: los nodos adquiridos, los que siguen abiertos y los cerrados",
			"sc_talentos: %d nodos pulsados, cada uno con su SET_TALENTS y el BUILD_STATE del servidor" % spent)
	# The bar of the weapon: Challenge, which its talent opened, goes to the third slot (SET_ABILITIES).
	window.get_slot_button(0, 2).pressed.emit()
	window.get_pool_button(0, 4).pressed.emit()
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_habilidades.png",
			"La barra de habilidades del arma: Challenge, abierta por su talento, en la tercera ranura",
			"sc_talentos: SET_ABILITIES con la habilidad 4 de la reserva en la ranura 3, BUILD_STATE del servidor")
	# The reset away from the Master of the Orders: the server refuses and the window says why.
	window.get_reset_button(0).pressed.emit()
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_reinicio_bloqueado.png",
			"El reinicio del árbol lejos del Maestro de las Órdenes: el servidor lo deniega y la ventana lo dice",
			"sc_talentos: RESET_TALENTS sin el Maestro de las Órdenes cerca, respuesta LOCKED")
	d.hud.toggle_talent_window()
	await d.wait(0.5)
	d.note("maestría: %s; nodos gastados: %d" % [_mastery_summary(), spent])


func _mastery_summary() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _mastery:
		parts.append("%s nivel %d +%d" % [CombatCatalog.family_name(int(entry["family"])), int(entry["level"]),
				int(entry["gained"])])
	return ", ".join(parts)
